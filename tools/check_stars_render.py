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
engine.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));window=engine.rootObjects()[0];window.resize(1200,1000);window.setProperty('atlasQuality',0)
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def check():
 try:
  root=window.findChild(QQuickItem,'event-horizonRoot');field=window.findChild(QQuickItem,'horizonField');layer=window.findChild(QQuickItem,'processStarsLayer')
  assert root.property('gpuField'),'Requires native GPU'
  def reading(rows,t):
   monitor.accept(dict(time=str(t),monotonic=float(t),cpu=30.,cores=[30.]*8,memory=40.,gpu={},processes=rows,families=[],gpuProcesses=[]));QTest.qWait(90)
  def frame(phase,name):
   root.setProperty('phase',phase);QTest.qWait(80);p=field.mapToScene(QPointF(0,0));whole=window.grabWindow()
   result=whole.copy(round(p.x()),round(p.y()),round(field.width()),round(field.height()));assert not result.isNull();result.save(str(out/(name+'.png')));return bytes(result.constBits())
  def diff(a,b):return sum(x!=y for x,y in zip(a,b))
  rows=[dict(pid=42+i,started=1.+i,name='worker-'+str(i),user='demo',cpu=1.+i/10,memory=100.+i*50,gpuMemory=None) for i in range(32)]
  reading(rows,1000)
  a=frame(0.,'moving-a');b=frame(50/3,'moving-b');motion=diff(a,b);assert motion>5000,motion
  rows[0]['memory']*=4;reading(rows,1001);c=frame(50/3,'ram-updated');ramChange=diff(b,c);assert ramChange>1000,ramChange
  single=dict(pid=999,started=9.,name='single-star',user='demo',cpu=10.,memory=1000.,gpuMemory=None)
  reading([single],1002);row=next(r for r in monitor.stars.state['slots'] if r['occupied'])
  phase=(240*(.2-row['seed'])-layer.property('anchorTime'))%240
  frame(phase,'single-live');monitor.select(999,9.,'process');QTest.qWait(90)
  a=frame(phase,'pinned-a');b=frame(phase+50/3,'pinned-b');pinChange=diff(a,b);assert pinChange<200,pinChange
  monitor.clearSelection();QTest.qWait(100);a=frame(phase+50/3,'before-hold');monitor.toggleHold();QTest.qWait(90)
  b=frame(phase+50/3,'held');holdChange=diff(a,b);assert holdChange<200,holdChange
  assert not warnings,warnings
  print(json.dumps(dict(gpu=True,moving_changed_bytes=motion,ram_changed_bytes=ramChange,pinned_changed_bytes=pinChange,hold_changed_bytes=holdChange,warnings=warnings)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();app.exit(1)
QTimer.singleShot(200,check);raise SystemExit(app.exec())
