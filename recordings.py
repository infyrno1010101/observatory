"""Portable, bounded telemetry windows. No executable theme/configuration content."""
import json
import math
import os
from pathlib import Path
import tempfile

FORMAT = 'observatory-window'
MAX_BYTES = 32 * 1024 * 1024


def number(value, name, nullable=False, low=0, high=None):
    if nullable and value is None:
        return
    try:
        valid = type(value) in (int,float) and math.isfinite(value) and value >= low and (high is None or value <= high)
    except (OverflowError,TypeError,ValueError):
        valid = False
    if not valid:
        raise ValueError('Invalid numeric field: '+name)


def text(value, name, limit=512):
    if not isinstance(value, str) or len(value) > limit:
        raise ValueError('Invalid text field: '+name)


def integer(value, name, low=0):
    if type(value) is not int or not low <= value <= 2**53-1:
        raise ValueError('Invalid integer field: '+name)


def row(value, family=False):
    if not isinstance(value, dict):
        raise ValueError('Invalid process row')
    integer(value.get('pid'), 'pid')
    for name in ('started', 'cpu', 'memory'):
        number(value.get(name), name, nullable=name=='cpu')
    for name in ('name', 'user'):
        text(value.get(name), name)
    number(value.get('gpuMemory'), 'gpuMemory', nullable=True)
    if 'cpuOneCore' in value:number(value['cpuOneCore'],'cpuOneCore',nullable=True)
    if family:
        integer(value.get('count'), 'count', low=1)
        integer(value.get('gpuKnown'), 'gpuKnown')
        if value['gpuKnown'] > value['count']:
            raise ValueError('Reported GPU members exceed family size')
        text(value.get('source'), 'source')
        members = value.get('members')
        if not isinstance(members, list) or len(members) > 32:
            raise ValueError('Invalid family members')
        for member in members:
            row(member)


