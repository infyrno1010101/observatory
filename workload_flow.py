"""Identity-stable, bounded workload ribbons backed by the visible directory.

All work happens on telemetry/selection/view publication. No frame callbacks.
"""
import hashlib
import math
from PySide6.QtCore import QObject, Signal, Property
from PySide6.QtGui import QImage, qRgba
from PySide6.QtQuick import QQuickImageProvider
from rows_model import display_record

LIMIT=12
PALETTE=((88,129,191),(69,143,224),(77,211,229),(132,232,174),(255,178,74),(255,89,99))
CPU_STOPS=(0.,.1,1.,5.,20.,100.)
MEMORY_STOPS=(0.,64.,256.,1024.,4096.,16384.)
HEATS=(0.,.16,.34,.55,.78,1.)
UNKNOWN=(111,123,139)


def known(value):
    return type(value) in (int,float) and math.isfinite(value) and value>=0


def identity(row,kind):
    return kind,int(row['pid']),float(row['started'])


def heat_color(value,metric):
    """Fixed absolute scale: list composition never changes a workload's color."""
    if not known(value): return 0.,UNKNOWN
    stops=CPU_STOPS if metric==0 else MEMORY_STOPS
    value=min(value,stops[-1])
    for i in range(len(stops)-1):
        if value<=stops[i+1]:
            p=(value-stops[i])/(stops[i+1]-stops[i])
            return HEATS[i]+p*(HEATS[i+1]-HEATS[i]),tuple(round(a+p*(b-a)) for a,b in zip(PALETTE[i],PALETTE[i+1]))
    return 1.,PALETTE[-1]


def hex_color(rgb):return '#'+''.join(f'{c:02x}' for c in rgb)


class WorkloadFlow(QObject):
    changed=Signal()
    def __init__(self,monitor):
        super().__init__(monitor)
        self.monitor=monitor;self._state={};self._slots={};self._context=None;self.revision=0;self._generation=0;self._sample_token=None;self._birth={}
        self.image=QImage(LIMIT,3,QImage.Format_RGBA8888);self.image.fill(qRgba(0,0,0,255))
        self.refresh()

    @Property('QVariantMap',notify=changed)
    def state(self):return self._state

    def refresh(self):
        m=self.monitor
        if m.theme_data['id'] not in ('attractor','shared-attractor','event-horizon','shared-event-horizon'):return
        mode=m.view_mode;kind='family' if mode==1 else 'process'
        metric=2 if mode==2 else m.sort_mode
        field=('cpu','memory','gpuMemory')[metric]
        rows=m.rows.rows
        context=(mode,m.filter_text,repr(m.family_focus) if mode==3 else '')
        token=m.visibleSample().get('monotonic')
        if token!=self._sample_token:self._generation+=1;self._sample_token=token
        if context!=self._context:self._slots={};self._birth={};self._context=context
        selected=(m.selection['kind'],m.selection['pid'],float(m.selection['started'])) if m.selection else None
        target=list(rows[:LIMIT]);rank={identity(r,kind):i+1 for i,r in enumerate(rows)}
        pinned=False
        if selected and selected not in {identity(r,kind) for r in target}:
            picked=next((r for r in rows if identity(r,kind)==selected),None)
            if picked:
                if len(target)==LIMIT:target[-1]=picked
                else:target.append(picked)
                pinned=True
        wanted={identity(r,kind) for r in target}
        self._slots={k:v for k,v in self._slots.items() if k in wanted}
        self._birth={k:v for k,v in self._birth.items() if k in wanted}
        # Compact only after a large membership contraction, never for rank swaps.
        used=set(self._slots.values())
        empty_page=bool(used) and any(not used.intersection(range(b,b+6)) for b in range(0,max(used),6))
        if used and (max(used)>=2*max(1,len(target)) or empty_page):
            self._slots={k:i for i,k in enumerate(sorted(self._slots,key=self._slots.get))}
        free=[i for i in range(LIMIT) if i not in self._slots.values()]
        for row in target:
            key=identity(row,kind)
            if key not in self._slots:self._slots[key]=free.pop(0);self._birth[key]=self._generation
        slots=[dict(slot=i,occupied=False) for i in range(LIMIT)]
        for row in target:
            key=identity(row,kind);slot=self._slots[key]
            value=row.get(field);valid=known(value)
            count=row.get('count',1)
            gpu_known=row.get('gpuKnown',1 if count==1 and known(row.get('gpuMemory')) else 0)
            partial=metric==2 and kind=='family' and valid and gpu_known<count
            heat,rgb=heat_color(value,metric)
            uid=f'{kind}/{key[1]}/{key[2]!r}'
            slots[slot]=dict(display_record(row),slot=slot,occupied=True,kind=kind,key=uid,
                rank=rank[key],value=value if valid else None,known=valid,partial=partial,
                heat=heat,color=hex_color(rgb),rgb=rgb,seed=hashlib.sha256(uid.encode()).digest()[0]/255,
                selected=key==selected,pinned=pinned and key==selected,newToView=m.replay is None and m.frozen is None and self._generation-self._birth.get(key,0)<2)
        occupied=[r for r in slots if r['occupied']]
        live_search=mode==0 and bool(m.filter_text) and m.replay is None and m.frozen is None
        scope=('filtered live directory (up to 500)' if live_search else ('retained processes','retained families','reported GPU processes','retained family members')[mode])
        stops=CPU_STOPS if metric==0 else MEMORY_STOPS
        labels=('0','.1','1','5','20','≥100%') if metric==0 else ('0','64','256','1,024','4,096','≥16,384 MiB')
        state=dict(slots=slots,slotCount=max(self._slots.values(),default=-1)+1,visibleCount=len(occupied),directoryCount=len(rows),scope=scope,
            metric=metric,field=field,title=('CPU · % of whole machine',('Family Σ RSS · MiB' if kind=='family' else 'Resident memory · MiB (RSS)'),'Reported GPU memory · MiB')[metric],
            unit='%' if metric==0 else ' MiB',kind=kind,
            legend=[dict(value=v,label=label,color=hex_color(c),heat=h) for v,label,c,h in zip(stops,labels,PALETTE,HEATS)],
            selectedSlot=next((r['slot'] for r in occupied if r['selected']),-1),logicalCpus=len(m.visibleSample().get('cores',[])),
            knownCount=sum(r['known'] for r in occupied),partialCount=sum(r['partial'] for r in occupied),
            active=any(r['known'] and r['value']>0 for r in occupied),filter=m.filter_text)
        previous={k:v for k,v in self._state.items() if k!='revision'}
        if state==previous:return
        image=QImage(LIMIT,3,QImage.Format_RGBA8888);image.fill(qRgba(0,0,0,255))
        for row in occupied:
            i=row['slot'];r,g,b=row['rgb']
            image.setPixel(i,0,qRgba(r,g,b,255))
            image.setPixel(i,1,qRgba(max(round(row['heat']*255),1 if row['known'] and row['value']>0 else 0),128 if row['partial'] else 255 if row['known'] else 0,255,255))
            image.setPixel(i,2,qRgba(round(row['seed']*255),255 if row['selected'] else 0,0,255))
        self.image=image;self.revision+=1;self._state=dict(state,revision=self.revision);self.changed.emit()


class WorkloadFlowProvider(QQuickImageProvider):
    def __init__(self,model):super().__init__(QQuickImageProvider.Image);self.model=model
    def requestImage(self,identifier,size,requestedSize):
        if size is not None:size.setWidth(LIMIT);size.setHeight(3)
        return self.model.image.copy()
