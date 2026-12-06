"""Native GPU pixel checks for workload highlights; synthetic telemetry only.

Run QT_QPA_PLATFORM=wayland python tools/check_workload_render.py /tmp/ribbon-check.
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

app=QApplication([]);monitor=Monitor('attractor');engine=QQmlApplicationEngine()
for name,provider in [('portrait',PortraitProvider(monitor.portrait)),('terrain',TerrainProvider(monitor)),('workloadflow',WorkloadFlowProvider(monitor.flow))]:engine.addImageProvider(name,provider)
for name,value in [('monitor',monitor),('portrait',monitor.portrait),('workloadFlow',monitor.flow)]:engine.rootContext().setContextProperty(name,value)
warnings=[];engine.warnings.connect(lambda rows:warnings.extend(str(row) for row in rows))
engine.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));window=engine.rootObjects()[0];window.resize(1200,1000);window.setProperty('atlasQuality',0)
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def check():
 try:
  root=window.findChild(QQuickItem,'attractorRoot');field=window.findChild(QQuickItem,'workloadField')
  assert root.property('gpuField'),'Requires the native GPU renderer'
  def reading(value,sequence):
   row=dict(pid=42,started=1.,ppid=1,name='readable-worker',user='demo',cpu=value,memory=500.,gpuMemory=None)
   monitor.accept(dict(time=str(sequence),monotonic=float(sequence),cpu=20.,cores=[20.]*8,memory=30.,gpu={},processes=[row],families=[],gpuProcesses=[]))
   QTest.qWait(60)
  labels={}
  def frame(phase,name):
   root.setProperty('phase',phase);QTest.qWait(60)
   p=field.mapToScene(QPointF(0,0));whole=window.grabWindow()
   image=whole.copy(round(p.x()),round(p.y()),round(field.width()),round(field.height()))
   names=whole.copy(32,round(p.y()),round(p.x())-32,round(field.height()))
   labels[name]=bytes(names.constBits())
   assert not image.isNull();image.save(str(out/(name+'.png')))
   return bytes(image.constBits())
  def changes(a,b):return sum(x!=y for x,y in zip(a,b))
  reading(0.,1);zero=changes(frame(0.,'zero-a'),frame(3.,'zero-b'));assert zero==0,zero
  reading(None,2);unknown=changes(frame(0.,'unknown-a'),frame(3.,'unknown-b'));assert unknown==0,unknown
  reading(20.,3);active=changes(frame(0.,'active-a'),frame(3.,'active-b'));assert active>1000,active
  assert labels['active-a']==labels['active-b'],'Highlight animation affected workload labels'
  window.setProperty('atlasQuality',2);before=root.property('phase');QTest.qWait(100);assert root.property('phase')>before
  monitor.toggleHold();QTest.qWait(60)
  fixed=root.property('phase');QTest.qWait(120);assert root.property('phase')==fixed
  assert not warnings,warnings
  print(json.dumps(dict(gpu=True,zero_changed_bytes=zero,unknown_changed_bytes=unknown,active_changed_bytes=active,hold_stopped=True,labels_unchanged=True,warnings=warnings)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();app.exit(1)
QTimer.singleShot(150,check)
raise SystemExit(app.exec())
