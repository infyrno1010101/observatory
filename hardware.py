"""Linux CPU package topology and labelled temperature sensors."""
from pathlib import Path
import psutil
import math
import time


class Hardware:
    def __init__(self, root=Path('/sys/devices/system/cpu'), temperatures=None, stat_path=Path('/proc/stat'), hwmon_root=Path('/sys/class/hwmon')):
        self.root=Path(root)
        self.stat_path=Path(stat_path) if stat_path else None
        self.read_temperatures=temperatures or getattr(psutil,'sensors_temperatures',lambda:{})
        self.hwmon_root=Path(hwmon_root) if hwmon_root and temperatures is None else None
        self._sensor_inventory=[];self._inventory_time=-float('inf')
        self.packages={}
        for cpu in self.root.glob('cpu[0-9]*'):
            try:
                package=int((cpu/'topology/physical_package_id').read_text())
                if package>=0:self.packages[int(cpu.name[3:])]=package
            except (OSError,ValueError):pass

    def sensor_inventory(self, now):
        if now-self._inventory_time<5:return self._sensor_inventory
        inventory=[]
        for chip in sorted(self.hwmon_root.glob('hwmon*')):
            try:
                driver=(chip/'name').read_text().strip()
                device=(chip/'device').resolve()
                if not (chip/'device').exists():continue
                # Bind cached paths to the physical device, not a recycled
                # /sys/class/hwmon/hwmonN symlink.
                physical=chip.resolve()
            except OSError:continue
            for file in sorted(physical.glob('temp*_input')):
                channel=file.name[:-6]
                try:label=(physical/(channel+'_label')).read_text().strip()
                except OSError:label=channel
                inventory.append((file,physical/(channel+'_max'),physical/(channel+'_crit'),
                                  str(device)+':'+driver+':'+channel,driver+' · '+device.name+' / '+label))
        self._sensor_inventory=inventory;self._inventory_time=now
        return inventory

    def sample(self, cores, now=None):
        groups={}
        try:
            cpu_ids=[int(line.split()[0][3:]) for line in self.stat_path.read_text().splitlines() if line.startswith('cpu') and line[3:4].isdigit()] if self.stat_path else sorted(self.packages)
        except OSError:cpu_ids=[]
        if len(cpu_ids)!=len(cores):cpu_ids=[]
        for identity,value in zip(cpu_ids,cores):
            package=self.packages.get(identity)
            if package is not None:groups.setdefault(package,[]).append(value)
        cpus=[{'id':str(key),'label':'CPU package '+str(key),'util':round(sum(values)/len(values),1),'threads':len(values)} for key,values in sorted(groups.items())]
        sensors=[]
        if self.hwmon_root:
            for file,high,critical,identity,label in self.sensor_inventory(time.monotonic() if now is None else now):
                try:
                    current=float(file.read_text())/1000
                except FileNotFoundError:
                    self._inventory_time=-float('inf');continue
                except OSError:
                    # ENODATA and access failures describe this reading, not a
                    # missing device. Keep retrying it without rediscovering
                    # every sensor on each sample.
                    continue
                except ValueError:continue
                if not math.isfinite(current):continue
                def optional(path):
                    try:
                        value=float(path.read_text())/1000
                        return value if math.isfinite(value) else None
                    except (OSError,ValueError):return None
                sensors.append({'id':identity,'label':label,'temperature':current,
                                'high':optional(high),'critical':optional(critical)})
        if not sensors:
            try:
                for driver,readings in sorted(self.read_temperatures().items()):
                    for index,reading in enumerate(readings):
                        label=reading.label or 'Sensor '+str(index)
                        sensors.append({'id':driver+':'+label+':'+str(index),'label':driver+' / '+label+' [channel '+str(index)+']',
                                        'temperature':reading.current,'high':reading.high,'critical':reading.critical})
            except (OSError,RuntimeError):pass
        return {'cpus':cpus,'cpuIds':cpu_ids,'temperatures':sensors}
