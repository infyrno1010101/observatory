"""On-demand process metadata with creation-time identity checks."""
import shlex
import time
import psutil


def inspect_process(identity,factory=psutil.Process):
    result={'pid':identity['pid'],'started':identity['started'],'collected':time.strftime('%H:%M:%S'),'available':False,'errors':[]}
    try:
        process=factory(identity['pid'])
        if process.create_time()!=identity['started']:return dict(result,error='PID now belongs to a different process.')
        with process.oneshot():
            process.ppid()  # Fresh psutil PID-reuse verification before cached reads.
            for field,method in (('exe','exe'),('cmdline','cmdline'),('threads','num_threads'),('status','status'),('ppid','ppid')):
                try:
                    value=getattr(process,method)()
                    if field=='cmdline':
                        value=shlex.join(value);result['cmdlineTruncated']=len(value)>32768;value=value[:32768]
                    result[field]=value
                except (psutil.Error,OSError) as error:result['errors'].append(field+': '+type(error).__name__)
        if factory(identity['pid']).create_time()!=identity['started']:return dict(pid=identity['pid'],started=identity['started'],available=False,error='Process identity changed while reading details.')
        result['available']=True
    except (psutil.Error,OSError) as error:result['error']='Process is unavailable: '+type(error).__name__
    return result
