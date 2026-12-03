# Standalone Linux build

The x86_64 AppImage bundles CPython, PySide6/Qt 6.12.0, shiboken6, psutil 7.2.2 and supporting shared libraries. No Python installation or pip command is needed on the destination machine. Graphics drivers and glibc remain system requirements.

Run `chmod +x Observatory-0.25.0-x86_64.AppImage`, then open the file or run it from a terminal. If FUSE is unavailable, use `--appimage-extract-and-run`. To inspect or replace bundled libraries, use `--appimage-extract`; the ordinary shared libraries and Python runtime are under `squashfs-root/usr/observatory/_internal`. Replacing the AppImage does not remove your settings.

## Build

Build on Ubuntu 24.04 x86_64 with Python 3.12, libpython3.12, binutils, file, Qt's system graphics dependencies (including libgssapi-krb5-2), PyInstaller 6.22.3, PySide6-Essentials 6.12.0, PySide6-Addons 6.12.0 and psutil 7.2.2. Obtain appimagetool 1.9.1 from its official GitHub release, then run:

```bash
python tools/build_appimage.py --appimagetool /path/to/appimagetool-x86_64.AppImage --work /tmp/observatory-appimage-build
```

The build uses the explicit release inventory and excludes private recordings, preferences, captures and development logs. PyInstaller collects Qt's runtime plugins and QML modules. The executable AppRun wrapper forwards application arguments and clears external Python path overrides.

## Bundled component notices and sources

Observatory source and build script: https://github.com/infyrno1010101/observatory

- CPython (PSF license): https://www.python.org/downloads/source/
- Qt and PySide6/shiboken6 (LGPLv3/GPL or other module-specific licenses): https://www.qt.io/qt-for-python and https://download.qt.io/official_releases/qt/6.12/6.12.0/submodules/
- PySide6 sources: https://download.qt.io/official_releases/QtForPython/pyside6/PySide6-6.12.0-src/
- psutil (BSD-3-Clause): https://github.com/giampaolo/psutil/tree/release-7.2.2
- PyInstaller bootloader (GPL with distribution exception): https://pyinstaller.org/en/stable/license.html
- AppImage runtime (MIT): https://github.com/AppImage/type2-runtime
- Supporting Ubuntu shared-library source packages and copyright notices: https://packages.ubuntu.com/noble/

Qt libraries are dynamically linked and can be replaced in an extracted AppDir. The component authors retain their copyrights. Package metadata and available license files are included alongside the bundled libraries.
