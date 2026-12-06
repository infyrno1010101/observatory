"""Event Horizon native/software interaction regression; synthetic workloads only."""
import json,sys,tempfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtWidgets import QApplication
from PySide6.QtCore import QUrl,QTimer,QObject,QMetaObject,Qt,QPointF
from PySide6.QtQuick import QQuickItem
from PySide6.QtQml import QQmlApplicationEngine,QQmlExpression
from PySide6.QtTest import QTest
import main,theme_packages
from main import Monitor,ROOT
from phase_portrait import PortraitProvider
from workload_flow import WorkloadFlowProvider
from process_stars import ProcessStarsProvider
from terrain_renderer import TerrainProvider
app=QApplication([]);m=Monitor('event-horizon');e=QQmlApplicationEngine()
for name,provider in [('portrait',PortraitProvider(m.portrait)),('terrain',TerrainProvider(m)),('workloadflow',WorkloadFlowProvider(m.flow)),('processstars',ProcessStarsProvider(m.stars))]:e.addImageProvider(name,provider)
for name,obj in [('monitor',m),('portrait',m.portrait),('workloadFlow',m.flow),('processStars',m.stars)]:e.rootContext().setContextProperty(name,obj)
errors=[];e.warnings.connect(lambda ws:errors.extend(str(w) for w in ws));e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0];w.resize(1440,1040);w.setProperty('atlasQuality',2);w.setProperty('viewMode',0)
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
def sample(i):
 import math
 rows=[dict(pid=8000+j,started=100.+j,name='star-worker-'+str(j),user='demo',cpu=40./(j+1),memory=80.+1800*math.exp(-j*.1),gpuMemory=None if j%3 else 100.+j,count=3 if j==0 else 1,gpuKnown=1 if j%3==0 else 0,members=[]) for j in range(64)]
 return dict(time=str(i),monotonic=1000.+i*1.5,cpu=35.,cores=[35.]*20,memory=40.,gpu=dict(available=False,name='Unavailable GPU',util=None),processes=rows,families=rows,gpuProcesses=rows)
for i in range(120):m.accept(sample(i))
def find(name,cls=QQuickItem):return w.findChild(cls,name)


import time,faulthandler
from PySide6.QtCore import QPoint
trace=(out/'scroll-stack.log').open('w');faulthandler.enable(file=trace)
log=(out/'scroll-steps.jsonl').open('w',buffering=1)
checks=[]
def check():
 try:
  page=find('attractorPage');core=find('corePanel');grid=find('coreGrid');root=find('event-horizonRoot')
  for width,height in [(1440,1040),(760,600)]:
   w.resize(width,height);QTest.qWait(80)
   m.select(8000,100.,'process');QMetaObject.invokeMethod(w,'scrollToInspector');QTest.qWait(100)
   assert m.selection['pid']==8000
   # Wheel back from the selected workload across each lower panel boundary.
   for step in range(65):
    log.write(json.dumps(dict(size=[width,height],stage='wheel',step=step,y=page.property('contentY')))+'\n')
    QTest.wheelEvent(w,QPointF(width/2,height/2),QPoint(0,120));QTest.qWait(12)
   assert page.property('contentY')<2,'Scroll did not return to scene'
   # Dense fractional positions around both the panel and former child gates.
   # Previous code entered an endless polish loop at a ~1 px boundary.
   for offset in [x*.25 for x in range(-12,253)]:
    y=max(0,core.y()-page.height()+offset)
    log.write(json.dumps(dict(size=[width,height],stage='boundary',offset=offset,y=y))+'\n')
    page.setProperty('contentY',y);QTest.qWait(3)
    if int(offset*4)%40==0:m.accept(sample(200+offset))
   QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(80)
   assert page.property('contentY')==0
   before=root.property('frameCount');QTest.qWait(100)
   if root.property('gpuField'):assert root.property('frameCount')>before,'Motion did not resume after scrolling'
   checks.append(dict(size=[width,height],wheel_events=65,fractional_boundaries=265,selection_preserved=m.selection['pid']==8000))
  assert not errors,errors
  result=dict(checks=checks,errors=errors);(out/'result.json').write_text(json.dumps(result,indent=2));print(json.dumps(result),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();app.exit(1)
QTimer.singleShot(300,check)
raise SystemExit(app.exec())
