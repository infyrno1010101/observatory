"""Target identities, units and metric resolution for live alert rules."""
import math

METRICS={
 'cpu':('CPU utilization','%',819200,5),
 'memory':('Memory usage','%',100,5),
 'util':('GPU utilization','%',100,5),
 'vram':('GPU memory usage','%',100,5),
 'temperature':('Temperature','°C',200,3),
 'power':('GPU power','W',10000,5),
 'fan':('GPU fan speed','%',200,5),
 'rss':('Process RSS memory','MiB',1048576,5),
 'busy':('Disk activity time','%',100,5),
 'spaceUsed':('Used space (90% used = 10% free)','%',100,3),
 'rxRate':('Download / receive rate','MiB/s',1048576,0.25),
 'txRate':('Upload / transmit rate','MiB/s',1048576,0.25),
}
KINDS={'cpu':('cpu',),'cpu-package':('cpu',),'cpu-core':('cpu',),
       'memory':('memory',),'gpu':('util','vram','temperature','power','fan'),
       'sensor':('temperature',),'disk':('busy',),'volume':('spaceUsed',),'interface':('rxRate','txRate'),'process':('cpu','rss'),'process-name':('cpu','rss')}


def clean_target(target):
    if not isinstance(target,dict) or target.get('kind') not in KINDS:return None
    kind=target['kind'];result={'kind':kind}
    if kind in ('cpu-package','cpu-core','gpu','sensor','process-name','disk','volume','interface'):
        key=target.get('selector')
        if not isinstance(key,str) or not key or len(key)>500:return None
        if kind=='cpu-core' and (not key.isdigit() or int(key)>8191):return None
        result['selector']=key
    if kind=='process':
        pid,started=target.get('pid'),target.get('started')
        if type(pid) is not int or pid<1 or type(started) not in (int,float) or not math.isfinite(started) or started<=0:return None
        result.update(pid=pid,started=started)
    return result


def gpu_list(sample):
    if 'gpus' in sample:return sample['gpus']
    gpu=sample.get('gpu') or {}
    return [dict(gpu,id=gpu.get('id','index:0'),index=0)] if gpu else []


def catalog(sample):
    result=[]
    def add(identity,label,target):
        metrics=[]
        for key in KINDS[target['kind']]:
            title,unit,maximum,_=METRICS[key]
            if key=='cpu':
                maximum=819200 if target['kind'] in ('process','process-name') else 100
                title+=' (one logical CPU = 100%)' if target['kind'] in ('process','process-name') else ' (total capacity of target)'
            metrics.append({'id':key,'name':title,'unit':unit,'maximum':maximum,'minimum':0.1 if key in ('rxRate','txRate') else 1})
        result.append({'id':identity,'label':label,'target':target,'metrics':metrics})
    add('cpu:all','All CPUs · total machine',{'kind':'cpu'})
    add('memory:all','System RAM · all memory',{'kind':'memory'})
    for cpu in sample.get('cpus',[]):add('cpu-package:'+cpu['id'],cpu['label']+' · '+str(cpu['threads'])+' threads',{'kind':'cpu-package','selector':cpu['id']})
    for identity in sample.get('cpuIds',list(range(len(sample.get('cores',[]))))):add('cpu-core:'+str(identity),'Logical CPU '+str(identity),{'kind':'cpu-core','selector':str(identity)})
    for gpu in gpu_list(sample):
        identity=gpu.get('id','index:'+str(gpu.get('index',0)))
        add('gpu:'+identity,'GPU '+str(gpu.get('index',0))+' · '+gpu.get('name','Unknown GPU'),{'kind':'gpu','selector':identity})
    for sensor in sample.get('temperatures',[]):add('sensor:'+sensor['id'],'Temperature · '+sensor['label'],{'kind':'sensor','selector':sensor['id']})
    for disk in sample.get('disks',[]):add(disk['id'],'Disk · '+disk['label'],{'kind':'disk','selector':disk['id']})
    for volume in sample.get('volumes',[]):add(volume['id'],'Storage · '+volume['label'],{'kind':'volume','selector':volume['id']})
    for interface in sample.get('interfaces',[]):add(interface['id'],'Network · '+interface['label'],{'kind':'interface','selector':interface['id']})
    processes=sample.get('alertProcesses',sample.get('processes',[]))
    for name in sorted({row['name'] for row in processes})[:512]:add('process-name:'+name,'Processes named '+name+' · combined',{'kind':'process-name','selector':name})
    for row in sorted(processes,key=lambda r:(r['name'],r['pid']))[:4096]:
        add('process:'+str(row['pid'])+':'+str(row['started']),row['name']+' · PID '+str(row['pid']),{'kind':'process','pid':row['pid'],'started':row['started']})
    return result


def reading(sample,target,metric):
    kind=target['kind'];selector=target.get('selector')
    if kind=='cpu':return sample.get('cpu')
    if kind=='memory':return sample.get('memory')
    if kind=='cpu-core':
        cores=sample.get('cores',[]);identities=sample.get('cpuIds',list(range(len(cores))))
        return cores[identities.index(int(selector))] if int(selector) in identities else None
    if kind=='cpu-package':return next((c.get('util') for c in sample.get('cpus',[]) if c['id']==selector),None)
    if kind=='sensor':return next((s.get('temperature') for s in sample.get('temperatures',[]) if s['id']==selector),None)
    if kind=='gpu':
        gpu=next((g for g in gpu_list(sample) if g.get('id')==selector),None)
        if not gpu:return None
        if metric=='vram':
            used,total=gpu.get('used'),gpu.get('total')
            return used/total*100 if type(used) in (int,float) and type(total) in (int,float) and total>0 else None
        return gpu.get(metric)
    if kind in ('disk','volume','interface'):
        key={'disk':'disks','volume':'volumes','interface':'interfaces'}[kind]
        row=next((item for item in sample.get(key,[]) if item.get('id')==selector),None)
        if not row:return None
        if kind=='disk':return row.get('busy')
        if kind=='volume':
            free=row.get('freePercent')
            return 100-free if type(free) in (int,float) and math.isfinite(free) and 0<=free<=100 else None
        if row.get('isUp') is not True:return None
        value=row.get(metric)
        return value/1048576 if type(value) in (int,float) and math.isfinite(value) and value>=0 else None
    rows=sample.get('alertProcesses',sample.get('processes',[]))
    matches=[r for r in rows if (r['pid']==target['pid'] and r['started']==target['started'])] if kind=='process' else [r for r in rows if r['name']==selector]
    if not matches:return None
    if metric=='rss':return sum(r['memory'] for r in matches)
    # Existing process rows are normalized to machine capacity. Convert to the
    # conventional per-logical-CPU scale for process-specific alert rules.
    values=[r.get('cpuOneCore',r['cpu']*max(1,len(sample.get('cores',[]))) if r.get('cpu') is not None else None) for r in matches]
    return sum(values) if all(v is not None for v in values) else None
