"""Bounded, reset-aware local storage and interface telemetry (rates in bytes/s)."""
from pathlib import Path
import psutil
import hashlib
import time


class IOSampler:
    def __init__(self, provider=psutil, block_root=Path('/sys/class/block'), clock=time.monotonic):
        self.provider=provider;self.block_root=Path(block_root) if block_root else None
        self.clock=clock;self.disk_time=None;self.net_time=None;self.disks={};self.interfaces={};self.disk_ids={}

    def disk_identity(self, name):
        if self.block_root:
            entry=self.block_root/name
            for field in ('wwid','device/wwid','device/serial','serial'):
                try:value=(entry/field).read_text()[:4096].strip()
                except (OSError,UnicodeError):continue
                if value:
                    # Do not expose drive serial numbers in portable recordings.
                    return 'disk:'+hashlib.sha256((field.split('/')[-1]+':'+value).encode()).hexdigest()[:24]
            if (entry/'device').exists():
                return 'disk:'+hashlib.sha256(str((entry/'device').resolve()).encode()).hexdigest()[:24]
        return 'disk:'+name

    @staticmethod
    def rate(current, previous, field, elapsed):
        value=getattr(current,field,None);old=getattr(previous,field,None)
        if elapsed is None or value is None or old is None or value<old:return None
        return (value-old)/elapsed

    @staticmethod
    def aggregate_rate(interfaces, field):
        """Sum active adapters only; missing/reset reads cannot become zero."""
        if any(row.get('isUp') is None for row in interfaces):return None
        active=[row for row in interfaces if row.get('isUp') is True]
        if not active or any(row.get(field) is None for row in active):return None
        return sum(row[field] for row in active)/2**20

    def sample(self, now=None):
        # Explicit now remains useful to deterministic callers; live collection
        # timestamps each counter family where it is actually read.
        elapsed=None
        try:disk_counts=self.provider.disk_io_counters(perdisk=True,nowrap=False) or {}
        except (OSError,RuntimeError,psutil.Error):disk_counts={}
        disk_time=self.clock() if now is None else now
        elapsed=disk_time-self.disk_time if self.disk_time is not None and disk_time>self.disk_time else None
        disks=[];disk_ids={}
        for name,counter in sorted(disk_counts.items()):
            # Partition counters duplicate their parent device's traffic.
            if self.block_root and (self.block_root/name/'partition').exists():continue
            if name.startswith(('loop','ram')):continue
            identity=self.disk_identity(name);disk_ids[name]=identity
            previous=self.disks.get(name) if self.disk_ids.get(name)==identity else None
            busy=self.rate(counter,previous,'busy_time',elapsed)
            disks.append({'id':identity,'label':name,
                          'readRate':self.rate(counter,previous,'read_bytes',elapsed),
                          'writeRate':self.rate(counter,previous,'write_bytes',elapsed),
                          'busy':min(100.,busy/10) if busy is not None else None})
            if len(disks)>=512:break
        try:net_counts=self.provider.net_io_counters(pernic=True,nowrap=False) or {}
        except (OSError,RuntimeError,psutil.Error):net_counts={}
        net_time=self.clock() if now is None else now
        elapsed=net_time-self.net_time if self.net_time is not None and net_time>self.net_time else None
        try:stats=self.provider.net_if_stats()
        except (OSError,RuntimeError,psutil.Error):stats={}
        interfaces=[]
        for name,counter in sorted(net_counts.items())[:512]:
            status=stats.get(name);previous=self.interfaces.get(name)
            interfaces.append({'id':'net:'+name,'label':name,
                               'rxRate':self.rate(counter,previous,'bytes_recv',elapsed) if status and status.isup else None,
                               'txRate':self.rate(counter,previous,'bytes_sent',elapsed) if status and status.isup else None,
                               'isUp':bool(status.isup) if status else None,
                               'speed':max(0,status.speed) if status else None,
                               'mtu':max(0,status.mtu) if status else None})
        volumes=[];seen=set()
        try:partitions=self.provider.disk_partitions(all=False)
        except (OSError,RuntimeError,psutil.Error):partitions=[]
        for partition in partitions:
            # Never stat remote mounts: an unavailable network filesystem can block collection.
            if not partition.device.startswith('/dev/') or partition.fstype in ('nfs','nfs4','cifs','smbfs','sshfs','fuse.sshfs'):continue
            identity='volume:'+partition.device+':'+partition.mountpoint
            if len(identity)>500:identity='volume:'+hashlib.sha256(identity.encode()).hexdigest()[:32]
            if identity in seen:continue
            seen.add(identity)
            try:usage=self.provider.disk_usage(partition.mountpoint)
            except (OSError,RuntimeError,psutil.Error):continue
            label=partition.mountpoint+' · '+Path(partition.device).name
            if len(label)>600:label=label[:300]+'…'+label[-299:]
            volumes.append({'id':identity,'label':label,'device':partition.device,'mount':partition.mountpoint,
                            'total':usage.total,'used':usage.used,'free':usage.free,
                            'freePercent':100*usage.free/usage.total if usage.total else None})
            if len(volumes)>=512:break
        self.disks=disk_counts;self.disk_ids=disk_ids;self.interfaces=net_counts;self.disk_time=disk_time;self.net_time=net_time
        return {'disks':disks,'volumes':volumes,'interfaces':interfaces}
