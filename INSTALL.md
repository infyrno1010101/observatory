# Install Observatory (Linux)

Requires Python 3.11 or newer, PySide6 and psutil. The tested dependencies are in `requirements.txt`. GPU utilization/memory requires the NVIDIA driver with NVML; CPU/RAM and available Linux temperature sensors work independently. `notify-send` and `paplay` provide optional desktop notification and audio delivery.

The current preview release is 0.31.2-preview.4. The stable release remains [0.28.0](https://github.com/infyrno1010101/observatory/releases/tag/v0.28.0). Use the AppImage for a standalone download, or install the source package into your own Python environment. The source installer installs the version in `VERSION`.

## Quick install from a release

### Standalone AppImage (x86_64)

Download `Observatory-0.31.2-preview.4-x86_64.AppImage` from the [release assets](https://github.com/infyrno1010101/observatory/releases/tag/v0.31.2-preview.4). It bundles Python, PySide6/Qt and psutil; no pip installation is needed.

```bash
chmod +x Observatory-0.31.2-preview.4-x86_64.AppImage
./Observatory-0.31.2-preview.4-x86_64.AppImage
```

You can also mark it executable in your file manager and open it. On systems without working FUSE support, launch with `./Observatory-0.31.2-preview.4-x86_64.AppImage --appimage-extract-and-run`. This extracts to a temporary directory and requires no system installation. The AppImage uses the same user preferences and recordings as the source version. Close any running Observatory instance before trying it. Delete the downloaded file to remove the application; preferences remain in the XDG folders below.

The AppImage is for x86_64 Linux desktops with glibc 2.39 or newer (such as Ubuntu 24.04). Graphics drivers and NVIDIA NVML, when used, come from your system. ARM, Windows and macOS are not supported by this artifact.

### Python source package

Download `observatory-0.31.2-preview.4.tar.gz` and `SHA256SUMS` from the [GitHub release](https://github.com/infyrno1010101/observatory/releases/tag/v0.31.2-preview.4). Open a terminal in your download folder:

```bash
sha256sum -c SHA256SUMS
tar -xzf observatory-0.31.2-preview.4.tar.gz
cd observatory-0.31.2-preview.4
python3 -m venv ~/.local/share/observatory/venv
~/.local/share/observatory/venv/bin/python -m pip install -r requirements.txt
python3 install.py --python ~/.local/share/observatory/venv/bin/python
~/.local/bin/observatory --theme process-orbit
```

You can then launch **Observatory** from your application menu and switch between all eight themes using the dropdown. This is a Linux source package; Python dependencies are downloaded separately by pip. It supports Wayland and X11. GPU readings require NVIDIA NVML; the other instruments work without it.

If `venv` is unavailable on Debian or Ubuntu, install `python3-venv` with your distribution's package manager first. A graphical Linux desktop and working Qt graphics drivers are required. No administrator access is needed for Observatory's installer.

## Existing Python environment

From the extracted release folder, if your Python already has the dependencies:

```bash
python install.py
```

This installs only for your user, without sudo. If dependencies are missing, create a dedicated environment and install them explicitly:

```bash
python -m venv ~/.local/share/observatory/venv
~/.local/share/observatory/venv/bin/python -m pip install -r requirements.txt
python install.py --python ~/.local/share/observatory/venv/bin/python
```

The installer never downloads dependencies automatically. It verifies the selected interpreter, copies an immutable versioned runtime, and creates `~/.local/bin/observatory`, a desktop launcher and icon. Launch **Observatory** from your application menu, or run `~/.local/bin/observatory`. Add `~/.local/bin` to PATH if your shell does not already include it. No login startup is enabled automatically.

## Storage

Default paths honor absolute XDG environment overrides:

- Preferences: `$XDG_CONFIG_HOME/observatory/preferences.json` (default `~/.config/observatory`).
- Themes and recordings: `$XDG_DATA_HOME/observatory/{themes,recordings}` (default `~/.local/share/observatory`).
- Event history: `$XDG_STATE_HOME/observatory/events.json` (default `~/.local/state/observatory`).
- Versioned app code: `$XDG_DATA_HOME/observatory/releases/0.31.2-preview.4`.

The source installer copies missing legacy preferences, event history, user themes and user recordings into these folders. Existing destination files and source files are never replaced or deleted. The private `host-demo.obs.json` development recording is excluded from migration and release packages. If installing an extracted release rather than the old project, start the updated source app once first to migrate its legacy data. Isolated `--profile PATH` sessions keep their data under that profile instead.

## Login startup and background mode

Settings → **Startup** enables or disables a managed XDG autostart entry after installation. **Start hidden in the tray at login** is optional. `observatory --start-hidden` also requests a hidden start. If no tray is supported, Observatory shows the window instead. `observatory --show-alerts` opens the alert center. Opening a second launcher reuses the current GUI for that profile; it does not create duplicate collectors or notifications. `observatory --quit` exits that GUI cleanly.

A login entry passes `--autostart`, which honors your saved hidden-start preference. If an instance is already running, autostart leaves it in its current state. Startup support does not install a daemon or require administrator privileges.

## Uninstall and update

```bash
python install.py --uninstall
```

You can also run the installer from the installed runtime. It requests a clean quit, removes managed launcher/icon/runtime/autostart files, and **keeps preferences, themes, recordings, events and any dependency environment**. If a session cannot quit, the uninstaller stops and asks you to close it. Unmanaged autostart entries are not deleted. To update, quit the app and install a release with a newer version; the stable launcher switches to that runtime and user data stays in place. Old version directories can remain until manually removed. Reinstalling the same version is rejected; uninstall it first if needed.

## Build and stage

```bash
python install.py --build dist/observatory-0.31.2-preview.4.tar.gz
python install.py --profile /tmp/observatory-staging
/tmp/observatory-staging/bin/observatory --smoke
python install.py --profile /tmp/observatory-staging --uninstall
```

Release files use an explicit allowlist: no user preferences, telemetry recordings, event history, screenshots, process receipts, research notes or performance captures are included. The archive contains runtime source, QML, assets, authoring documentation, the editable Aurora example and the installer; dependencies are supplied by your chosen Python environment.
