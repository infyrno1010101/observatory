"""Native GPU pixel checks for black-hole highlights; synthetic telemetry only.

Run QT_QPA_PLATFORM=wayland python tools/check_horizon_render.py /tmp/ribbon-check.
"""
import json
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtCore import QPointF,QTimer,QUrl
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from main import Monitor,ROOT
from phase_portrait import PortraitProvider
from terrain_renderer import TerrainProvider
from workload_flow import WorkloadFlowProvider
from process_stars import ProcessStarsProvider

app=QApplication([]);monitor=Monitor('event-horizon');engine=QQmlApplicationEngine()
for name,provider in [('portrait',PortraitProvider(monitor.portrait)),('terrain',TerrainProvider(monitor)),('workloadflow',WorkloadFlowProvider(monitor.flow)),('processstars',ProcessStarsProvider(monitor.stars))]:engine.addImageProvider(name,provider)
for name,value in [('monitor',monitor),('portrait',monitor.portrait),('workloadFlow',monitor.flow),('processStars',monitor.stars)]:engine.rootContext().setContextProperty(name,value)
warnings=[];engine.warnings.connect(lambda rows:warnings.extend(str(row) for row in rows))
engine.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));window=engine.rootObjects()[0];window.findChild(QQuickItem,'event-horizonRoot').setProperty('starsMode',False);window.resize(1200,1000);window.setProperty('atlasQuality',0)
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def check():
 try:
  window.setProperty('atlasQuality',0)  # Preferences have loaded; keep comparison phases fixed.
  root=window.findChild(QQuickItem,'event-horizonRoot');field=window.findChild(QQuickItem,'horizonField')
  assert root.property('gpuField'),'Requires the native GPU renderer'
  def reading(value,sequence):
   row=dict(pid=42,started=1.,ppid=1,name='readable-worker',user='demo',cpu=value,memory=500.,gpuMemory=None)
   monitor.accept(dict(time=str(sequence),monotonic=float(sequence),cpu=value,cores=[value]*8,memory=30.,gpu={},processes=[row],families=[],gpuProcesses=[]))
   QTest.qWait(60)
  labels={}
  def frame(phase,name):
   root.setProperty('phase',phase);QTest.qWait(60)
   whole=window.grabWindow();p=field.mapToScene(QPointF(0,0))
   image=whole.copy(round(p.x()),round(p.y()),round(field.width()),round(field.height()))
   names=whole.copy(round(p.x()+field.width()+12),round(p.y()),round(window.width()-p.x()-field.width()-44),round(field.height()))
   labels[name]=bytes(names.constBits())
   assert not image.isNull();image.save(str(out/(name+'.png')))
   return bytes(image.constBits())
  def changes(a,b):return sum(x!=y for x,y in zip(a,b))
  reading(0.,1);zero=changes(frame(0.,'zero-a'),frame(3.,'zero-b'));assert zero==0,zero
  reading(None,2);unknown=changes(frame(0.,'unknown-a'),frame(3.,'unknown-b'));assert unknown==0,unknown
  reading(20.,3);active=changes(frame(0.,'active-a'),frame(3.,'active-b'));assert active>1000,active
  assert labels['active-a']==labels['active-b'],'Highlight animation affected workload labels'
  reading(40.,4);frame(0.,'updated-reading')
  assert labels['active-a']!=labels['updated-reading'],'Cached workload labels failed to refresh'
  # Hidden page2 values must never change the rendered page1 arcs.
  window.resize(760,600);QTest.qWait(250)
  hidden_pids=set()
  def paged(hidden,sequence):
   rows=[dict(pid=100+j,started=1.+j,ppid=1,name='worker-'+str(j),user='demo',cpu=hidden if 100+j in hidden_pids else 20.-j,memory=500.+j,gpuMemory=None) for j in range(12)]
   monitor.accept(dict(time=str(sequence),monotonic=float(sequence),cpu=30.,cores=[30.]*8,memory=30.,gpu={},processes=rows,families=[],gpuProcesses=[]));QTest.qWait(80)
  paged(.1,5);hidden_pids.update(r['pid'] for r in monitor.flow.state['slots'][6:] if r.get('occupied'));a=frame(1.,'page1-a')
  paged(1.,6);b=frame(1.,'page1-b');assert changes(a,b)==0,'Hidden-page records changed visible arcs'
  scene=window.findChild(QQuickItem,'horizonScene');scene.setProperty('page',1);QTest.qWait(60)
  c=frame(1.,'page2-a');paged(2.,7);d=frame(1.,'page2-b');assert changes(c,d)>1000
  scene.setProperty('page',0)
  window.setProperty('atlasQuality',2);before=root.property('phase');QTest.qWait(100);assert root.property('phase')>before
  monitor.toggleHold();QTest.qWait(60)
  fixed=root.property('phase');QTest.qWait(120);assert root.property('phase')==fixed
  assert not warnings,warnings
  print(json.dumps(dict(gpu=True,zero_changed_bytes=zero,unknown_changed_bytes=unknown,active_changed_bytes=active,hold_stopped=True,labels_unchanged=True,cached_readings_refresh=True,hidden_page_isolated=True,warnings=warnings)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();app.exit(1)
QTimer.singleShot(400,check)
raise SystemExit(app.exec())
