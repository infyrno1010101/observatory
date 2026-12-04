"""Small, reset-aware Linux pressure reads; unsupported signals remain None."""
from pathlib import Path
import os
import time


class PressureSampler:
    def __init__(self, root='/proc', clock=time.monotonic):
        self.root=Path(root);self.clock=clock;self.previous=None
        self.page_size=os.sysconf('SC_PAGE_SIZE')

    def sample(self):
        now=self.clock()
        result={key:None for key in ('cpu','memory','io','running','blocked','iowait','steal','swapIn','swapOut')}
        for resource in ('cpu','memory','io'):
            try:
                for line in (self.root/'pressure'/resource).read_text().splitlines():
                    if line.startswith('some '):
                        value=float(dict(item.split('=') for item in line.split()[1:])['avg10'])
                        if 0<=value<=100:result[resource]=value
            except (OSError,ValueError,KeyError):pass
        counters={}
        try:
            for line in (self.root/'stat').read_text().splitlines():
                fields=line.split()
                if fields[0]=='cpu':
                    values=list(map(int,fields[1:9]));counters.update(total=sum(values),iowait=values[4],steal=values[7])
                elif fields[0] in ('procs_running','procs_blocked'):
                    result['running' if fields[0]=='procs_running' else 'blocked']=max(0,int(fields[1]))
        except (OSError,ValueError,IndexError):pass
        try:
            for line in (self.root/'vmstat').read_text().splitlines():
                key,value=line.split()
                if key in ('pswpin','pswpout'):counters[key]=int(value)
        except (OSError,ValueError):pass
        old=self.previous
        if old is not None and now>old[0]:
            elapsed=now-old[0];prev=old[1]
            total=counters.get('total',0)-prev.get('total',0)
            for key in ('iowait','steal'):
                if key in counters and key in prev and total>0 and counters[key]>=prev[key]:
                    result[key]=min(100.,100*(counters[key]-prev[key])/total)
            for key,field in (('swapIn','pswpin'),('swapOut','pswpout')):
                if field in counters and field in prev and counters[field]>=prev[field]:
                    result[key]=(counters[field]-prev[field])*self.page_size/elapsed
        self.previous=(now,counters)
        return result


def pressure_summary(readings):
    known=[(readings.get(key),label) for key,label in (('cpu','CPU contention'),('memory','Memory stalls'),('io','I/O stalls'))
           if type(readings.get(key)) in (int,float)]
    if not known:return 'Pressure readings unavailable'
    value,label=max(known)
    return label+' · inferred from PSI' if value>=1 else 'Low measured pressure'
