"""Exercise screenshot success, failure and timeout without blocking live frames."""
import json,sys,tempfile,time
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtCore import QObject,Signal,QTimer,QUrl
from PySide6.QtGui import QImage
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtWidgets import QApplication
from main import capture_window
app=QApplication([]);engine=QQmlApplicationEngine()
engine.loadData(b'''import QtQuick
import QtQuick.Window
Window { id:win;visible:true;width:320;height:240;color:"#102030"
 property int frames:0
 Timer { interval:17;repeat:true;running:true;onTriggered:win.frames++ }
 Rectangle { x:parent.frames%100;y:40;width:80;height:80;color:"cyan" }
}''',QUrl('capture-check.qml'))
w=engine.rootObjects()[0];temporary=tempfile.TemporaryDirectory();out=Path(temporary.name);count=0;failures=[];started=time.monotonic()
class NeverReady(QObject):
 ready=Signal()
 def saveToFile(self,path):raise AssertionError('Late result used after timeout')
class StalledWindow:
 def __init__(self):self.grab=NeverReady()
 def contentItem(self):return self
 def grabToImage(self):return self.grab
stalled=StalledWindow()
# Use a real QObject as timer parent, but a deliberately stalled item as content.
stalled.contentItem=lambda:stalled
original=w.contentItem

def finish(ok):
 global count
 if not ok:failures.append('Live image capture failed')
 image=QImage(str(out/'frame.png'))
 if image.size().width()!=320 or image.size().height()!=240:failures.append('Capture size changed')
 count+=1
 if count<20:QTimer.singleShot(20,request)
 else:capture_window(w,out/'missing'/'frame.png',bad)
def request():capture_window(w,out/'frame.png',finish)
def bad(ok):
 if ok:failures.append('Invalid output reported success')
 w.contentItem=lambda:stalled
 capture_window(w,out/'timeout.png',timedout,timeout_ms=100)
def timedout(ok):
 if ok:failures.append('Stalled capture reported success')
 w.contentItem=original
 stalled.grab.ready.emit()
 QTimer.singleShot(100,done)
def done():
 if w.property('frames')<20:failures.append('Animation stopped during captures')
 print(json.dumps(dict(captures=count,frames=w.property('frames'),elapsed=time.monotonic()-started,errors=failures)),flush=True)
 app.exit(bool(failures))
QTimer.singleShot(200,request)
QTimer.singleShot(10000,lambda:(print('capture test timed out',flush=True),app.exit(1)))
raise SystemExit(app.exec())
