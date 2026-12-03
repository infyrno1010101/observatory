# Create and share Observatory themes

Themes are complete renderers: change panel arrangement, control geometry, materials, instruments, typography and motion by editing QML. They share the same collector, selection and replay state. They are not limited to changing colors.

## Authoring workflow

Open Settings → Create & share. Enter a unique lowercase identifier and display name, then **Create starter** and choose a parent folder. The starter is a full copy of the modern renderer, ready to edit in a text editor. New starters/exported built-ins use API 2 for process-investigation features; API 1 packages continue to load on 0.2, while 0.1 rejects API 2 packages instead of running unsupported controls. Change `Main.qml` for structure, `Instrument.qml` for instruments, `TechFrame.qml` for panel shapes, and add your own local QML, images or fonts. Settings → **Package folder** produces a `.obs-theme` file.

Equivalent commands, run beside `main.py`:

```bash
python main.py --theme-create my-console /tmp/my-console
# Edit /tmp/my-console, then package it:
python main.py --theme-pack /tmp/my-console /tmp/my-console.obs-theme
python main.py --theme-install /tmp/my-console.obs-theme --trust-theme
python main.py --theme my-console
python main.py --theme-list
python main.py --theme-export my-console /tmp/my-console-for-friend.obs-theme
```

Export files are never overwritten. Installed identifiers cannot replace bundled or already-installed themes. Use a new identifier for a revised package in this initial implementation. To edit an installed theme, exit the app, edit `user-themes/<id>`, then restart; hot reload is not implemented.

The editable `examples/aurora-console` and ready-to-share `examples/aurora-console.obs-theme` demonstrate a complete custom renderer. No telemetry, preferences or event history is included in exported packages.

## Package format

`.obs-theme` is a ZIP archive with `theme.json` at its root, not inside an enclosing directory. API 2 manifests (Observatory 0.2+; API 1 themes remain supported):

```json
{
  "version": 2,
  "api": 2,
  "id": "my-console",
  "name": "My Console",
  "author": "Your name",
  "description": "Your theme description",
  "entry": "Main.qml",
  "instrument": "Instrument.qml",
  "colors": {
    "background": "#090e18", "surface": "#101a2b",
    "raised": "#16243a", "line": "#243650",
    "text": "#eef4ff", "muted": "#96acc9",
    "accent": "#66f4d5", "secondary": "#8d9cff"
  }
}
```

Identifiers use lowercase letters, digits and hyphens, start with a letter, and contain at most 64 characters. The name is 1–100 characters. Entry and instrument are root-level local `.qml` filenames. Other local assets and components may be in subdirectories. Colors are six-digit hex values. Version 1 bundled manifests remain supported. Unknown API versions are rejected.

Archives are limited to 256 entries and 32 MiB compressed/uncompressed data. Installation rejects traversal paths, duplicate paths, symlinks and special files; files are staged and validated before the installed theme appears. Exporting a bundled renderer assigns `shared-modern` or `shared-receiver`. Receiver exports include its shared trace dependency.

## API 1 renderer contract

The shell loads the entry as an `Item` with `required property var host`. Set a string `layoutIdentity` and expose `scrollToWorkloads()`, `scrollToInspector()`, `scrollToChart()` and `scrollToTop()` methods for shell navigation. The shell owns window geometry, optional tray hosting, settings, alert/event history, package management and shared state. It does not duplicate these in the theme.

`host` exposes `closeToTray` (shell-managed background policy), `compact`, `motionEnabled`, `layoutPreset` (0 Overview, 1 GPU Workstation, 2 Investigation), `viewMode` (0 processes, 1 families, 2 GPU processes, 3 focused family members), `sortMode` (0 CPU, 1 memory, 2 GPU memory), `filterText`, `settingsOpen`, and `applyLayoutPreset(index)`. Respect `settingsOpen` when enabling application shortcuts. Respect `motionEnabled` for optional animation. Presets are optional theme behavior: the receiver intentionally retains its own stereo arrangement.

The global `monitor` exposes:

- `uiState`: the visible snapshot, theme tokens/URLs, selected record/history, CPU/GPU histories with `sampleTimes`, device inventories (`gpus`, `cpus`, `cpuIds`, `temperatures`), hold/replay state and timestamps. Missing readings are null or absent; show a dash, never an invented zero. Source fields can evolve additively.
- `rowsModel`: an incremental Qt list model. Its `record` role includes PID, creation time, name, CPU, memory and optional GPU memory. Reuse it rather than polling processes from QML.
- `setView(int)`, `setSort(int)`, `setFilter(str)`, `select(pid, started, kind)`, `clearSelection()`, `focusFamily(pid, started)`. `kind` is `process` or `family`; identity includes creation time to prevent PID reuse confusion.
- `toggleHold()`, `inspect(index)`, `step(delta)`, `saveWindow()`, `replayLatest()`, `goLive()`.
- `themeChoices`, `themeIndex`, `setTheme(id)` for installed renderers.
- `alertState`, `alertTargets`, `configureAlert(key, enabled, threshold)`, `configureAlertDuration(key, seconds)`, `setAlertDwell(seconds)`, `addTargetAlert(targetId, metric, threshold, duration)`, targeted-rule editing/enabling/removal, and history/read actions. `gpuChoices`, `gpuIndex`, and `selectGPU(id)` select the visible GPU independently from alert targets. Alerts evaluate live samples in Python, independent of the visible renderer or replay. `deliveryState`, `configureDelivery(key, bool)`, `configureDeliveryLevels(volume, cooldown)`, `testDesktopAlert()` and `testAlertSound()` expose shell-level desktop delivery settings; themes should not implement their own duplicate notifications.

