#!/usr/bin/env python3
"""User-local installer/uninstaller; no sudo and no automatic login startup."""
import argparse
import json
import os
from pathlib import Path
import shlex
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from app_paths import AppPaths
from preferences_io import atomic_json
from startup import atomic_text,desktop_entry,MARKER
from release_package import release_files,version,build

ROOT=Path(__file__).resolve().parent
LAUNCHER_MARKER='# Observatory managed launcher'


def dependency_check(python):
    code='import sys; assert sys.version_info >= (3,11); import PySide6,psutil; from PySide6 import QtWidgets,QtQuick,QtQuickControls2,QtNetwork; print(PySide6.__version__,psutil.__version__)'
    result=subprocess.run([python,'-c',code],capture_output=True,text=True,timeout=30)
    if result.returncode:raise ValueError('Python needs PySide6 and psutil. Install requirements.txt into your chosen Python environment first.\n'+result.stderr[-1200:])
    return result.stdout.strip()


def install(paths,python,source=ROOT):
    source=Path(source);v=version(source);runtime=paths.data/'releases'/v
    dependencies=dependency_check(python)
    if runtime.exists():raise ValueError('Version '+v+' is already installed. Uninstall it (user data is retained) or install a newer version.')
    if paths.launcher.exists() and LAUNCHER_MARKER not in paths.launcher.read_text():raise ValueError('An unrelated launcher already exists; refusing to replace it.')
    for file in (paths.desktop,paths.icon):
        if file.exists() and not paths.installation.exists():raise ValueError('An existing desktop file or icon is not managed by this installation.')
    paths.data.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=paths.data,prefix='.install-') as temp:
        stage=Path(temp)/v;stage.mkdir()
        for file in release_files(source):
            relative=file.relative_to(source);destination=stage/relative;destination.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(file,destination)
        atomic_json(stage/'.observatory-release.json',{'application':'Observatory','version':v})
        runtime.parent.mkdir(parents=True,exist_ok=True);stage.rename(runtime)
    profile=' --profile '+shlex.quote(str(paths.profile)) if paths.profile else ''
    command='exec '+shlex.quote(python)+' '+shlex.quote(str(runtime/'main.py'))+profile+' "$@"\n'
    atomic_text(paths.launcher,'#!/bin/sh\n'+LAUNCHER_MARKER+'\n'+command,0o755)
    paths.icon.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(runtime/'assets/observatory.svg',paths.icon)
    atomic_text(paths.desktop,desktop_entry(paths))
    atomic_json(paths.installation,{'application':'Observatory','version':v,'python':python,'runtime':str(runtime),'launcher':str(paths.launcher),'dependencies':dependencies})
    report=paths.migrate(source) if not paths.profile else {'copied':[],'errors':[]}
    return {'version':v,'launcher':str(paths.launcher),'desktop':str(paths.desktop),'migration':report}


def uninstall(paths):
    if not paths.installation.is_file():raise ValueError('No managed Observatory installation was found.')
    data=json.loads(paths.installation.read_text());v=data.get('version','')
    import re
    if data.get('application')!='Observatory' or not re.fullmatch(r'\d+\.\d+\.\d+(?:-[a-z0-9.]+)?',v):raise ValueError('Invalid installation receipt')
    runtime=paths.data/'releases'/v
    if runtime.is_symlink():raise ValueError('Refusing to remove a symlinked runtime')
    marker=json.loads((runtime/'.observatory-release.json').read_text())
    if marker!={'application':'Observatory','version':v}:raise ValueError('Runtime ownership marker does not match')
    # Request a clean quit through the local profile socket before removing code.
    endpoint=paths.socket_path()
    if endpoint.exists():
        client=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM);client.settimeout(1)
        connected=False
        try:client.connect(str(endpoint));client.sendall(b'quit\n');connected=True
        except OSError:
            lock=Path(str(endpoint)+'.lock')
            try:
                pid=int(lock.read_text().splitlines()[0]);os.kill(pid,0)
                raise ValueError('Observatory is starting; quit it before uninstalling.')
            except (FileNotFoundError,ProcessLookupError,ValueError) as error:
                if isinstance(error,ValueError) and str(error).startswith('Observatory'):raise
                endpoint.unlink(missing_ok=True)
        
        finally:client.close()
        until=time.monotonic()+6
        while endpoint.exists() and time.monotonic()<until:time.sleep(.1)
        if endpoint.exists():raise ValueError('Quit Observatory before uninstalling; the running session did not stop.')
    if paths.autostart.exists() and MARKER in paths.autostart.read_text():paths.autostart.unlink()
    if paths.launcher.exists():
        if LAUNCHER_MARKER not in paths.launcher.read_text():raise ValueError('Launcher was replaced by another program; refusing to remove it.')
        paths.launcher.unlink()
    if paths.desktop.exists() and MARKER in paths.desktop.read_text():paths.desktop.unlink()
    if paths.icon.exists():paths.icon.unlink()
    shutil.rmtree(runtime);paths.installation.unlink()
    return {'removed':v,'keptUserData':str(paths.data),'keptPreferences':str(paths.config),'keptEvents':str(paths.state)}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    actions=parser.add_mutually_exclusive_group();actions.add_argument('--uninstall',action='store_true');actions.add_argument('--build',type=Path,metavar='ARCHIVE')
    parser.add_argument('--profile',type=Path,help='Install into an isolated profile (useful for staging)')
    parser.add_argument('--python',default=sys.executable,help='Python interpreter with dependencies installed')
    args=parser.parse_args()
    try:
        if args.build:print(build(ROOT,args.build));return 0
        paths=AppPaths(args.profile)
        result=uninstall(paths) if args.uninstall else install(paths,str(Path(args.python).resolve()))
        print(json.dumps(result,indent=2));return 0
    except (OSError,ValueError,subprocess.SubprocessError) as error:
        print('Observatory installer: '+str(error),file=sys.stderr);return 2

if __name__=='__main__':raise SystemExit(main())
