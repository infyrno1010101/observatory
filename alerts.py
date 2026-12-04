"""Live threshold crossings with dwell, hysteresis and bounded durable history."""
from collections import deque
from copy import deepcopy
from datetime import datetime
import json
import math
import re
from alert_targets import clean_target, KINDS, METRICS, reading
from pathlib import Path
from preferences_io import atomic_json
import temperature

RULES = {
    'cpu': ('CPU utilization', '%', 90, 100, 5),
    'memory': ('System memory usage', '%', 90, 100, 5),
    'gpu': ('GPU 0 utilization', '%', 90, 100, 5),
    'temperature': ('GPU 0 temperature', '°C', 85, 120, 3),
    'vram': ('GPU 0 memory usage', '%', 90, 100, 5),
}
DEFAULT_CONFIG = {'custom':[], 'dwell':3, 'rules':{key:{'enabled':False,'threshold':spec[2]} for key,spec in RULES.items()}}


def clean_config(config):
    result=deepcopy(DEFAULT_CONFIG)
    if not isinstance(config,dict):return result
    if type(config.get('dwell')) is int and 0<=config['dwell']<=86400:result['dwell']=config['dwell']
    rules=config.get('rules',{})
    if not isinstance(rules,dict):return result
    for key,spec in RULES.items():
        rule=rules.get(key,{})
        if not isinstance(rule,dict):continue
        if type(rule.get('enabled')) is bool:result['rules'][key]['enabled']=rule['enabled']
        value=rule.get('threshold')
        if type(value) in (int,float) and math.isfinite(value) and 1<=value<=spec[3]:result['rules'][key]['threshold']=float(value) if key=='temperature' else round(value)
    for key in RULES:
        rule=rules.get(key,{})
        duration=rule.get('duration') if isinstance(rule,dict) else None
        if type(duration) is int and 0<=duration<=86400:result['rules'][key]['duration']=duration
    custom=config.get('custom',[])
    if isinstance(custom,list):
        seen=set()
        for rule in custom[:64]:
            if not isinstance(rule,dict):continue
            identity=rule.get('id');target=clean_target(rule.get('target'));metric=rule.get('metric')
            if not isinstance(identity,str) or not re.fullmatch(r'[a-zA-Z0-9_-]{1,64}',identity) or identity in seen or target is None or metric not in KINDS[target['kind']]:continue
            threshold,duration=rule.get('threshold'),rule.get('duration')
            maximum=100 if metric=='cpu' and target['kind'] not in ('process','process-name') else METRICS[metric][2]
            if type(threshold) not in (int,float) or not math.isfinite(threshold) or not (0.1 if metric in ('rxRate','txRate') else 1)<=threshold<=maximum or type(duration) is not int or not 0<=duration<=86400:continue
            label=rule.get('label','Custom rule')
            if not isinstance(label,str):continue
            result['custom'].append({'id':identity,'target':target,'metric':metric,'threshold':threshold,'duration':duration,'enabled':rule.get('enabled') is True,'label':label[:600]})
            seen.add(identity)
    return result


