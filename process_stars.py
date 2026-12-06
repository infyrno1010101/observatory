"""Bounded process-star data, rebuilt only on publications or interaction.

Color uses absolute resource scales. Core area uses matching-scope RSS, never
just the rendered subset. Motion is computed by the GPU, not Python callbacks.
"""
import hashlib
import math
from PySide6.QtCore import QObject,Signal,Property,Slot
from PySide6.QtGui import QImage,qRgba
from PySide6.QtQuick import QQuickImageProvider
from workload_flow import known,identity,heat_color,hex_color
from rows_model import display_record

LIMIT=32
PERIOD=240.

class ProcessStars(QObject):
    changed=Signal()
    def __init__(self,monitor):
        super().__init__(monitor);self.monitor=monitor;self.enabled=True
        self._state={};self._slots={};self._birth={};self._offsets={};self._context=None;self._live_keys=[];self._live_token=None;self._live_context=None;self.revision=0
        self.image=QImage(LIMIT,5,QImage.Format_RGBA8888);self.image.fill(qRgba(0,0,0,255));self.refresh()

    @Property('QVariantMap',notify=changed)
    def state(self):return self._state

    @Slot(bool)
    def setActive(self,enabled):
        self.enabled=enabled
        if enabled:self.refresh()

    @Slot(int,str,float,result=bool)
    def setOffset(self,slot,key,offset):
        m=self.monitor
        if m.replay is not None or (m.frozen is not None and self._state.get('canonical',True)):return False
        if not 0<=slot<LIMIT:return False
        row=self._state['slots'][slot]
        if not row.get('occupied') or row['key']!=key or not math.isfinite(offset):return False
        offset=offset%PERIOD
        if offset==row['phaseOffset']:return True
        # Releasing a pin changes one clock offset, not the workload population,
        # resource readings, ranks or colors. Preserve the rest of the snapshot.
        self._offsets[key]=offset
        slots=list(self._state['slots']);slots[slot]=dict(row,phaseOffset=offset)
        image=self.image.copy();packed=round(offset/PERIOD*65535)
        image.setPixel(slot,4,qRgba(packed>>8,packed&255,0,255))
        self.image=image;self.revision+=1;self._state=dict(self._state,slots=slots,revision=self.revision)
        self.changed.emit();return True

    def refresh(self):
        m=self.monitor
        if not self.enabled or m.theme_data['id'] not in ('event-horizon','shared-event-horizon'):return
        kind='family' if m.view_mode==1 else 'process';metric=2 if m.view_mode==2 else m.sort_mode
        field=('cpu','memory','gpuMemory')[metric];rows=m.rows.rows
        historic=m.replay is not None or m.frozen is not None
        context=(m.view_mode,m.filter_text,metric,repr(m.family_focus) if m.view_mode==3 else '')
        if context!=self._context:self._slots={};self._birth={};self._context=context
        now=m.visibleSample().get('monotonic',0.) or 0.
        held_current=historic and m.replay is None and now==self._live_token and context==self._live_context
        canonical=historic and not held_current
        if canonical:self._slots={};self._birth={};self._offsets={}
        bykey={identity(r,kind):r for r in rows}
        ranked=list(rows)
        ram=sorted(rows,key=lambda r:((r.get('memory') if known(r.get('memory')) else -1),r['pid'],r['started']),reverse=True)
        # Balanced population: hot processes and large memory residents, deduplicated.
        desired=[];seen=set()
        for i in range(len(rows)):
            for source in (ranked,ram):
                key=identity(source[i],kind)
                if key not in seen:desired.append(key);seen.add(key)
            if len(desired)>=LIMIT:break
        desired=desired[:LIMIT]
        natural=set(desired)
        selected=(m.selection['kind'],m.selection['pid'],float(m.selection['started'])) if m.selection else None
        if selected in bykey and selected not in desired:
            if len(desired)==LIMIT:desired[-1]=selected
            else:desired.append(selected)
        # Keep recent entrants for12sample-seconds, but never retain an unobserved identity.
        kept=[key for key in sorted(self._slots,key=self._slots.get) if key in bykey and (key in desired or (not historic and 0<=now-self._birth.get(key,now)<12))]
        if selected in bykey and selected not in kept:
            if len(kept)==LIMIT:kept.pop()
            kept.append(selected)
        for key in desired:
            if len(kept)>=LIMIT:break
            if key not in kept:kept.append(key)
        # After dwell expires, replace demoted members, preserving common slots.
        if not historic:
            for key in desired:
                if key in kept:continue
                victim=next((k for k in reversed(kept) if k not in desired and k!=selected and now-self._birth.get(k,now)>=12),None)
                if victim is not None:kept.remove(victim);kept.append(key)
        else:kept=[k for k in self._live_keys if k in bykey] if held_current else desired
        if selected in bykey and selected not in kept:
            if len(kept)==LIMIT:kept[-1]=selected
            else:kept.append(selected)
        wanted=set(kept);self._slots={k:v for k,v in self._slots.items() if k in wanted}
        self._birth={k:v for k,v in self._birth.items() if k in wanted}
        free=[i for i in range(LIMIT) if i not in self._slots.values()]
        for key in kept:
            if key not in self._slots:self._slots[key]=free.pop(0);self._birth[key]=now
        total=sum(r['memory'] for r in rows if known(r.get('memory')))
        ram_known=sum(known(r.get('memory')) for r in rows)
        slots=[dict(slot=i,occupied=False) for i in range(LIMIT)]
        for key in kept:
            row=bykey[key];slot=self._slots[key];uid=f'{kind}/{key[1]}/{key[2]!r}'
            digest=hashlib.sha256(uid.encode()).digest();seed=int.from_bytes(digest[:2],'big')/65535;angle=digest[2]/255
            val=row.get(field);valid=known(val);heat,rgb=heat_color(val,metric)
            rss=row.get('memory');rss_known=known(rss);share=rss/total if rss_known and total>0 else 0. if rss_known else None
            raw_radius=38*math.sqrt(share) if share is not None else 6.
            radius=round(min(12.,max(2.,raw_radius))*255/16)*16/255
            count=row.get('count',1);gpu_known=row.get('gpuKnown',1 if count==1 and known(row.get('gpuMemory')) else 0)
            partial=metric==2 and kind=='family' and valid and gpu_known<count
            display_row=display_record(row)
            for reading in ('cpu','memory','gpuMemory'):
                if not known(display_row.get(reading)):display_row[reading]=None
            slots[slot]=dict(display_row,occupied=True,slot=slot,kind=kind,key=uid,known=valid,value=val if valid else None,
                partial=partial,color=hex_color(rgb),rgb=rgb,heat=heat,seed=seed,angle=angle,
                ramKnown=rss_known,ramShare=share,radius=radius,sizeClamped=rss_known and (raw_radius<2 or raw_radius>12),
                phaseOffset=0. if canonical else self._offsets.get(uid,0.),selected=key==selected,
                pinned=key==selected and key not in natural)
        occupied=[r for r in slots if r['occupied']]
        if not historic:self._live_keys=list(kept);self._live_token=now;self._live_context=context
        self._offsets={r['key']:self._offsets.get(r['key'],0.) for r in occupied}
        # Compact only the name-list pages; GPU positions depend on identity, not slot.
        rank={identity(row,kind):i for i,row in enumerate(rows)}
        display=[r['slot'] for r in sorted(occupied,key=lambda r:rank[identity(r,kind)])]
        base={k:v for k,v in m.flow.state.items() if k not in ('slots','revision','selectedSlot','visibleCount','slotCount','active')}
        state=dict(base,slots=slots,displaySlots=display,slotCount=len(display),visibleCount=len(display),
            selectedSlot=next((r['slot'] for r in occupied if r['selected']),-1),active=bool(occupied),
            canonical=canonical,scopeRamMiB=total,ramKnownCount=ram_known,ramDirectoryCount=len(rows),period=PERIOD)
        if state=={k:v for k,v in self._state.items() if k!='revision'}:return
        image=QImage(LIMIT,5,QImage.Format_RGBA8888);image.fill(qRgba(0,0,0,255))
        for r in occupied:
            i=r['slot'];red,green,blue=r['rgb'];seed=round(r['seed']*65535);offset=round(r['phaseOffset']/PERIOD*65535)
            image.setPixel(i,0,qRgba(red,green,blue,255))
            image.setPixel(i,1,qRgba(max(round(r['heat']*255),1 if r['known'] and r['value']>0 else 0),128 if r['partial'] else 255 if r['known'] else 0,255,255))
            image.setPixel(i,2,qRgba(round(r['radius']*255/16),255 if r['ramKnown'] else 0,255 if r['sizeClamped'] else 0,255))
            image.setPixel(i,3,qRgba(seed>>8,seed&255,round(r['angle']*255),255))
            image.setPixel(i,4,qRgba(offset>>8,offset&255,0,255))
        self.image=image;self.revision+=1;self._state=dict(state,revision=self.revision);self.changed.emit()

class ProcessStarsProvider(QQuickImageProvider):
    def __init__(self,model):super().__init__(QQuickImageProvider.Image);self.model=model
    def requestImage(self,identifier,size,requestedSize):
        if size is not None:size.setWidth(LIMIT);size.setHeight(5)
        return self.model.image.copy()
