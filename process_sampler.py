"""Process reads share a oneshot window, with bounded UID-name caching."""
from collections import OrderedDict
import os
import pwd
import time

import psutil


class UserNames:
    def __init__(self, ttl=60., limit=256, lookup=pwd.getpwuid):
        self.ttl,self.limit,self.lookup=ttl,limit,lookup
        self.entries=OrderedDict()

    def get(self, uid, now):
        cached=self.entries.get(uid)
        if cached is not None and now-cached[0]<self.ttl:
            self.entries.move_to_end(uid)
            return cached[1]
        try:
            name=self.lookup(uid).pw_name
        except KeyError:
            name=str(uid)
        self.entries[uid]=(now,name)
        self.entries.move_to_end(uid)
        while len(self.entries)>self.limit:
            self.entries.popitem(last=False)
        return name


class ProcessSampler:
    def __init__(self, iterator=psutil.process_iter, users=None):
        self.iterator=iterator
        self.users=users if users is not None else UserNames()
        self.tracked={}

    def sample(self, core_count, now=None):
        now=time.monotonic() if now is None else now
        rows,alive=[],set()
        for process in self.iterator():
            try:
                key=(process.pid,process.create_time())
                tracked=self.tracked.get(key,process)
                with tracked.oneshot():
                    # ppid() performs psutil's fresh PID-reuse check. Keep it
                    # first; do not replace it with cached ancestry metadata.
                    ppid=tracked.ppid()
                    started=tracked.create_time()
                    name=tracked.name()
                    memory=tracked.memory_info().rss
                    reading=tracked.cpu_percent()/max(1,core_count)
                    cpu=reading if key in self.tracked else None
                    try:
                        user=self.users.get(tracked.uids().real,now)
                    except psutil.AccessDenied:
                        user='?'
                key=(tracked.pid,started)
                alive.add(key)
                self.tracked[key]=tracked
                rows.append(dict(pid=tracked.pid,ppid=ppid,started=started,name=name or str(tracked.pid),
                                 cpu=round(cpu,1) if cpu is not None else None,cpuOneCore=cpu*max(1,core_count) if cpu is not None else None,memory=round(memory/2**20,1),user=user))
            except (psutil.Error,OSError,AttributeError,TypeError):
                continue
        self.tracked={key:process for key,process in self.tracked.items() if key in alive}
        return rows


class ProcfsProcessSampler:
    """Sample Linux process counters directly, with a directory bound to each PID."""

    def __init__(self, root=None, users=None):
        self.root = root or psutil.PROCFS_PATH
        self.users = users if users is not None else UserNames()
        self.boot_time = psutil.boot_time()
        self.ticks = os.sysconf('SC_CLK_TCK')
        self.page_mib = os.sysconf('SC_PAGE_SIZE') / 2**20
        self.tracked = {}

    @staticmethod
    def read_record(directory, name):
        descriptor = os.open(name, os.O_RDONLY, dir_fd=directory)
        try:
            return os.read(descriptor, 8192)
        finally:
            os.close(descriptor)

    def sample(self, core_count, now=None):
        now = time.monotonic() if now is None else now
        tracked = {}
        rows = []
        cores = max(1, core_count)
        for name in os.listdir(self.root):
            if not name.isdecimal():
                continue
            pid = int(name)
            try:
                # Bind both reads to one process even if the kernel recycles its PID.
                directory = os.open(f'{self.root}/{name}', os.O_RDONLY | os.O_DIRECTORY)
                try:
                    stat = self.read_record(directory, 'stat')
                    try:
                        status = self.read_record(directory, 'status')
                        uid_start = status.find(b'\nUid:')
                        uid = status[uid_start + 5:].split(None, 1)[0] if uid_start >= 0 else None
                        user = self.users.get(int(uid), now) if uid is not None else '?'
                    except PermissionError:
                        user = '?'
                finally:
                    os.close(directory)
                end = stat.rfind(b')')
                comm = os.fsdecode(stat[stat.index(b'(') + 1:end])
                fields = stat[end + 2:].split(maxsplit=22)
                ppid = int(fields[1])
                ticks = int(fields[11]) + int(fields[12])
                started_ticks = int(fields[19])
                memory = int(fields[21]) * self.page_mib
            except (OSError, ValueError, IndexError):
                continue

            identity = (pid, started_ticks)
            old = self.tracked.get(identity)
            cpu = (round(100 * (ticks - old[0]) / self.ticks / (now - old[1]), 1)
                   if old is not None and now > old[1] and ticks >= old[0] else None)
            tracked[identity] = (ticks, now)
            rows.append(dict(pid=pid, ppid=ppid, started=self.boot_time + started_ticks / self.ticks,
                             name=comm or name, cpu=round(cpu / cores, 1) if cpu is not None else None, cpuOneCore=cpu,
                             memory=round(memory, 1), user=user))
        self.tracked = tracked
        return rows