class AlertEngine:
    def __init__(self, config=None, path=None):
        self.config=clean_config(config);self.path=Path(path) if path else None
        self.temperature_unit='C'
        self.on_event=None;self.capture=None;self.last_time=None;self.pending={};self.active={};self.events=deque(maxlen=500);self.unread=0;self.error=''
        if self.path:
            try:
                if self.path.stat().st_size>1024*1024:raise ValueError('Event file exceeds 1 MiB')
                rows=json.loads(self.path.read_text())
                if isinstance(rows,list):
                    for event in rows[-500:]:
                        if isinstance(event,dict) and all(isinstance(event.get(k),str) for k in ('time','kind','message')):
                            clean={k:event[k][:1000] for k in ('time','kind','message')}
                            evidence=event.get('evidence')
                            if isinstance(evidence,dict) and re.fullmatch(r'[0-9a-f]{32}',str(evidence.get('id',''))):
                                clean['evidence']={'id':evidence['id']}
                            self.events.append(clean)
            except (OSError,ValueError):pass

    def record(self, kind, message, context=None):
        self.events.append({'time':datetime.now().astimezone().isoformat(timespec='seconds'),'kind':kind,'message':message})
        if kind=='triggered' and self.capture and context:
            evidence=self.capture(context)
            if evidence:self.events[-1]['evidence']=evidence
        self.unread=min(500,self.unread+1)
        while len(json.dumps(list(self.events),ensure_ascii=True).encode())>1024*1024 and len(self.events)>1:self.events.popleft()
        if self.path:
            try:atomic_json(self.path,list(self.events));self.error=''
            except OSError as error:self.error='Could not save event history: '+str(error)
        if self.on_event:self.on_event(dict(self.events[-1]))

    def definitions(self):
        result={}
        for key,spec in RULES.items():
            rule=self.config['rules'][key]
            result[key]=dict(rule,label=spec[0],unit=spec[1],hysteresis=spec[4],duration=rule.get('duration',self.config['dwell']))
        for rule in self.config['custom']:
            result['custom:'+rule['id']]=dict(rule,unit=METRICS[rule['metric']][1],hysteresis=min(METRICS[rule['metric']][3],rule['threshold']*0.25) if rule['metric'] in ('rxRate','txRate') else METRICS[rule['metric']][3])
        return result

    def configure(self, config):
        old=self.definitions();self.config=clean_config(config);new=self.definitions()
        for key in set(old)|set(new):
            if old.get(key)!=new.get(key):
                self.pending.pop(key,None)
                if key in self.active:
                    del self.active[key];self.record('configuration',old[key]['label']+': active alert reset after rule change')

    def evaluate(self, sample):
        definitions=self.definitions()
        if sample.get('error'):
            self.pending.clear();changed=bool(self.active)
            for key in list(self.active):self.record('unavailable',definitions[key]['label']+': live collection unavailable; alert state is unknown')
            self.active.clear();return changed
        gpu=sample.get('gpu') or {}
        values={'cpu':sample.get('cpu'),'memory':sample.get('memory'),
                'gpu':gpu.get('util'),
                'temperature':gpu.get('temperature'),
                'vram':gpu.get('used',0)/gpu['total']*100 if type(gpu.get('used')) in (int,float) and type(gpu.get('total')) in (int,float) and gpu['total']>0 else None}
        now=sample.get('monotonic');changed=False
        if type(now) not in (int,float) or not math.isfinite(now):return False
        if self.last_time is not None and (now<=self.last_time or now-self.last_time>3):self.pending.clear()
        self.last_time=now
        for key,rule in definitions.items():
            if not rule['enabled']:continue
            value=reading(sample,rule['target'],rule['metric']) if key.startswith('custom:') else values[key]
            label,unit=rule['label'],rule['unit']
            if type(value) not in (int,float) or not math.isfinite(value):
                self.pending.pop(key,None)
                if key in self.active:
                    del self.active[key];self.record('unavailable',label+': reading unavailable; alert state is unknown');changed=True
                continue
            if key in self.active:
                if value<=max(0,rule['threshold']-rule['hysteresis']):
                    del self.active[key];self.record('recovered',label+' recovered to '+(temperature.formatted(value,self.temperature_unit) if unit=='°C' else (f'{value:.3f}{unit}' if unit=='MiB/s' else f'{value:.1f}{unit}')));changed=True
            elif value>=rule['threshold']:
                started=self.pending.setdefault(key,now)
                if now-started>=rule['duration']:
                    self.active[key]=True;self.pending.pop(key,None)
                    measured=temperature.formatted(value,self.temperature_unit) if unit=='°C' else (f'{value:.3f}{unit}' if unit=='MiB/s' else f'{value:.1f}{unit}')
                    threshold=temperature.formatted(rule['threshold'],self.temperature_unit) if unit=='°C' else str(rule['threshold'])+unit
                    self.record('triggered',f'{label} reached {measured} (threshold {threshold}, duration {rule["duration"]}s)',
                                {'rule':key,'value':value,'threshold':rule['threshold'],'duration':rule['duration']});changed=True
            else:self.pending.pop(key,None)
        return changed

    def clear(self):
        self.events.clear();self.unread=0
        if self.path:atomic_json(self.path,[])
        self.error=''
