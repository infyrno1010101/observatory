"""Bounded, measured phase-space paths. Publication work only, never frame work."""
import math
import statistics
from PySide6.QtCore import QObject, Signal, Property, Slot
from PySide6.QtGui import QImage, qRgba
from PySide6.QtQuick import QQuickImageProvider
from alert_targets import gpu_list

LIMIT = 120


def known(value):
    return type(value) in (int, float) and math.isfinite(value) and value >= 0


def nice_max(value):
    if not known(value) or value <= 0:
        return 1.
    power = 10 ** math.floor(math.log10(value))
    return next(step * power for step in (1, 2, 5, 10) if step * power >= value)


def build_portrait(samples, disk_id='', gpu_id=''):
    samples = samples[-LIMIT:]
    devices = {row['id']: row.get('label', row['id']) for s in samples for row in s.get('disks', [])}
    choices = [{'id': key, 'name': devices[key]} for key in sorted(devices)]
    if not disk_id and choices:
        disk_id = choices[0]['id']
    if not gpu_id:
        inventories = [gpu_list(s) for s in samples]
        gpu_id = next((rows[0].get('id', 'index:0') for rows in reversed(inventories) if rows), '')
    times = [s.get('monotonic') for s in samples]
    intervals = [b-a for a,b in zip(times,times[1:]) if known(a) and known(b) and b>a]
    typical = statistics.median(intervals) if intervals else 1.5
    span = times[-1]-times[0] if len(times)>1 and known(times[0]) and known(times[-1]) else 0
    raw = [[], [], [], []]
    for s in samples:
        p = s.get('pressure') or {}
        disk = next((d for d in s.get('disks', []) if d.get('id')==disk_id), {})
        rates = [disk.get('readRate'), disk.get('writeRate')]
        rate = sum(rates)/2**20 if all(known(v) for v in rates) else None
        gpu = next((g for g in gpu_list(s) if g.get('id', 'index:0')==gpu_id), {})
        used,total = gpu.get('used'),gpu.get('total')
        vram = used/total*100 if known(used) and known(total) and total>0 else None
        pairs = [(s.get('cpu'),p.get('cpu')), (s.get('memory'),p.get('memory')),
                 (rate,p.get('io')), (gpu.get('util'),vram)]
        for rows,(x,y) in zip(raw,pairs): rows.append((x,y))
    io_max = nice_max(max((x for x,y in raw[2] if known(x)), default=0))
    specs = [('CPU', 'CPU utilization', 'CPU PSI some avg10', '%',100.),
             ('MEMORY', 'Physical RAM', 'Memory PSI some avg10', '%',100.),
             ('I/O', 'Read + write', 'I/O PSI some avg10', 'MiB/s',io_max),
             ('GPU', 'GPU utilization', 'VRAM occupancy', '%',100.)]
    image = QImage(LIMIT,12,QImage.Format_RGBA8888);image.fill(qRgba(0,0,0,255))
    planes = []
    for plane,(rows,spec) in enumerate(zip(raw,specs)):
        title,xlabel,ylabel,unit,xmax = spec
        points = []
        for i,(x,y) in enumerate(rows):
            valid = known(x) and known(y)
            connected = bool(i and valid and points[-1]['valid'] and known(times[i]) and known(times[i-1]) and 0<times[i]-times[i-1]<=2.5*typical)
            age = (times[i]-times[0])/span if span and known(times[i]) else 1.
            nx = min(1.,x/xmax) if known(x) else 0.
            ny = min(1.,y/100) if known(y) else 0.
            points.append(dict(x=x if known(x) else None,y=y if known(y) else None,nx=nx,ny=ny,t=age,valid=valid,connected=connected))
            ix,iy,it = (round(v*65535) for v in (nx,ny,age))
            image.setPixel(i,plane,qRgba(ix>>8,ix&255,iy>>8,255))
            image.setPixel(i,plane+4,qRgba(iy&255,it>>8,it&255,255))
            image.setPixel(i,plane+8,qRgba(255 if valid else 0,255 if connected else 0,0,255))
        planes.append(dict(name=title,xLabel=xlabel,yLabel=ylabel,unit=unit,xMax=xmax,points=points))
    gpu_name=next((g.get('name',gpu_id) for s in reversed(samples) for g in gpu_list(s) if g.get('id','index:0')==gpu_id),gpu_id or 'No GPU')
    return dict(planes=planes,count=len(samples),gpuLabel=gpu_name,diskId=disk_id,diskLabel=devices.get(disk_id,disk_id or 'No disk'),diskChoices=choices,gpuId=gpu_id),image


class PortraitModel(QObject):
    changed = Signal()
    def __init__(self, monitor):
        super().__init__(monitor)
        self.monitor=monitor;self.disk_id='';self.revision=0;self._signature=None;self._samples=()
        self._state,self.image=build_portrait([])
        monitor.changed.connect(self.refresh)
        self.refresh()

    @Property('QVariantMap',notify=changed)
    def state(self):
        return dict(self._state,revision=self.revision)

    @Slot(str)
    def selectDisk(self,identity):
        if identity not in [c['id'] for c in self._state['diskChoices']]: return
        self.disk_id=identity;self._signature=None;self.refresh()

    def refresh(self):
        if self.monitor.theme_data['id'] not in ('attractor','shared-attractor'): return
        samples=self.monitor.visibleSamples()
        # Frozen/replay cursor changes reuse the immutable retained-window texture.
        signature=(tuple(id(s) for s in samples),self.disk_id,self.monitor.display_gpu_id)
        if signature==self._signature: return
        self._state,self.image=build_portrait(samples,self.disk_id,self.monitor.display_gpu_id)
        self.disk_id=self._state['diskId'];self.revision+=1
        self._samples=tuple(samples)  # Keep identity signature addresses alive, even while inactive.
        self._signature=(tuple(id(s) for s in samples),self.disk_id,self.monitor.display_gpu_id)
        self.changed.emit()


class PortraitProvider(QQuickImageProvider):
    def __init__(self, model):
        super().__init__(QQuickImageProvider.Image);self.model=model
    def requestImage(self,identifier,size,requestedSize):
        if size is not None:
            size.setWidth(LIMIT);size.setHeight(12)
        return self.model.image.copy()
