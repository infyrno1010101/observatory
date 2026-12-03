"""Non-blocking Linux desktop delivery; alert history stays the source of truth."""
import html
from pathlib import Path
import shutil
import time
from PySide6.QtCore import QObject,Signal,QTimer,QProcess

DEFAULT_DELIVERY={'desktop':True,'sound':False,'backgroundOnly':True,'recoveries':False,'volume':35,'cooldown':10}


def clean_delivery(value):
    result=dict(DEFAULT_DELIVERY)
    if not isinstance(value,dict):return result
    for key in ('desktop','sound','backgroundOnly','recoveries'):
        if type(value.get(key)) is bool:result[key]=value[key]
    for key,low,high in (('volume',0,100),('cooldown',0,300)):
        if type(value.get(key)) is int and low<=value[key]<=high:result[key]=value[key]
    return result


class NotificationManager(QObject):
    changed=Signal()
    def __init__(self,config=None,foreground=None,root=None,enabled=True,clock=time.monotonic,runner=None):
        super().__init__()
        self.config=clean_delivery(config);self.foreground=foreground or (lambda:False)
        self.root=Path(root or Path(__file__).resolve().parent)
        self.enabled=enabled;self.clock=clock;self.runner=runner
        self.pending=[];self.overflow=0;self.next_allowed=0;self.last_batch=None;self.running={};self.errors={}
        self.last_status='Ready. Desktop popups follow your desktop notification and Do Not Disturb settings.'
        self.timer=QTimer(self);self.timer.setSingleShot(True);self.timer.timeout.connect(self.flush)

    def state(self):
        return dict(self.config,status=self.last_status,error=' · '.join(self.errors.values()),
                    desktopAvailable=shutil.which('notify-send') is not None,soundAvailable=shutil.which('paplay') is not None,
                    pending=len(self.pending)+self.overflow,enabled=self.enabled)

    def configure(self,config):
        self.config=clean_delivery(config)
        if not self.config['desktop']:self.errors.pop('desktop',None)
        if not self.config['sound']:self.errors.pop('sound',None)
        if not (self.config['desktop'] or self.config['sound']):
            self.pending.clear();self.overflow=0;self.timer.stop()
        else:
            self.pending=[e for e in self.pending if e.get('kind') in ('triggered','unavailable') or (e.get('kind')=='recovered' and self.config['recoveries'])]
            self.next_allowed=self.last_batch+self.config['cooldown'] if self.last_batch is not None else 0
            if self.pending:self.timer.start(max(700,int((self.next_allowed-self.clock())*1000)))
            else:self.timer.stop();self.overflow=0
        self.changed.emit()

    def enqueue(self,event):
        if not self.enabled:return
        kind=event.get('kind')
        if kind not in ('triggered','unavailable') and not (kind=='recovered' and self.config['recoveries']):return
        if not (self.config['desktop'] or self.config['sound']):return
        if self.config['backgroundOnly'] and self.foreground():return
        if len(self.pending)<100:self.pending.append(dict(event))
        else:self.overflow+=1
        if not self.timer.isActive():self.timer.start(max(700,int((self.next_allowed-self.clock())*1000)))
        self.changed.emit()

    def flush(self):
        self.timer.stop()
        if not self.pending:return
        if self.running:
            self.timer.start(500);return
        events,self.pending=self.pending,[];overflow,self.overflow=self.overflow,0
        if self.config['backgroundOnly'] and self.foreground():self.changed.emit();return
        if not self.enabled:return
        count=len(events)+overflow
        title='Observatory: '+({'triggered':'resource alert','recovered':'resource recovered','unavailable':'reading unavailable'}.get(events[0].get('kind'),'alert event') if count==1 else str(count)+' alert events')
        body='\n'.join(event.get('message','')[:700] for event in events[:5])
        if count>5:body+='\n+'+str(count-5)+' more events. Open Alerts & events in Observatory.'
        self.last_batch=self.clock();self.next_allowed=self.last_batch+self.config['cooldown']
        if self.config['desktop']:self.send_desktop(title,body)
        if self.config['sound']:self.play_sound()
        self.changed.emit()

    def send_desktop(self,title,body):
        self.run_command('desktop','notify-send',['--app-name','Observatory','--icon','utilities-system-monitor',
            '--urgency','normal','--expire-time','10000','--hint','boolean:suppress-sound:true','--',title,html.escape(body,quote=False)])

    def play_sound(self):
        path=self.root/'assets/alert.wav'
        if not path.is_file():
            self.errors['sound']='Alert sound asset is missing.';self.changed.emit();return
        if self.config['volume']==0:
            self.last_status='Sound is muted (volume 0%).';self.changed.emit();return
        self.run_command('sound','paplay',['--volume='+str(round(65536*self.config['volume']/100)),str(path)])

    def run_command(self,kind,program,arguments):
        if not self.enabled:
            self.last_status='External delivery is disabled in this isolated session.';self.changed.emit();return
        if self.runner:
            self.runner(kind,program,arguments);return
        executable=shutil.which(program)
        if not executable:
            self.errors[kind]=program+' is not installed; '+kind+' delivery is unavailable.';self.changed.emit();return
        # Each channel has at most one helper process; bursts are summarized by the timer.
        if any(info['kind']==kind for info in self.running.values()):
            self.errors[kind]=kind.capitalize()+' delivery is still busy; see the event history for every alert.';self.changed.emit();return
        process=QProcess(self);timeout=QTimer(process);timeout.setSingleShot(True)
        info={'kind':kind,'timeout':timeout,'timedOut':False};self.running[process]=info
        def timed_out():
            info['timedOut']=True;process.kill()
        def finish(code=1,status=None):
            if process not in self.running:return
            timeout.stop();self.running.pop(process)
            if info['timedOut']:self.errors[kind]=kind.capitalize()+' helper timed out.'
            elif code!=0:
                detail=(bytes(process.readAllStandardError()).decode(errors='replace').strip() if process.isOpen() else process.errorString())[:400]
                self.errors[kind]=kind.capitalize()+' delivery failed'+(': '+detail if detail else '.')
            else:
                self.errors.pop(kind,None)
                self.last_status='Notification submitted to the desktop.' if kind=='desktop' else 'Alert sound submitted to the audio server.'
            self.changed.emit();process.deleteLater()
        process.finished.connect(finish)
        process.errorOccurred.connect(lambda error:finish() if error==QProcess.FailedToStart else None)
        timeout.timeout.connect(timed_out)
        process.start(executable,arguments);timeout.start(5000)

    def test_desktop(self):
        self.send_desktop('Observatory notification test','Background alert notifications are configured. Popup visibility follows your desktop settings.')

    def test_sound(self):self.play_sound()

    def stop(self):
        self.enabled=False
        self.timer.stop();self.pending.clear()
        for process in list(self.running):
            process.kill();process.waitForFinished(200)