The modern theme's instrument accepts `heading`, `value`, `detail`, `amount`, `tint`, `tokens`, `dense`, `history` and `sampleTimes`. These are the starter renderer's component contract, not a requirement that every custom theme use the same instrument. A custom entry can instantiate its own controls and instruments directly.

## Distribute and install

Send the `.obs-theme` file to a friend or host it on a website or release page. Download it normally, then use Settings → **Install package**. There is no built-in marketplace or automatic URL downloader in this release.

QML themes execute application code and may access files or the network through Qt. Archive validation is not a sandbox. Install only themes whose author and source you trust. The UI requires the trust switch; CLI installation requires `--trust-theme`. Installing stages the package without selecting it; selection in the theme picker executes it. A failed renderer can be replaced with the shell's **Open default theme** recovery button.

## Verify

```bash
python main.py --theme my-console --smoke
python main.py --theme my-console --window-size 760x600 --smoke
```

The smoke workflow expects the starter's named controls. For a completely different layout, use its own integration checks instead. Test live and recorded data, unknown GPU readings, held timelines, long labels, keyboard focus, display scaling, both density settings and disabled motion. Avoid continuous decoration timers: Hold should settle without needless painting.

## Temperature display preference

Raw temperature readings and stored rule thresholds are always Celsius. `monitor.temperatureUnit` / `uiState.temperatureUnit` is `C` or `F`; render readings with `monitor.formatTemperature(value, uiState.temperatureUnit)`, which preserves missing values as a dash. `displayTemperature(celsius, unit)` and `temperatureCelsius(displayed, unit)` convert editable values. Pass the unit explicitly in QML bindings so a preference change recomputes the text. `setTemperatureUnit(unit)` updates the preference without changing rule state.

## Process investigation additions (API 2, Observatory 0.2.0+)

`host.openProcessDetails()` opens the shared live process inspector. `monitor.investigationState` exposes live/current process data, asynchronous details, parent/children and session pins. `toggleProcessPin()`, `unpinProcess(pid, started)` and `selectLiveProcess(pid, started)` manage identity-bound pins and navigation. `uiState.selectedRecord` can represent a currently accessible live search match even before it has retained history; history gaps must still remain gaps. Recordings may include up to eight `pinnedProcesses` per snapshot. Full live search rows and private command-line metadata are not included in recorded snapshots.

## Optional I/O telemetry (Observatory 0.3+)

API 2 renderers may read `monitor.uiState.disks`, `volumes`, `interfaces`, and `ioHistory`. Default each collection to `[]` and history to `{}` for older snapshots/hosts. `themes/modern/IOPanels.qml` is a complete example and is copied into new starters. Each inventory row has an opaque `id` and readable `label`; preserve selector IDs rather than list positions.

Disk rows contain `readRate`, `writeRate` (bytes/s) and `busy` (% active time). Filesystem rows contain `device`, `mount`, `total`, `used`, `free` (bytes), and `freePercent` (user-available capacity). Interface rows contain `rxRate`, `txRate` (bytes/s), nullable `isUp`, `speed` (Mb/s) and `mtu`. `ioHistory[id]` has aligned arrays for disk rate/busy or interface rate fields, matching `sampleTimes`. Null entries are gaps, not measured zeros. Device inventories belong to the visible snapshot, including Hold/replay. Use `monitor.inspect(index)` to navigate the shared history.

Observatory 0.3.1 also exposes `ioDevices` (disks/volumes/interfaces union of `{id,label}` across the visible history) and `ioSourceKey` (changes between data sources). Use those inventories to keep historical devices selectable while current readings are absent. The shell's optional session-only `ioSelection` store preserves selections across theme changes. Rates may be displayed in B/s, KiB/s or MiB/s with explicit chart units; raw history remains bytes/s. Aggregate `rx`/`tx` can be null when unavailable.

`monitor.appVersion` exposes the installed application version as a constant string. The shell displays it in the persistent footer; custom renderers may also use it in their nameplates. This is separate from the theme package version.

The shell exposes `atlasQuality` (0 Off, 1 Efficient, 2 Smooth), saved independently of the master `motionEnabled` preference. The Atlas renderer falls back to session-only quality when hosted by an earlier shell.

The shell offers an optional session-only `chartCursor` object with `time`, `owner`, `update(time,source)`, `clear(source)` and `reset()`. Atlas links charts by monotonic sample time, not pixel positions or rolling indices. State also exposes `sampleLabels`, `memoryHistory` (%) and `memoryTotalMiBHistory`, aligned to `sampleTimes`. Cursor state is not saved in preferences or recordings.
