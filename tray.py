"""Optional native tray hosting. Unsupported desktops keep normal close behavior."""
from PySide6.QtCore import QObject,Signal,QTimer
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import QSystemTrayIcon,QMenu


class TrayController(QObject):
    availabilityChanged=Signal()
    def __init__(self,app,window,monitor,root,save_callback=None):
        super().__init__(monitor)
        self.app,self.window,self.monitor=app,window,monitor
        self.save_callback=save_callback
        self.quitting=False;self.available=False;self.last_status=None;self.hidden_state=None
        self.normal_icon=QIcon(str(root/'assets/observatory.svg'))
        self.alert_icon=QIcon(str(root/'assets/observatory-alert.svg'))
        self.icon=QSystemTrayIcon(self.normal_icon,self)
        self.menu=QMenu()
        self.status=self.menu.addAction('Observatory · monitoring');self.status.setEnabled(False)
        self.menu.addSeparator()
        self.menu.addAction('Open Observatory',self.show_window)
        self.menu.addAction('Alerts & events',self.show_alerts)
        self.menu.addSeparator()
        self.menu.addAction('Quit Observatory',self.quit)
        self.icon.setContextMenu(self.menu)
        self.icon.activated.connect(self.activated)
        self.monitor.alertsChanged.connect(self.update_status)
        self.monitor.deliveryChanged.connect(self.update_status)
        self.timer=QTimer(self);self.timer.setInterval(5000);self.timer.timeout.connect(self.refresh)
        self.refresh();self.timer.start()
        app.aboutToQuit.connect(self.stop)

    def refresh(self):
        available=QSystemTrayIcon.isSystemTrayAvailable()
        if available!=self.available:
            self.available=available
            if available:self.icon.show()
            else:
                self.icon.hide()
                if not self.window.isVisible() and not self.quitting:self.show_window()
            self.update_policy();self.availabilityChanged.emit()
        self.update_status()

    def update_policy(self):
        self.app.setQuitOnLastWindowClosed(not (self.available and self.window.property('closeToTray')))

    def update_status(self):
        active=len(self.monitor.alerts.active);unread=self.monitor.alerts.unread
        text='Observatory · '+str(active)+' active alerts · '+str(unread)+' new events'
        if self.monitor.notifier.errors:text+=' · notification delivery issue'
        if text==self.last_status:return
        self.last_status=text
        self.icon.setIcon(self.alert_icon if active else self.normal_icon)
        self.icon.setToolTip(text);self.status.setText(text)

    def hide_window(self):
        # Check the desktop again at close time, not just at startup.
        self.refresh()
        if not self.available or self.quitting:return False
        self.app.setQuitOnLastWindowClosed(False)
        if self.save_callback:self.save_callback()
        self.hidden_state=self.window.windowState()
        self.window.hide();return True

    def show_window(self):
        from PySide6.QtCore import Qt
        state=self.hidden_state if self.hidden_state is not None else self.window.windowState()
        self.hidden_state=None
        if state==Qt.WindowMaximized:self.window.showMaximized()
        elif state==Qt.WindowFullScreen:self.window.showFullScreen()
        else:self.window.showNormal()
        self.window.raise_();self.window.requestActivate();self.update_policy()

    def show_alerts(self):
        from PySide6.QtCore import QMetaObject
        self.show_window();QMetaObject.invokeMethod(self.window,'openAlerts')

    def activated(self,reason):
        if reason in (QSystemTrayIcon.Trigger,QSystemTrayIcon.DoubleClick):self.show_window()

    def quit(self):
        self.quitting=True;self.app.quit()

    def stop(self):
        self.quitting=True;self.timer.stop();self.icon.hide();self.menu.close()
