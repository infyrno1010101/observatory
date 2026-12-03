"""Explicit, managed XDG autostart entries."""
import os
import tempfile
from pathlib import Path

MARKER='X-Observatory-Managed=true'


def desktop_arg(value):
    value=str(value).replace('%','%%')
    return '"'+''.join('\\'+c if c in ('\\','"','`','$') else c for c in value)+'"'


def atomic_text(path,text,mode=0o644):
    path=Path(path);path.parent.mkdir(parents=True,exist_ok=True);name=None
    try:
        with tempfile.NamedTemporaryFile(mode='w',dir=path.parent,prefix='.observatory-',delete=False) as stream:name=stream.name;stream.write(text)
        os.chmod(name,mode);os.replace(name,path)
    finally:
        if name and os.path.exists(name):os.unlink(name)


def desktop_entry(paths,autostart=False):
    command=desktop_arg(paths.launcher)+(' --autostart' if autostart else '')
    return '[Desktop Entry]\nType=Application\nVersion=1.0\nName=Observatory\nComment=System and workload monitoring\nExec='+command+'\nIcon='+str(paths.icon)+'\nTerminal=false\nCategories=System;Monitor;\nStartupNotify=true\n'+MARKER+'\nHidden=false\n'


class StartupManager:
    def __init__(self,paths):self.paths=paths;self.error=''
    def available(self):return self.paths.installation.is_file() and self.paths.launcher.is_file()
    def enabled(self):
        try:
            text=self.paths.autostart.read_text()
            return MARKER in text and 'Hidden=true' not in text
        except OSError:return False
    def set_enabled(self,enabled):
        try:
            if self.paths.autostart.exists() and MARKER not in self.paths.autostart.read_text():raise ValueError('An unmanaged autostart entry already exists; it was left unchanged.')
            if enabled:
                if not self.available():raise ValueError('Install the desktop launcher before enabling start at login.')
                atomic_text(self.paths.autostart,desktop_entry(self.paths,True))
            elif self.paths.autostart.exists():self.paths.autostart.unlink()
            self.error=''
        except (OSError,ValueError) as error:self.error=str(error)
