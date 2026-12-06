"""Capture native theme previews with synthetic telemetry only. Requires a desktop session.

Run python tools/capture_gallery.py THEME /tmp/theme-frames.
"""
import argparse,copy,math,sys
from pathlib import Path
from PySide6.QtCore import QTimer
from PySide6.QtGui import QGuiApplication
from PySide6.QtWidgets import QApplication
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('theme');parser.add_argument('out',type=Path)
parser.add_argument('--size',default='1200x1000')
parser.add_argument('--preset',choices=['dynamic','idle','busy','missing'],default='dynamic')
parser.add_argument('--frames',type=int,default=60)
parser.add_argument('--precision',action='store_true')
parser.add_argument('--population',type=int,choices=[8,32,48],default=8)
parser.add_argument('--view',choices=['processes','families','gpu'],default='families')
args=parser.parse_args();theme=args.theme;out=args.out;out.mkdir(parents=True,exist_ok=True)
class NoCollector:
    def __new__(cls): return None
main.Collector=NoCollector
main.socket.gethostname=lambda:'observatory-demo'
names=['render-worker','simulation','web-engine','code-editor','media-player','terminal','compositor','services']
names+=['service-'+str(i) for i in range(8,args.population)]
weights=[math.exp(-j*.16) for j in range(len(names))]
weights=[.8*v/sum(weights) for v in weights]

def dynamic_sample(i):
    t=i*.21
    cores=[round(max(0,min(100,36+26*math.sin(t+j*.37)+18*math.sin(t*1.8-j*.25))),1) for j in range(24)]
    cpu=round(sum(cores)/24,1)
    memory=round(44+8*math.sin(t*.3),1)
    gpu=dict(id='gpu:demo',index=0,name='Demo graphics device',available=True,reason='Synthetic gallery telemetry',
             util=round(56+26*math.sin(t*.85),1),used=round(7+2*math.sin(t*.3),1),total=16,
             temperature=round(57+9*math.sin(t*.4),1),power=round(150+40*math.sin(t*.6),1),
             powerLimit=300,fan=round(42+9*math.sin(t*.45),1),reportedProcessCount=4,processSource='Synthetic gallery telemetry')
    processes=[]
    families=[]
    for j,name in enumerate(names):
        row=dict(pid=1000+j,started=1700000000.+j,ppid=1,user='demo',name=name,
                 cpu=round(cpu*weights[j],1),cpuOneCore=round(cpu*weights[j]*24,1),
                 memory=round(80+1800*math.exp(-j*.10)+40*math.sin(t+j),1),gpuMemory=round(300+j*120,1))
        processes.append(row)
        families.append(dict(row,count=1,gpuKnown=1,members=[dict(row)],source='Synthetic gallery family'))
    return dict(time=f'12:{(i//60)%60:02d}:{i%60:02d}',monotonic=1000+i*1.5,
        cpu=cpu,cores=cores,cpuIds=list(range(24)),cpus=[dict(id='0',label='Demo CPU package',util=cpu,threads=24)],
        memory=memory,memoryUsed=32*memory/100,memoryAvailable=32*(1-memory/100),memoryTotal=32,
        gpu=gpu,gpus=[gpu],disk=48.,processCount=8,processes=processes,
        families=families,familyCount=len(families),gpuProcesses=processes[:4],
        temperatures=[dict(id='sensor:demo',label='Demo CPU package',temperature=48+8*math.sin(t*.3),high=85.,critical=100.)],
        rx=2+math.sin(t),tx=.5+.3*math.sin(t),error='',observer={},
        pressure=dict(cpu=8+7*math.sin(t*.63),memory=1+.8*math.sin(t*.35),io=3+2.5*math.sin(t*.56)),
        disks=[dict(id='disk:demo',label='Demo disk',readRate=(20+10*math.sin(t))*2**20,writeRate=8*2**20,busy=35)],
        interfaces=[dict(id='net:demo',label='Demo network',rxRate=(2+math.sin(t))*2**20,txRate=.5*2**20,isUp=True,speed=1000,mtu=1500)],
        volumes=[dict(id='volume:demo',device='/dev/demo',mount='/',label='Demo filesystem',total=2**40,used=.48*2**40,free=.52*2**40,freePercent=52)])

def sample(i):
    s=dynamic_sample(i)
    if args.preset!='dynamic':
        busy=args.preset=='busy'
        s['cpu']=86+3*math.sin(i*.12) if busy else 4+math.sin(i*.09)
        s['cores']=[s['cpu']]*24
        s['memory']=78. if busy else 29.
        s['memoryUsed']=32*s['memory']/100;s['memoryAvailable']=32-s['memoryUsed']
        s['pressure']=dict(cpu=14. if busy else .3,memory=2. if busy else 0.,io=4. if busy else 0.)
        s['gpu']['util']=91. if busy else 3.
        s['gpu']['used']=12. if busy else 2.
        s['disks'][0].update(readRate=(120 if busy else 0)*2**20,writeRate=(40 if busy else 0)*2**20)
        if args.preset=='missing':
            s['gpu']=dict(id='gpu:demo',name='Unavailable graphics',available=False,reason='Synthetic missing GPU',util=None,used=None,total=None)
            s['gpus']=[s['gpu']];s['pressure']={}
        # Retained families account for 80% of machine CPU, without overstating it.
        for j,(process,family) in enumerate(zip(s['processes'],s['families'])):
            weight=weights[j]
            value=round(s['cpu']*weight,2)
            process.update(cpu=value,cpuOneCore=value*24)
            family.update(cpu=value,cpuOneCore=value*24,members=[dict(process)])
    return s

original=main.QQmlApplicationEngine.load
def load(engine,url):
    original(engine,url)
    window=engine.rootObjects()[0]
    monitor=engine.rootContext().contextProperty('monitor')
    for i in range(120): monitor.accept(sample(i))
    def configure():
        window.setProperty('atlasQuality',2)
        if args.precision:
            from PySide6.QtQuick import QQuickItem
            view=window.findChild(QQuickItem,'attractorRoot')
            if view:view.setProperty('precisionMode',True)
    QTimer.singleShot(200,configure)
    index=120
    def update():
        nonlocal index
        monitor.accept(sample(index));index+=1
    sampler=QTimer(window);sampler.timeout.connect(update);sampler.start(1500)
    frame=0
    def capture():
        nonlocal frame
        if not window.grabWindow().save(str(out/f'{frame:03d}.png')):
            raise RuntimeError('Window capture failed')
        frame+=1
        if frame==args.frames:
            recorder.stop();sampler.stop()
            print(theme,'captured',args.frames,'frames',args.preset,flush=True)
            QGuiApplication.quit()
    recorder=QTimer(window);recorder.setInterval(83);recorder.timeout.connect(capture)
    QTimer.singleShot(500,recorder.start)
main.QQmlApplicationEngine.load=load
sys.argv=[main.__file__,'--theme',theme,'--view',args.view,'--no-preferences','--window-size',args.size]
raise SystemExit(main.main())
