"""Native/offscreen regression checks for Attractor, without user data or a collector."""
import json,sys,time,tempfile,copy
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtWidgets import QApplication
from PySide6.QtCore import QUrl,QTimer,QObject,QMetaObject,Qt,QPointF,Q_ARG
from PySide6.QtQuick import QQuickItem
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from main import Monitor,ROOT
from phase_portrait import PortraitProvider
from workload_flow import WorkloadFlowProvider
from terrain_renderer import TerrainProvider
app=QApplication([]);m=Monitor('attractor');e=QQmlApplicationEngine()
e.addImageProvider('portrait',PortraitProvider(m.portrait));e.addImageProvider('terrain',TerrainProvider(m))
e.addImageProvider('workloadflow',WorkloadFlowProvider(m.flow));e.rootContext().setContextProperty('workloadFlow',m.flow);e.rootContext().setContextProperty('portrait',m.portrait);e.rootContext().setContextProperty('monitor',m)
errors=[];e.warnings.connect(lambda ws:errors.extend(str(w) for w in ws))
e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0];w.resize(760,600);w.setProperty('atlasQuality',2)
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def sample(i):
 row=dict(pid=4242,started=100.,name='worker',user='demo',ppid=1,cpu=5.,cpuOneCore=20.,memory=50.,gpuMemory=None)
 return dict(time='12:00:%02d'%(i%60),monotonic=i*1.5,sampleInterval=1.5,cpu=10+i%20,cores=[10.,None,30.,40.],cpuIds=[0,2,4,6],memory=30.,memoryUsed=3.,memoryTotal=10.,disk=None,rx=None,tx=None,processCount=1,processes=[row],families=[dict(row,count=1,gpuKnown=0,members=[row])],gpuProcesses=[],gpu=dict(available=False,id='index:0',name='Missing GPU'),pressure=dict(cpu=2.,memory=0.,io=1.),disks=[dict(id='a',label='Disk A',readRate=2**20,writeRate=2**20),dict(id='b',label='Disk B',readRate=8*2**20,writeRate=2**20)])
