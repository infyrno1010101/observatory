#!/usr/bin/env python3
"""Build an x86_64 AppImage using PyInstaller and an official appimagetool.

Run in a clean Python environment containing PyInstaller, PySide6 and psutil.
Use a portable Python and an older Linux build host for broader glibc support.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from release_package import release_files, version


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--appimagetool', type=Path, required=True)
    parser.add_argument('--runtime-file', type=Path, required=True,
                        help='Verified, pinned AppImage runtime (no implicit download)')
    parser.add_argument('--work', type=Path, required=True)
    args = parser.parse_args()
    work = args.work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    appdir = work / 'Observatory.AppDir'
    command = [sys.executable, '-m', 'PyInstaller', '--noconfirm', '--clean',
               '--name', 'observatory', '--distpath', str(appdir / 'usr'),
               '--workpath', str(work / 'pyinstaller'), '--specpath', str(work),
               '--hidden-import', 'PySide6.QtWidgets',
               '--hidden-import', 'PySide6.QtNetwork']
    for file in release_files(ROOT):
        if file.suffix != '.py':
            command += ['--add-data', str(file) + ':' + str(file.relative_to(ROOT).parent)]
    command += ['--add-data', str(ROOT / 'docs/APPIMAGE.md') + ':docs']
    for package in ('psutil', 'PySide6-Essentials', 'PySide6-Addons', 'shiboken6'):
        command += ['--copy-metadata', package]
    subprocess.run(command + [str(ROOT / 'main.py')], check=True, cwd=ROOT)
    shutil.copy2(ROOT / 'assets/observatory.svg', appdir / 'observatory.svg')
    # Keep the bundled fontconfig library paired with its own configuration.
    shutil.copytree('/etc/fonts', appdir / 'usr/share/fontconfig', dirs_exist_ok=True)
    (appdir / 'observatory.desktop').write_text(
        '[Desktop Entry]\nType=Application\nName=Observatory\n'
        'Comment=Animated Linux system monitor\nExec=observatory\n'
        'Icon=observatory\nCategories=System;Monitor;\nTerminal=false\n')
    launcher = appdir / 'AppRun'
    launcher.write_text('#!/bin/sh\n'
                        'APPDIR="${APPDIR:-$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)}"\n'
                        'unset PYTHONHOME PYTHONPATH\n'
                        'export FONTCONFIG_PATH="$APPDIR/usr/share/fontconfig"\n'
                        'export FONTCONFIG_FILE="$FONTCONFIG_PATH/fonts.conf"\n'
                        'exec "$APPDIR/usr/observatory/observatory" "$@"\n')
    launcher.chmod(0o755)
    target = ROOT / 'dist' / ('Observatory-' + version(ROOT) + '-x86_64.AppImage')
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists():
        raise FileExistsError('Refusing to overwrite AppImage: ' + str(target))
    subprocess.run([str(args.appimagetool.resolve()), '--appimage-extract-and-run',
                    '--runtime-file', str(args.runtime_file.resolve()),
                    str(appdir), str(target)], check=True,
                   env=dict(os.environ, ARCH='x86_64'))
    print(target)


if __name__ == '__main__':
    main()