def validate(document):
    if not isinstance(document, dict) or document.get('format') != FORMAT or document.get('version') not in (1,2):
        raise ValueError('Unsupported recording format/version')
    text(document.get('host'), 'host')
    samples = document.get('samples')
    if not isinstance(samples, list) or not 1 <= len(samples) <= 120:
        raise ValueError('Recording must contain 1–120 samples')
    previous = None
    for sample in samples:
        if not isinstance(sample, dict):
            raise ValueError('Invalid sample')
        for key in ('monotonic', 'cpu', 'memory', 'memoryUsed', 'memoryTotal', 'rx', 'tx', 'disk'):
            number(sample.get(key), key, high=100 if key in ('cpu', 'memory', 'disk') else None,nullable=key in ('rx','tx','disk'))
        if previous is not None and sample['monotonic'] <= previous:
            raise ValueError('Sample times must be strictly increasing')
        previous = sample['monotonic']
        for key in ('processCount', 'familyCount'):
            integer(sample.get(key), key)
        text(sample.get('time'), 'time', 32)
        if 'pressure' in sample:
            pressure=sample['pressure']
            if not isinstance(pressure,dict) or set(pressure)-set(('cpu','memory','io','running','blocked','iowait','steal','swapIn','swapOut')):raise ValueError('Invalid pressure data')
            for key,value in pressure.items():number(value,'pressure.'+key,nullable=True,high=100 if key in ('cpu','memory','io','iowait','steal') else None)
        if 'memoryAvailable' in sample:number(sample['memoryAvailable'],'memoryAvailable',nullable=True)
        cores = sample.get('cores')
        if not isinstance(cores, list) or len(cores) > 8192:
            raise ValueError('Invalid core data')
        for core in cores:
            number(core, 'core', high=100)
        if 'cpuIds' in sample:
            ids=sample['cpuIds']
            if not isinstance(ids,list) or (ids and len(ids)!=len(cores)) or len(ids)>8192:raise ValueError('Invalid CPU identities')
            for identity in ids:integer(identity,'CPU identity')
            if len(set(ids))!=len(ids):raise ValueError('Duplicate CPU identity')
        gpu = sample.get('gpu')
        if not isinstance(gpu, dict):
            raise ValueError('Invalid GPU data')
        if type(gpu.get('available')) is not bool:
            raise ValueError('Invalid GPU availability')
        for key in ('name', 'reason', 'processSource'):
            text(gpu.get(key), 'gpu.'+key)
        for key in ('util', 'used', 'total', 'temperature', 'power', 'powerLimit', 'fan'):
            number(gpu.get(key), 'gpu.'+key, nullable=True, high=100 if key in ('util', 'fan') else None)
        for collection,limit in (('gpus',64),('cpus',256),('temperatures',1024)):
            if collection not in sample:continue
            devices=sample[collection]
            if not isinstance(devices,list) or len(devices)>limit:raise ValueError('Invalid '+collection+' inventory')
            identities=set()
            for device in devices:
                if not isinstance(device,dict):raise ValueError('Invalid inventory device')
                text(device.get('id'),collection+'.id',600)
                if device['id'] in identities:raise ValueError('Duplicate device identity')
                identities.add(device['id'])
                if collection=='gpus':
                    integer(device.get('index'),'gpu index')
                    if type(device.get('available')) is not bool:raise ValueError('Invalid device availability')
                    for field in ('name','reason','processSource'):text(device.get(field),'gpu.'+field)
                    for field in ('util','used','total','temperature','power','powerLimit','fan'):number(device.get(field),'gpu.'+field,nullable=True,high=100 if field=='util' else None)
                elif collection=='cpus':
                    text(device.get('label'),'cpu label');integer(device.get('threads'),'cpu threads');number(device.get('util'),'package utilization',high=100)
                else:
                    text(device.get('label'),'sensor label')
                    for field in ('temperature','high','critical'):number(device.get(field),'sensor.'+field,nullable=True,low=-273.15)
        io_identities=set()
        for collection in ('disks','volumes','interfaces'):
            if collection not in sample:continue
            devices=sample[collection]
            if not isinstance(devices,list) or len(devices)>512:raise ValueError('Invalid '+collection+' inventory')
            for device in devices:
                if not isinstance(device,dict):raise ValueError('Invalid I/O device')
                text(device.get('id'),collection+'.id',1200);text(device.get('label'),collection+'.label',600)
                if device['id'] in io_identities:raise ValueError('Duplicate I/O identity')
                io_identities.add(device['id'])
                if collection=='disks':
                    for field in ('readRate','writeRate','busy'):number(device.get(field),field,nullable=True,high=100 if field=='busy' else None)
                elif collection=='interfaces':
                    for field in ('rxRate','txRate','speed','mtu'):number(device.get(field),field,nullable=True)
                    if device.get('isUp') is not None and type(device['isUp']) is not bool:raise ValueError('Invalid interface status')
                else:
                    for field in ('device','mount'):text(device.get(field),field,4096)
                    for field in ('total','used','free'):number(device.get(field),field)
                    number(device.get('freePercent'),'freePercent',high=100,nullable=True)
                    if device['used']>device['total'] or device['free']>device['total']:raise ValueError('Invalid volume capacity')
        if 'pinnedProcesses' in sample:
            if not isinstance(sample['pinnedProcesses'],list) or len(sample['pinnedProcesses'])>8:raise ValueError('Invalid pinned process count')
            for pinned in sample['pinnedProcesses']:row(pinned)
        for key in ('processes', 'gpuProcesses', 'families'):
            values = sample.get(key)
            if not isinstance(values, list) or len(values) > 100:
                raise ValueError('Invalid row count: '+key)
            for value in values:
                row(value, family=key == 'families')
    return document


def load_recording(path):
    with Path(path).open('rb') as source:
        raw = source.read(MAX_BYTES+1)
    if len(raw) > MAX_BYTES:
        raise ValueError('Recording exceeds 32 MiB')
    try:
        document = json.loads(raw)
    except (ValueError, UnicodeError, RecursionError) as error:
        raise ValueError('Invalid recording JSON') from error
    return validate(document)


def save_recording(path, host, samples):
    document = validate({'format': FORMAT, 'version': 2, 'host': host, 'samples': list(samples)})
    raw = json.dumps(document, ensure_ascii=True, allow_nan=False, separators=(',', ':')).encode()
    if len(raw) > MAX_BYTES:
        raise ValueError('Recording exceeds 32 MiB')
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent, prefix='.recording-', delete=False) as output:
            temporary = Path(output.name)
            output.write(raw)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, path)
    finally:
        if temporary and temporary.exists():
            temporary.unlink()
    return path