m.setView(1)
for i in range(120):m.accept(sample(i))
def find(name,cls=QQuickItem):return w.findChild(cls,name)
def check():
 try:
  w.requestActivate();QTest.qWait(100);root=find('attractorRoot');timer=find('futureMotionTimer',QObject)
  assert root and w.property('activeLayout')=='attractor'
  gpu=bool(root.property('gpuField'));initial=root.property('frameCount');QTest.qWait(160)
  assert (root.property('frameCount')>initial)==gpu
  w.grabWindow().save(str(out/'attractor-760.png'))
  for name in ('precisionToggle','mappingDisclosure'):
   item=find(name);assert item.height()>=32,(name,item.height())
  # A rejected Members choice retains the binding to the shared grouping.
  picker=find('currentViewPicker');m.clearSelection()
  QMetaObject.invokeMethod(picker,'activated',Q_ARG(int,3));QTest.qWait(30)
  w.setProperty('viewMode',0);QTest.qWait(30);assert picker.property('currentIndex')==0
  w.setProperty('viewMode',1);QTest.qWait(30);assert picker.property('currentIndex')==1
  # The actual curved ribbon selects the exact process-family identity.
  field=find('workloadField');p=field.mapToScene(QPointF(field.width()*.015,field.height()*.50))
  QTest.mouseMove(w,p.toPoint());QTest.qWait(30)
  scene=find('workloadScene');assert scene.property('hovered')==0
  m.accept(sample(120));QTest.qWait(30);assert scene.property('hovered')==0
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p.toPoint());QTest.qWait(80)
  assert all(m.selection[k]==v for k,v in dict(pid=4242,started=100.,kind='family').items()),m.selection
  assert m.state['selectedRecord']['pid']==4242 and len(m.state['selectedHistory']['cpu'])==120
  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(60)
  m.setSort(1);QTest.qWait(50);assert m.flow.state['field']=='memory' and m.flow.state['slots'][0]['value']==50
  m.setSort(2);QTest.qWait(50);assert not m.flow.state['slots'][0]['known']
  m.setFilter('no-match-xyz');QTest.qWait(50);assert m.flow.state['visibleCount']==0 and not timer.property('running')
  m.setFilter('');m.setSort(0);QTest.qWait(50)
  # Pagination at the minimum size reserves room beneath the last ribbon.
  expanded=sample(120)
  expanded['families']=[dict(expanded['families'][0],pid=4242+j,started=100.+j,name='worker-'+str(j)) for j in range(12)]
  m.accept(expanded);QTest.qWait(60);scene=find('workloadScene');assert scene.property('pages')==2
  scene.setProperty('page',1);QTest.qWait(50);assert scene.property('start')==6
  assert field.height()<=scene.height()-32
  scene.setProperty('page',0);m.accept(sample(121));QTest.qWait(50)
  # Precision is optional, preserves selection and has a keyboard toggle.
  position=m.position;QTest.keyClick(w,Qt.Key_P,Qt.AltModifier);QTest.qWait(80)
  assert root.property('precisionMode') and m.position==position
  w.grabWindow().save(str(out/'attractor-precision-760.png'))
  QTest.keyClick(w,Qt.Key_P,Qt.AltModifier);QTest.qWait(60);assert not root.property('precisionMode')
  disclosure=find('mappingDisclosure');disclosure.forceActiveFocus();QTest.keyClick(w,Qt.Key_Return);QTest.qWait(80)
  popup=find('lightfoldMappingInfo',QObject);assert popup.property('visible') and not timer.property('running')
  QMetaObject.invokeMethod(popup,'close');QTest.qWait(60);w.contentItem().forceActiveFocus()
  # Scope keyboard activation must not be intercepted by global Space Hold.
  QTest.keyClick(w,Qt.Key_P,Qt.AltModifier);QTest.qWait(50);QTest.keyClick(w,Qt.Key_3,Qt.AltModifier);QTest.qWait(40);QTest.keyClick(w,Qt.Key_Space);QTest.qWait(60)
  assert root.property('channel')==2 and m.frozen is None
  root.setProperty('flat',True);w.setProperty('atlasQuality',0);w.setProperty('atlasQuality',2);QTest.qWait(50)
  assert root.property('flat') is True
  root.setProperty('channel',0);w.contentItem().forceActiveFocus()

  # All precise controls remain reachable by scrolling/navigation.
  QMetaObject.invokeMethod(w,'scrollToChart');QTest.qWait(100);slider=find('timelineScrub');p=slider.mapToScene(QPointF(slider.width()/2,slider.height()/2));assert 0<=p.y()<600
  slider.forceActiveFocus();QTest.keyClick(w,Qt.Key_Left);QTest.qWait(60);assert m.frozen is not None
  revision=m.portrait.revision;io_range=m.portrait.state['planes'][2]['xMax']
  m.inspect(20);QTest.qWait(50);assert m.portrait.revision==revision and m.portrait.state['planes'][2]['xMax']==io_range
  assert not timer.property('running');m.toggleHold();QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(80)
  m.portrait.selectDisk('b');assert m.portrait.state['diskId']=='b' and m.portrait.state['planes'][2]['xMax']==10
  # Outage: no substitution; the selected disk is not silently replaced.
  s=sample(120);s['pressure']={};s['disks']=[s['disks'][0]];m.accept(s);QTest.qWait(80)
  assert not m.portrait.state['planes'][0]['points'][-1]['valid']
  assert not m.portrait.state['planes'][2]['points'][-1]['valid'] and m.portrait.disk_id=='b'
  # Hold and replay never repaint decoration; replay stepping reuses texture.
  rows=[sample(i) for i in range(120)];m.replay={'host':'demo','samples':rows};m.position=30;m.playing=False;m.publish();QTest.qWait(80)
  assert not timer.property('running');revision=m.portrait.revision;m.inspect(60);assert m.portrait.revision==revision
  m.replay=None;m.frozen=None;m.frozen_samples=None;m.publish();QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(100)
  QMetaObject.invokeMethod(w,'scrollToWorkloads');QTest.qWait(100);assert not timer.property('running'),'off viewport timer'
  # Model refresh can transfer ListView focus into its button delegate on Qt 6.12.0.
  # Space remains global here; Enter continues to activate the focused row.
  find('processList').forceActiveFocus();QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is not None
  m.inspect(0);QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is None

  QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(60)
  for theme in ['meridian','attractor','process-orbit','attractor']:
   m.setTheme(theme);QTest.qWait(100)
   if theme=='attractor':assert bool(find('attractorRoot').property('gpuField'))==gpu
  root=find('attractorRoot');timer=find('futureMotionTimer',QObject)
  w.setProperty('atlasQuality',0);QTest.qWait(40);assert not timer.property('running')
  w.setProperty('atlasQuality',2);w.hide();QTest.qWait(40);assert not timer.property('running')
  w.show();QTest.qWait(50)
  assert not errors,errors
  print(json.dumps(dict(size=[760,600],gpu=gpu,precise_keyboard_timeline=True,hold_replay_texture_reuse=True,missing_psi_and_disk=True,off_viewport_stopped=True,theme_switch_gpu=True,errors=errors)),flush=True);app.exit(0)
 except Exception as error:
  import traceback;traceback.print_exc()
  print(json.dumps(dict(failed=str(error),errors=errors)),flush=True);app.exit(1)
QTimer.singleShot(200,check);raise SystemExit(app.exec())
