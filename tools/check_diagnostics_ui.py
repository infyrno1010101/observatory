"""Synthetic cross-theme interaction check; no collector or user preferences."""
import copy,json,sys,tempfile,time
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtWidgets import QApplication
from PySide6.QtCore import QUrl,QTimer,QMetaObject,Qt,QPointF,QObject
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
from PySide6.QtQuick import QQuickItem
from main import Monitor,ROOT
from terrain_renderer import TerrainProvider
from phase_portrait import PortraitProvider
from workload_flow import WorkloadFlowProvider
from process_stars import ProcessStarsProvider
from evidence import EvidenceStore

app=QApplication([]);m=Monitor();e=QQmlApplicationEngine();e.addImageProvider('terrain',TerrainProvider(m));e.addImageProvider('portrait',PortraitProvider(m.portrait));e.addImageProvider('workloadflow',WorkloadFlowProvider(m.flow));e.rootContext().setContextProperty('workloadFlow',m.flow);e.addImageProvider('processstars',ProcessStarsProvider(m.stars));e.rootContext().setContextProperty('processStars',m.stars);e.rootContext().setContextProperty('portrait',m.portrait);e.rootContext().setContextProperty('monitor',m)
errors=[];e.warnings.connect(lambda warnings:errors.extend(str(w) for w in warnings));e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0];w.resize(760,600);w.setProperty('atlasQuality',2)
folder=tempfile.TemporaryDirectory(prefix='observatory-ui-');m.evidence=EvidenceStore(folder.name)
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def sample(i):
 r=dict(pid=4242,started=100.,name='demo-worker',user='demo',ppid=1,cpu=12.,cpuOneCore=48.,memory=50.,gpuMemory=None)
 return dict(time='12:00:%02d'%(i%60),monotonic=float(i),sampleInterval=1.5,cpu=25.,cores=[10.,20.,30.,40.],cpuIds=[0,1,2,3],memory=30.,memoryUsed=3.,memoryTotal=10.,disk=None,rx=None,tx=None,processCount=1,familyCount=1,processes=[r],families=[dict(r,count=1,gpuKnown=0,members=[r],source='Synthetic ancestry')],gpuProcesses=[],gpu=dict(available=False,name='Unsupported GPU',reason='Synthetic missing NVML',processSource='Unavailable',util=None,used=None,total=None,temperature=None,power=None,powerLimit=None,fan=None),pressure=dict(cpu=2.5,memory=None,io=0.,running=3,blocked=0,swapIn=None,swapOut=None,iowait=0.,steal=0.))
for i in range(120):m.accept(sample(i))
def visual(name):
 return w.findChild(QQuickItem,name)
def click(name):
 item=visual(name);assert item is not None,name
 point=item.mapToScene(QPointF(item.width()/2,item.height()/2));assert 0<=point.x()<760 and 0<=point.y()<600,(name,point)
 QTest.mouseClick(w,Qt.LeftButton,pos=point.toPoint());QTest.qWait(100)
def check():
 try:
  for theme in ['modern','receiver','atlas','process-orbit','isobar','meridian','attractor','event-horizon']:
   print('Checking',theme,flush=True)
   m.setTheme(theme);m.last_received=time.monotonic();m.freshnessChanged.emit();QTest.qWait(180)
   assert w.property('activeLayout')==({'modern':'observatory-grid','receiver':'receiver-console','atlas':'signal-atlas'}.get(theme,theme)),w.property('activeLayout')
   print('Hold button',flush=True)
   click('globalHold');assert m.frozen is not None,theme
   click('globalHold');assert m.frozen is None,theme
   w.contentItem().forceActiveFocus();QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is not None,theme+' Space Hold'
   QTest.keyClick(w,Qt.Key_Space);QTest.qWait(40);assert m.frozen is None,theme+' Space Resume'
   print('Diagnostics',flush=True)
   click('globalDiagnostics');drawer=w.findChild(QObject,'diagnosticsPanel');assert drawer.property('visible'),theme
   QTest.qWait(100);w.grabWindow().save(str(out/(theme+'-diagnostics-760.png')))
   QMetaObject.invokeMethod(drawer,'close');QTest.qWait(100)
   print('Stale motion',flush=True)
   m.last_received=time.monotonic()-20;m.freshnessChanged.emit();QTest.qWait(100);assert 'STALE' in visual('freshnessLabel').property('text')
   for name in ('orbitMotionTimer','futureMotionTimer'):
    timer=w.findChild(QObject,name)
    if timer:assert not timer.property('running'),(theme,'stale motion')
   m.last_received=time.monotonic();m.freshnessChanged.emit();QTest.qWait(40)
   w.setProperty('atlasQuality',0);QTest.qWait(80)
   timers=[w.findChild(QObject,name) for name in ('orbitMotionTimer','futureMotionTimer')]
   for timer in timers:
    if timer:assert not timer.property('running'),'Off still running'
   w.setProperty('atlasQuality',2);w.hide();QTest.qWait(80)
   for timer in timers:
    if timer:assert not timer.property('running'),'hidden still running'
   w.show();QTest.qWait(60)
  m.alerts.configure({'dwell':0,'rules':{'cpu':{'enabled':True,'threshold':50}}})
  point=sample(120);point['cpu']=95.;m.accept(point)
  evidence=m.alerts.events[-1]['evidence']['id'];m.openAlertEvidence(evidence);assert m.replay and m.visibleSample()['cpu']==95.
  assert not errors,errors
  print(json.dumps({'themes':8,'size':[760,600],'hold_resume_buttons_and_space':True,'diagnostics':True,'stale':True,'alert_evidence':True,'errors':errors}),flush=True);app.exit(0)
 except Exception as error:
  print(json.dumps({'failed':str(error),'errors':errors}),flush=True);app.exit(1)
QTimer.singleShot(200,check);status=app.exec();folder.cleanup();raise SystemExit(status)
