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
errors=[];e.warnings.connect(lambda ws:errors.extend(str(w) for w in ws));e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0];w.findChild(QQuickItem,'event-horizonRoot').setProperty('starsMode',False);w.resize(760,600);w.setProperty('atlasQuality',2);w.setProperty('viewMode',1)
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
def sample(i,missing=False):
 rows=[dict(pid=4200+j,started=100.+j,name='worker-'+str(j),user='demo',cpu=None if missing else 12.-j,memory=100.+j,gpuMemory=None,count=1,gpuKnown=0,members=[]) for j in range(12)]
 return dict(time=str(i),monotonic=float(i),cpu=None if missing else 30.,cores=[30.]*8,memory=40.,gpu=dict(available=False,name='Unavailable GPU',util=None),processes=rows,families=rows,gpuProcesses=[])
for i in range(120):m.accept(sample(i))
def find(name,cls=QQuickItem):return w.findChild(cls,name)
def check():
 try:
  w.requestActivate();QTest.qWait(60);root=find('event-horizonRoot');scene=find('horizonScene');field=find('horizonField');timer=find('futureMotionTimer',QObject)
  assert root and w.property('activeLayout')=='event-horizon'
  gpu=bool(root.property('gpuField'));assert scene.property('count')==6 and scene.property('pages')==2
  before=root.property('frameCount');QTest.qWait(120);assert (root.property('frameCount')>before)==gpu
  # First arc center at -60deg, radius1.30*24% of the smaller field dimension.
  import math
  r=min(field.width(),field.height())*.24*1.30;a=-math.pi/3
  point=field.mapToScene(QPointF(field.width()/2+math.cos(a)*r,field.height()/2+math.sin(a)*r))
  QTest.mouseMove(w,point.toPoint());QTest.qWait(30);assert scene.property('hovered')==0
  m.accept(sample(120));QTest.qWait(30);assert scene.property('hovered')==0
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,point.toPoint());QTest.qWait(70)
  assert m.selection['pid']==4200 and m.selection['started']==100. and m.selection['kind']=='family'
  assert m.state['selectedRecord']['pid']==4200
  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(40)
  scene.setProperty('page',1);QTest.qWait(40);assert scene.property('start')==6
  w.grabWindow().save(str(out/'compact-page2.png'));scene.setProperty('page',0)
  m.setSort(1);QTest.qWait(30);assert m.flow.state['field']=='memory'
  m.setSort(2);QTest.qWait(30);assert m.flow.state['knownCount']==0
  m.setFilter('no-match');QTest.qWait(30);assert m.flow.state['visibleCount']==0
  m.setFilter('');m.setSort(0)
  # Space remains Hold even when a real workload button owns keyboard focus.
  # Resolve the named visual delegate in QML; avoid wrapping dynamic Qt delegates in Python.
  expr=QQmlExpression(e.rootContext(),scene,"(function walk(item){if(item.objectName==='horizonWorkload0'){item.forceActiveFocus();return true}for(var i=0;i<item.children.length;i++){if(walk(item.children[i]))return true}return false})(this)")
  assert expr.evaluate()[0],expr.error().toString()
  QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is not None
  QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is None
  scene.setProperty('focusedLane',2);scene.setProperty('page',1);QTest.qWait(30);assert scene.property('focusedSlot')==8
  scene.setProperty('page',0);scene.setProperty('focusedLane',-1)
  # Hold / replay / Off stop a genuinely running scene, and keep exact samples.
  w.contentItem().forceActiveFocus();QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is not None and not timer.property('running')
  QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is None
  m.replay={'host':'demo','samples':[sample(1),sample(2)]};m.position=0;m.publish();QTest.qWait(40);assert not timer.property('running')
  m.inspect(1);assert any(r.get('pid')==4200 for r in m.flow.state['slots'] if r['occupied'])
  m.replay=None;m.publish();m.accept(sample(121,True));QTest.qWait(40);assert not timer.property('running') and m.flow.state['knownCount']==0
  m.accept(sample(122));w.setProperty('atlasQuality',0);QTest.qWait(40);assert not timer.property('running')
  w.setProperty('atlasQuality',2);w.hide();QTest.qWait(30);assert not timer.property('running');w.show()
  w.resize(1200,1000);QTest.qWait(60);assert scene.property('count')==12
  toggle=find('precisionToggle');point=toggle.mapToScene(QPointF(toggle.width()/2,toggle.height()/2))
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,point.toPoint());QTest.qWait(40);assert root.property('precisionMode')
  point=toggle.mapToScene(QPointF(toggle.width()/2,toggle.height()/2))
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,point.toPoint());QTest.qWait(40);assert not root.property('precisionMode')
  # Off-screen instruments wake with the selected live readings, without changing layout.
  def reveal_cores():
   expr=QQmlExpression(e.rootContext(),root,"(function walk(item){if(item.objectName==='corePanel'){reveal(item);return true}for(var i=0;i<item.children.length;i++){if(walk(item.children[i]))return true}return false})(this)")
   assert expr.evaluate()[0],expr.error().toString();QTest.qWait(80)
  def core_reading(value):
   expr=QQmlExpression(e.rootContext(),root,"(function walk(item){if(item.objectName==='coreGrid'){for(var n=0;n<item.children.length;n++){if(item.children[n].reading==="+str(value)+")return true}}for(var i=0;i<item.children.length;i++){if(walk(item.children[i]))return true}return false})(this)")
   assert expr.evaluate()[0],expr.error().toString()
  reveal_cores()
  newer=sample(123);newer['cores']=[77.]*8;m.accept(newer);QTest.qWait(70);core_reading(77)
  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(50)
  newer=sample(124);newer['cores']=[88.]*8;m.accept(newer);QTest.qWait(50)
  reveal_cores();core_reading(88)
  QMetaObject.invokeMethod(w,'scrollToWorkloads');QTest.qWait(100);assert find('processList').property('count')>0
  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(50)
  for theme in ['attractor','process-orbit','event-horizon']:
   m.setTheme(theme);QTest.qWait(90)
  assert bool(find('event-horizonRoot').property('gpuField'))==gpu
  # An exported theme includes its local investigation components and renders.
  with tempfile.TemporaryDirectory() as temp:
   folder=Path(temp);archive=folder/'event-horizon.obs-theme'
   theme_packages.export(ROOT/'themes/event-horizon',archive,ROOT)
   theme_packages.install(ROOT,archive,folder/'themes');main.THEME_USER_ROOT=folder/'themes'
   m.setTheme('shared-event-horizon');QTest.qWait(120);assert w.property('activeLayout')=='event-horizon'
   assert find('horizonScene') and bool(find('event-horizonRoot').property('gpuField'))==gpu
   m.setTheme('event-horizon');QTest.qWait(60)
  assert not errors,errors
  print(json.dumps(dict(size=[760,600],gpu=gpu,identity_pick=True,pagination=True,hold_replay_off_missing=True,theme_switch=True,exported_theme=True,offscreen_readings_refresh=True,errors=errors)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();print(json.dumps(dict(errors=errors)),flush=True);app.exit(1)
QTimer.singleShot(200,check);raise SystemExit(app.exec())
