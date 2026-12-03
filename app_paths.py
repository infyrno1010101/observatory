"""XDG user storage, isolated profiles and non-destructive legacy migration."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import tempfile
from preferences_io import atomic_json


class AppPaths:
    def __init__(self,profile=None,env=None,home=None):
        env=os.environ if env is None else env;home=Path.home() if home is None else Path(home)
        self.profile=Path(profile).expanduser().resolve() if profile else None
        def xdg(key,default):
            value=env.get(key,'');return Path(value) if value and Path(value).is_absolute() else default
        if self.profile:
            self.config=self.profile/'config';self.data=self.profile/'data';self.state=self.profile/'state';self.cache=self.profile/'cache'
            self.launcher=self.profile/'bin/observatory';self.desktop=self.profile/'applications/observatory.desktop';self.autostart=self.profile/'autostart/observatory.desktop';self.icon=self.profile/'icons/observatory.svg'
        else:
            config=xdg('XDG_CONFIG_HOME',home/'.config');data=xdg('XDG_DATA_HOME',home/'.local/share')
            self.config=config/'observatory';self.data=data/'observatory';self.state=xdg('XDG_STATE_HOME',home/'.local/state')/'observatory';self.cache=xdg('XDG_CACHE_HOME',home/'.cache')/'observatory'
            self.launcher=home/'.local/bin/observatory';self.desktop=data/'applications/observatory.desktop';self.autostart=config/'autostart/observatory.desktop';self.icon=data/'icons/hicolor/scalable/apps/observatory.svg'
        self.preferences=self.config/'preferences.json';self.events=self.state/'events.json';self.themes=self.data/'themes';self.recordings=self.data/'recordings';self.installation=self.data/'installation.json'
        runtime=xdg('XDG_RUNTIME_DIR',Path(tempfile.gettempdir()))
        self.runtime=self.profile/'run' if self.profile else runtime/('observatory-'+str(os.getuid()))
        if len(str(self.runtime).encode())>65:self.runtime=Path(tempfile.gettempdir())/('observatory-'+str(os.getuid()))

    def socket_path(self,preferences=None):
        identity=hashlib.sha256(str(Path(preferences or self.preferences).resolve()).encode()).hexdigest()[:16]
        return self.runtime/('session-'+identity)

    def ensure_runtime(self):
        self.runtime.mkdir(mode=0o700,parents=True,exist_ok=True)
        if self.runtime.is_symlink() or self.runtime.stat().st_uid!=os.getuid():raise OSError('Unsafe Observatory runtime directory')
        self.runtime.chmod(0o700)

    def migrate(self,source):
        """Copy missing files only. Never delete or replace source/user data."""
        source=Path(source);marker=self.config/'migration-v1.json'
        if marker.exists():return {'copied':[],'errors':[]}
        report={'copied':[],'errors':[]}
        def copy_file(src,dst):
            if src.is_file() and not src.is_symlink() and not dst.exists():
                try:dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dst);report['copied'].append(str(dst))
                except OSError as error:report['errors'].append(str(error))
        copy_file(source/'preferences.json',self.preferences)
        copy_file(source/'events.json',self.events)
        for src in (source/'recordings').glob('*.obs.json'):
            if src.name!='host-demo.obs.json':copy_file(src,self.recordings/src.name)
        from theme_packages import checked_files,manifest
        for src in (source/'user-themes').glob('*'):
            dst=self.themes/src.name
            if src.is_dir() and not src.is_symlink() and not dst.exists():
                try:
                    manifest(src,src.name);checked_files(src);dst.parent.mkdir(parents=True,exist_ok=True);shutil.copytree(src,dst);report['copied'].append(str(dst))
                except (OSError,ValueError) as error:report['errors'].append(str(error))
        if not report['errors']:atomic_json(marker,report)
        return report
