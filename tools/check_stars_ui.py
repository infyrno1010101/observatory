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
errors=[];e.warnings.connect(lambda ws:errors.extend(str(w) for w in ws));e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0];w.resize(1200,1000);w.setProperty('atlasQuality',2);w.setProperty('viewMode',1)
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
def sample(i):
 import math
 rows=[dict(pid=8000+j,started=100.+j,name='star-worker-'+str(j),user='demo',cpu=40./(j+1),memory=80.+1800*math.exp(-j*.1),gpuMemory=None if j%3 else 100.+j,count=3 if j==0 else 1,gpuKnown=1 if j%3==0 else 0,members=[]) for j in range(64)]
 return dict(time=str(i),monotonic=1000.+i*1.5,cpu=35.,cores=[35.]*8,memory=40.,gpu=dict(available=False,name='Unavailable GPU',util=None),processes=rows,families=rows,gpuProcesses=rows)
for i in range(120):m.accept(sample(i))
def find(name,cls=QQuickItem):return w.findChild(cls,name)
def check():
 try:
  import math,json
  from PySide6.QtQml import QJSEngine
  w.requestActivate();QTest.qWait(100);root=find('event-horizonRoot');field=find('horizonField');layer=find('processStarsLayer');timer=find('futureMotionTimer',QObject)
  assert root.property('starsMode') and m.stars.state['visibleCount']==32
  gpu=bool(root.property('gpuField'));before=root.property('frameCount');QTest.qWait(120);assert (root.property('frameCount')>before)==gpu
  # Raw input bursts must not run the 64-point hit test for every event.
  samples=layer.property('hoverSamples');frames=root.property('frameCount')
  for i in range(300):
   p=field.mapToScene(QPointF(30+i%200,35+i%45));QTest.mouseMove(w,p.toPoint(),0)
  QTest.qWait(60)
  if gpu:assert layer.property('hoverSamples')-samples<=root.property('frameCount')-frames+2,'Hover picking exceeded scene frames'
  else:assert layer.property('hoverSamples')-samples<300,'Software hover processed every raw event'
  QTest.mouseMove(w,QtCorePoint(10,20),0);QTest.qWait(40)
  js=QJSEngine();js.evaluate((ROOT/'themes/event-horizon/StarGeometry.js').read_text().replace('.pragma library',''))
  def point(row):
   pin=layer.property('pinSpec');v=dict(x=pin.x(),y=pin.y(),z=pin.z(),w=pin.w())
   js.evaluate('var r='+json.dumps(row)+';var p='+json.dumps(v)+';')
   return js.evaluate('point(r,'+str(layer.property('starTime'))+',0,'+str(field.width())+','+str(field.height())+',p)').toVariant()
  target=None
  for row in m.stars.state['slots']:
   if not row['occupied']:continue
   p=point(row)
   if p['alpha']>.65 and math.hypot(p['x']-field.width()/2,p['y']-field.height()/2)>min(field.width(),field.height())*.24+row['radius']+12:
    target=row;break
  assert target
  p=point(target);where=field.mapToScene(QPointF(p['x'],p['y']));QTest.mouseMove(w,where.toPoint());QTest.qWait(50)
  assert layer.property('hoverPin')==target['slot'],(layer.property('hoverPin'),target['slot'])
  w.setProperty('atlasQuality',0);QTest.mouseMove(w,QtCorePoint(10,20),0);QTest.qWait(25)
  QTest.mouseMove(w,where.toPoint(),0);QTest.qWait(40);assert layer.property('hoverPin')==target['slot'],'Hover stopped when animation was Off'
  w.setProperty('atlasQuality',2)

  pinTime=layer.property('hoverTime');QTest.qWait(150);assert layer.property('hoverTime')==pinTime
  a=point(target);QTest.qWait(80);b=point(target);assert abs(a['x']-b['x'])<.01 and abs(a['y']-b['y'])<.01
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,where.toPoint());QTest.qWait(80)
  assert m.selection['pid']==target['pid'] and m.selection['started']==target['started'] and m.selection['kind']=='family'
  assert m.state['selectedRecord']['pid']==target['pid']
  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(70);QTest.mouseMove(w,QtCorePoint(10,20));QTest.qWait(40)
  current=next(r for r in m.stars.state['slots'] if r.get('key')==target['key']);a=point(current);m.clearSelection();QTest.qWait(40)
  current=next(r for r in m.stars.state['slots'] if r.get('key')==target['key']);b=point(current);assert math.hypot(a['x']-b['x'],a['y']-b['y'])<2,'release teleported star'
  keys=[r.get('key') for r in m.stars.state['slots']];clock=layer.property('starTime');m.toggleHold();QTest.qWait(100)
  assert not timer.property('running') and not m.stars.state['canonical']
  assert abs(clock-layer.property('starTime'))<.05 and keys==[r.get('key') for r in m.stars.state['slots']]
  rev=m.stars.revision;m.accept(sample(120));QTest.qWait(60);assert m.stars.revision==rev and abs(clock-layer.property('starTime'))<.05
  m.inspect(10);QTest.qWait(60);t=layer.property('starTime');assert m.stars.state['canonical']
  m.inspect(20);QTest.qWait(50);assert layer.property('starTime')!=t
  m.inspect(10);QTest.qWait(50);assert layer.property('starTime')==t
  m.toggleHold();QTest.qWait(60)
  m.select(8000,100.,'family');QTest.qWait(40)
  replayRows=[sample(i) for i in range(3)];replayRows[1]['families'][-1]['cpu']=200.
  m.replay={'host':'demo','samples':replayRows};m.position=1;m.publish();QTest.qWait(60)
  assert m.stars.state['canonical'] and not timer.property('running');t=layer.property('starTime')
  assert layer.property('selectedPin')==m.stars.state['selectedSlot']
  m.inspect(2);QTest.qWait(40);assert layer.property('starTime')!=t
  m.inspect(1);QTest.qWait(40);assert layer.property('starTime')==t
  m.replay=None;m.publish();QTest.qWait(60)
  assert layer.property('selectedPin')==m.stars.state['selectedSlot']
  m.clearSelection();QTest.qWait(40)
  def toggle_stars():
   if w.isActive():QTest.keyClick(w,Qt.Key_S,Qt.AltModifier)
   else:
    expr=QQmlExpression(e.rootContext(),root,"(function walk(item){if(item.objectName==='starsToggle'){var p=item.mapToItem(null,item.width/2,item.height/2);return [p.x,p.y]}for(var i=0;i<item.children.length;i++){var result=walk(item.children[i]);if(result)return result}return null})(this)")
    value=expr.evaluate()[0];value=value.toVariant() if hasattr(value,'toVariant') else value;assert value,expr.error().toString();QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,QtCorePoint(round(value[0]),round(value[1])))
   QTest.qWait(90)
  toggle_stars();assert not root.property('starsMode') and not m.stars.enabled
  toggle_stars();layer=find('processStarsLayer');assert root.property('starsMode') and m.stars.enabled
  w.resize(760,600);QTest.qWait(60);scene=find('horizonScene');assert scene.property('pages')==6
  scene.setProperty('page',5);QTest.qWait(50);w.grabWindow().save(str(out/'stars-760-page6.png'))
  m.setFilter('star-worker-31');QTest.qWait(60);assert m.stars.state['visibleCount']==1
  m.setFilter('no-match');QTest.qWait(40);assert m.stars.state['visibleCount']==0
  m.setFilter('');m.setSort(2);QTest.qWait(60);assert m.stars.state['metric']==2 and any(r.get('partial') for r in m.stars.state['slots'])
  m.setSort(0);w.setProperty('atlasQuality',0);QTest.qWait(40);assert not timer.property('running')
  w.setProperty('atlasQuality',2);w.hide();QTest.qWait(40);assert not timer.property('running');w.show()
  assert not errors,errors
  print(json.dumps(dict(gpu=gpu,stars=32,identity_pick=True,hover_pin=True,release_continuous=True,hold_freezes_layout=True,replay_deterministic=True,tracks_preserved=True,paging_760=True,missing_and_partial=True,errors=errors)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();print(json.dumps(dict(errors=errors)),flush=True);app.exit(1)
from PySide6.QtCore import QPoint as QtCorePoint
QTimer.singleShot(200,check);raise SystemExit(app.exec())
