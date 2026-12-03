# Install Observatory 0.25.0 (Linux)

Requires Python 3.11 or newer, PySide6 and psutil. The tested dependencies are in `requirements.txt`. GPU utilization/memory requires the NVIDIA driver with NVML; CPU/RAM and available Linux temperature sensors work independently. `notify-send` and `paplay` provide optional desktop notification and audio delivery.

From the extracted release folder:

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
- Versioned app code: `$XDG_DATA_HOME/observatory/releases/0.25.0`.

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
python install.py --build dist/observatory-0.25.0.tar.gz
python install.py --profile /tmp/observatory-staging
/tmp/observatory-staging/bin/observatory --smoke
python install.py --profile /tmp/observatory-staging --uninstall
```

Release files use an explicit allowlist: no user preferences, telemetry recordings, event history, screenshots, process receipts, research notes or performance captures are included. The archive contains runtime source, QML, assets, authoring documentation, the editable Aurora example and the installer; dependencies are supplied by your chosen Python environment.
