"""Pixel and compact-control checks for the static atmospheric background."""
import json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtCore import QTimer,QUrl,QPointF,Qt,QMetaObject,QObject
from PySide6.QtQml import QQmlApplicationEngine,QQmlExpression
from PySide6.QtQuick import QQuickItem
from PySide6.QtWidgets import QApplication
from PySide6.QtTest import QTest
from main import Monitor,ROOT
from phase_portrait import PortraitProvider
from terrain_renderer import TerrainProvider
from workload_flow import WorkloadFlowProvider
from process_stars import ProcessStarsProvider

app=QApplication([]);m=Monitor('event-horizon');e=QQmlApplicationEngine()
for name,provider in [('portrait',PortraitProvider(m.portrait)),('terrain',TerrainProvider(m)),('workloadflow',WorkloadFlowProvider(m.flow)),('processstars',ProcessStarsProvider(m.stars))]:e.addImageProvider(name,provider)
for name,obj in [('monitor',m),('portrait',m.portrait),('workloadFlow',m.flow),('processStars',m.stars)]:e.rootContext().setContextProperty(name,obj)
errors=[];e.warnings.connect(lambda rows:errors.extend(str(r) for r in rows))
e.load(QUrl.fromLocalFile(str(ROOT/'Shell.qml')));w=e.rootObjects()[0]
w.setProperty('viewMode',0);w.setProperty('atlasQuality',0)
rows=[dict(pid=9000+j,started=10.+j,name='process-'+str(j),user='demo',cpu=.1+j*.01,memory=100.+j*30,gpuMemory=None) for j in range(32)]
for i in range(120):m.accept(dict(time='12:00:00',monotonic=1000.+i*1.5,cpu=2.,cores=[2.]*8,memory=30.,gpu={},processes=rows,families=[],gpuProcesses=[]))
out=Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
def find(name):
 item=w.findChild(QQuickItem,name);assert item is not None,name;return item
def image():
 QTest.qWait(100);return w.grabWindow()
def crop(im,item,x,y,width,height):
 p=item.mapToScene(QPointF(x,y));dpr=im.devicePixelRatio();region=im.copy(round(p.x()*dpr),round(p.y()*dpr),round(width*dpr),round(height*dpr));return bytes(region.constBits())
def check():
 try:
  root=find('event-horizonRoot');scene=find('horizonScene');field=find('horizonField');dust=find('horizonDustTexture');atmosphere=find('horizonAtmosphere')
  status=lambda:QQmlExpression(e.rootContext(),dust,'Number(status)').evaluate()[0]
  for _ in range(30):
   if status()==1:break
   QTest.qWait(50)
  assert status()==1,'Texture failed to load'
  results=[]
  for width,height in [(1440,1040),(760,600)]:
   w.resize(width,height);QMetaObject.invokeMethod(w,'scrollToTop');QTest.qWait(180)
   root.setProperty('phase',0.);root.setProperty('atmosphereEnabled',True);on=image();on.save(str(out/f'{width}-on.png'))
   root.setProperty('atmosphereEnabled',False);off=image();off.save(str(out/f'{width}-off.png'))
   changed=sum(a!=b for a,b in zip(bytes(on.constBits()),bytes(off.constBits())));assert changed>5000,changed
   # The hole and entire name/value rail must remain visually unchanged.
   assert crop(on,field,field.width()/2-25,field.height()/2-25,50,50)==crop(off,field,field.width()/2-25,field.height()/2-25,50,50),'Dust entered the central shadow'
   rail=scene.width()-scene.property('ledgerWidth')
   assert crop(on,scene,rail,scene.property('plotTop'),scene.property('ledgerWidth'),scene.property('plotHeight'))==crop(off,scene,rail,scene.property('plotTop'),scene.property('ledgerWidth'),scene.property('plotHeight')),'Atmosphere changed the workload ledger'
   root.setProperty('atmosphereEnabled',True);a=image();root.setProperty('phase',17.);b=image()
   assert crop(a,scene,0,-45,scene.width()-scene.property('ledgerWidth')-12,40)==crop(b,scene,0,-45,scene.width()-scene.property('ledgerWidth')-12,40),'Atmosphere changed with the animation phase'
   p=field.mapToItem(root,QPointF(field.width()/2,field.height()/2))
   assert abs(atmosphere.property('centerX')-p.x())<1 and abs(atmosphere.property('centerY')-p.y())<1,'Atmosphere drifted from the hero'
   results.append(dict(size=[width,height],changed_bytes=changed,ledger_unchanged=True,shadow_unchanged=True,static=True,aligned=True))
  # A stationary pointer must follow changing ledger ranks without publishing
  # star offsets recursively while the flowData binding is being evaluated.
  first=m.stars.state['displaySlots'][0]
  expr=QQmlExpression(e.rootContext(),scene,"(function walk(item){if(item.objectName==='horizonWorkload"+str(first)+"'){var p=item.mapToItem(null,item.width/2,item.height/2);return [p.x,p.y]}for(var i=0;i<item.children.length;i++){var r=walk(item.children[i]);if(r)return r}return null})(this)")
  point=expr.evaluate()[0];point=point.toVariant() if hasattr(point,'toVariant') else point;assert point
  QTest.mouseMove(w,QPointF(point[0],point[1]).toPoint());QTest.qWait(80)
  if not root.property('gpuField'):scene.setProperty('focusedLane',0)  # Offscreen controls may suppress native hover.
  for index in range(20):
   root.setProperty('phase',18.+index*.1)
   ranked=[dict(row,cpu=.1) for row in rows];ranked[index]['cpu']=1.+index*.01
   m.accept(dict(time='12:01:00',monotonic=2000.+index*1.5,cpu=2.,cores=[2.]*8,memory=30.,gpu={},processes=ranked,families=[],gpuProcesses=[]));QTest.qWait(40)
   assert find('processStarsLayer').property('hoverPin')==m.stars.state['displaySlots'][0]
  QTest.mouseMove(w,QPointF(10,20).toPoint());QTest.qWait(60)
  scene.setProperty('focusedLane',-1)
  popup=w.findChild(QObject,'lightfoldMappingInfo');assert popup is not None
  QMetaObject.invokeMethod(popup,'open');QTest.qWait(100)
  flick=popup.property('contentItem');flick.setProperty('contentY',max(0,flick.property('contentHeight')-flick.height()));QTest.qWait(100)
  toggle=find('horizonAtmosphereToggle');p=toggle.mapToScene(QPointF(toggle.width()/2,toggle.height()/2))
  assert 0<p.x()<760 and 0<p.y()<600
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p.toPoint());QTest.qWait(100);assert not root.property('atmosphereEnabled'),'Compact toggle failed'
  QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,p.toPoint());QTest.qWait(60);assert root.property('atmosphereEnabled')
  QMetaObject.invokeMethod(popup,'close')
  assert not errors,errors
  print(json.dumps(dict(gpu=bool(root.property('gpuField')),checks=results,compact_toggle=True,ranked_hover_updates=20,errors=errors)),flush=True);app.exit(0)
 except Exception:
  import traceback;traceback.print_exc();print(json.dumps(errors),flush=True);app.exit(1)
QTimer.singleShot(300,check);raise SystemExit(app.exec())
