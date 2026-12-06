# Desktop theme contract — version 1

Themes can replace the whole desktop composition and its instruments. Obsidian Signal is the default; Analog Receiver is an independent optional layout. Both run inside the same application window and share the same telemetry, incremental rows model, selected identity, bounded history and replay engine.

## Files

Each bundled theme contains:

- `theme.json`: identity, display name, version, local layout entry, instrument entry and required colors.
- `Main.qml` (or the named entry): a root **Item**, not another Window/ApplicationWindow.
- `Instrument.qml` (or the named instrument): the theme's instrument component.
- Additional local components/assets as needed. Current receiver charts reuse `../modern/SignalTrace.qml`.

Example manifest:

```json
{
  "id": "modern",
  "name": "Obsidian Signal",
  "version": 1,
  "entry": "Main.qml",
  "instrument": "Instrument.qml",
  "colors": {
    "background": "#090e18",
    "surface": "#101a2b",
    "raised": "#16243a",
    "line": "#243650",
    "text": "#eef4ff",
    "muted": "#96acc9",
    "accent": "#66f4d5",
    "secondary": "#8d9cff"
  }
}
```

Entry and instrument names must be flat local QML filenames. Their resolved paths must remain in the selected theme folder, and the folder must remain in its bundled or user theme root. Required color tokens are six-digit RGB values. The manifest is validated before replacing backend theme state. Runtime component/API validation is exercised by the GUI checks.

## Persistent host and replaceable layout

`Shell.qml` owns the only application window. A Loader replaces its desktop Item when the selected manifest's `layoutUrl` changes. Collection is not restarted.

Every layout receives `required property var host`. The host retains `compact`, `motionEnabled`, `viewMode`, `sortMode`, `filterText` and window size. Bind these properties rather than reinitializing them on theme changes. The backend retains selection and replay state.

The Item must provide a distinct `readonly property string layoutIdentity` and these navigation methods:

```qml
function scrollToWorkloads() { /* reveal the workload controls */ }
function scrollToInspector() { /* reveal the selected-workload inspector */ }
function scrollToChart() { /* reveal the main timeline chart */ }
function scrollToTop() { /* reveal the header */ }
```

Layouts should work at 760×600 with vertical scrolling where needed. Avoid horizontal overflow and keep shared actions available by keyboard.

## Shared semantic data and commands

The trusted layout context contains `monitor`:

- `uiState`: summary metrics, theme tokens, selection, selected display record and selected history. Missing values remain unavailable; graphs must not turn them into zero.
- `rowsModel`: incremental table model with a `record` role. Records include PID, creation time, name, user, normalized CPU, RSS MiB and nullable GPU memory MiB. Families add count and reported-member count.
- `themeChoices` and `themeIndex`: picker data derived from registered manifests.
- `setView(0..3)`: processes, families, GPU processes, retained family members.
- `setSort(0..2)`: CPU, RSS, GPU memory; `setFilter(text)` filters retained rows.
- `select(pid, started, kind)`: select a `process` or `family`; `clearSelection()` clears it.
- `focusFamily(pid, started)`: supplies the family identity for member view.
- `toggleHold()`, `inspect(index)`, `step(delta)`: shared live/history/replay interaction.
- `saveWindow()`, `replayLatest()`, `goLive()`: recording commands.
- `setTheme(id)`: selects an installed or bundled theme without resetting telemetry.

The root layout should reflect host control changes into the view/sort/filter commands. Selected identity uses PID plus creation time, not row position. Preserve the family heuristic label, shared-RSS caveat and partial/missing GPU attribution.

## Instruments and materials

Obsidian Signal's instrument Loader binds `heading`, `value`, `detail`, `amount`, `tint`, `tokens` and `dense`. The receiver uses its own analog instrument directly. A layout can choose a completely different instrument or component arrangement, as long as units, unavailable values and interaction meanings remain clear.

The default automatic renderer allows themes to pick GPU-backed effects at runtime. Use `--renderer software` to force the software scene graph at launch.

## Adding and checking a theme

This is a trusted-code theme framework with versioned packages, local installation, export, complete QML starters and saved preferences. Built-ins live in `themes/`; installed packages live in `user-themes/`. Pickers discover validated manifests. See `THEME-AUTHORING.md` for API 1, package limits, authoring and sharing. A sandbox, marketplace and visual designer are not implemented.

QML is executable application code and is not sandboxed by manifest path validation. Only themes from authors you trust should be loaded; the installer requires a trust acknowledgement.

Run:

```bash
python main.py --theme modern --smoke
python main.py --theme receiver --smoke
python main.py --theme receiver --compact --window-size 760x600 --smoke
python check_themes.py
```

The GUI contract uses stable object names for automated interaction checks: `processList`, `processRow0` (and subsequent indices), `processFilter`, `sortPicker`, `viewPicker`, `themePicker`, `inspectMembers` and `overviewTrace`. The twenty-switch check verifies a single persistent window, distinct layout roots, selection, replay cursor, density, view, sorting and filter preservation. Its short memory observations are not a long-term leak guarantee.

Terminal themes currently provide companion palettes over the shared terminal layout; replaceable terminal layouts are not implemented by this desktop contract.


## Receiver material and motion components

The receiver includes `MetalSurface.qml` (static procedural brushed finish, bevels and screw heads), `WoodSide.qml` (local procedural grain), `Instrument.qml` (separate static scale and dynamic needle layers), and `TuningDial.qml` (a relative-input rotary Control styled as a knurled aluminum knob). Materials are drawn locally; no external textures or network assets are loaded.

Meter scales remain 0–100% capacity rather than pretending CPU/GPU readings are audio dB. Numeric values are immediate telemetry; the optional 180 ms needle easing affects presentation only. Unknown readings show **NO SIGNAL** and no needle. **Damping** selects Smooth/Direct through `host.motionEnabled` for reduced motion and lower repaint cost. Motion runs only on changed readings, with no continuous decorative loop.

The rotary control selects the same historical sample as the timeline slider and keyboard; it is not a decorative volume control. Its stable object name is `tuningDial`, and `needleMotionSwitch` identifies the motion control for integration checks.

Earlier performance reports measured previous receiver artwork or the default modern theme. They should not be treated as measurements of the newer material/motion effects.

A short native receiver material check is recorded in `performance/receiver-material-check.json`. It observed no frames or canvas paints during the measured Hold interval after settling. This 30-second check does not cover full history rollover or long-term stability.

The receiver's later refinement uses one continuous silver faceplate rather than separate metal cards. A large top tuning assembly combines `TunerScale.qml` (0–100% position within the retained time window), the real history graph and the rotary control. CPU/GPU form the analog meter pair; `MemoryDisplay.qml` provides secondary RAM/VRAM numeric and segmented-capacity displays. All displayed units remain telemetry units, not invented radio frequencies or audio dB.


## Physical-control components

`TuningDial.qml` exposes bound `from`, `to`, `value`, `position` and `motionEnabled`, plus `engaged()` and `moved(real targetValue)` signals. Input emits requested values rather than assigning over the model binding. The timeline connects `engaged` to Hold and `moved` to sample inspection. `dragSensitivity`, `fineDragSensitivity`, `gripTeeth` and `helpText` allow smaller selector variants.

`VintageSelector.qml` wraps a smaller knob with `model`, bound `currentIndex` and `activated(int index)`. It uses distinct per-position travel for Function/Priority selection. `VintageButton.qml` provides key travel, checked latch depth, pilot indicators and keyboard focus. `VintageToggle.qml` adds a chrome bat lever using the same checked/backend semantics. Presentational easing follows `host.motionEnabled`; numeric telemetry remains immediate.

Run `check_receiver_inputs.py` for actual Qt mouse/wheel/key integration checks. Controls must keep their bound values intact after interaction and reflect updates from other controls.

The receiver glass refinement adds static inset shadows and restrained reflections over the tuner and meter faces. Knobs use fixed-light fluting, concentric machining marks and a chamfered face; the marker remains the moving part. Meter needles are tapered with a separate shadow and pivot cap. Damping uses a 330 ms bounded easing transition; it is a visual response, not a change to telemetry or a physical meter simulation. Disabling motion keeps direct updates.

The shell settings controls explicitly draw their text, backgrounds, switches and popup delegates from theme tokens. They must remain legible independently of the desktop's Qt Quick Controls style. Theme shortcuts yield while Settings is visible. The modern theme now adds static panel seams and a background grid, graduated capacity instruments, functional sidebar navigation and optional chart area fill (with gaps preserved). These effects have no perpetual animation timers.

The modern command-center refinement uses `TechFrame.qml` for locally drawn clipped-corner surfaces and calibrated edge details. Its CPU/GPU instrument traces use the same timestamps as the main timeline. The telemetry strip shows actual retained sample count, network throughput and disk usage. Endpoint highlights repaint with chart data; panel artwork has no looping animation. Sidebar buttons retain a visible last-activated destination.

The operations-console pass adds `ProcessorFabric.qml`: a balanced indexed matrix of logical CPU readings, with fill proportional to capacity and per-core tooltips. Status badges report retained CPU thread count and GPU availability from the visible snapshot. Timeline hover uses a separate crosshair and never changes the inspected sample until clicked. Workload CPU microbars use the same machine-normalized 0–100% scale as the numeric column.

**Signal Atlas** (`atlas`): optional dark telemetry console with live CPU/GPU trend strips, cyan/magenta schematic particle meshes and animated transport bands. All motion follows the global animation preference and pauses when not being viewed. Its paths are artistic rather than measured connections.

**Process Orbit** (`process-orbit`) uses a rotating workload schematic surrounded by live instruments. Cyan intensity follows host CPU. Amber markers select active retained families. The lower charts compare the eight busiest retained families, using the sum of all retained families as the share denominator. Prior readings match PID and start time. Live collection waits 1.5 seconds between scans while Process Orbit is selected. The field pauses in Hold, replay, hidden windows, and when scrolled out of view. On a GPU-backed Qt scene graph, the ring's vertex and fragment shaders compute the filaments, perspective, and traveling highlights. Efficient targets 20 fps and Smooth targets 60 fps. The software scene graph or a shader error activates the Canvas field at 12 or 24 fps. The packaged shaders can be rebuilt in the theme directory with `qsb -b --qt6 -o orbit.vert.qsb orbit.vert` and `qsb --qt6 -o orbit.frag.qsb orbit.frag`.


**Isobar · Claude** (`isobar`) implements Claude's telemetry-cartography direction with bone type, vermilion accents, an oblique measured per-core terrain, GPU light, and a blue RAM waterline. Terrain height uses the square root of measured utilization to make low loads legible. Contours retain the original percentage scale. Each CPU keeps its identity across historical samples. Missing readings remain empty, and the terrain texture updates on sample arrival. History strips and family strata open the same retained timeline and workload inspection used by the other themes.

**Meridian · OpenCode** (`meridian`) implements OpenCode's refractive-prism direction with cyan/violet facets, an amber GPU face, and a magenta RAM floor. The hero is a labeled schematic. CPU controls breathing and brightness, GPU controls heat shimmer, and RAM determines the floor height. Compact windows turn the prism into a horizontal blade and stack the instruments below it.

Both designs were independently commissioned through the local Claude and OpenCode clients. Their original briefs are included as `DESIGN.md` in each theme directory. The implementations use locally available system fonts. Both themes expose a theme dropdown, Hold/replay, timeline scrubbing, workload filtering and family inspection. GPU fields target 20/60 fps and stop in Hold, replay, hidden windows, Settings and when scrolled out of view. A software scene graph displays a static geometric fallback.


**Attractor · Workload currents** (`attractor`) makes the centerpiece a bounded directory of real process/family ribbons. Fixed absolute CPU/RSS/reported GPU-memory scales drive color and width. Labels, exact readings, filtering, identity-safe picking and the measured inspector make each ribbon actionable. Missing readings are dashed; incomplete family GPU memory carries ≥. Smooth uses GPU geometry and light packets with no per-frame Python; software uses a cached static counterpart. Hold/replay preserve the selected sample. System phases (Alt+P) retain the measured phase planes. See the [design contract](themes/attractor/DESIGN.md).

**Event Horizon** (`event-horizon`) combines a lensed accretion disk with selectable process stars and an optional original Tracks view. Star color uses the selected absolute CPU/RSS/GPU-memory scale; core area uses known RSS share across the matching directory (up to500 rows), with readable size caps and a hollow unknown glyph. A bounded32-record GPU population balances resource rank and RAM, preserves retained identities, and pins the selected record. Hover/selection pauses a star; its inward spiral and return are schematic. Hold freezes the current layout; scrub/replay positions are deterministic. The shared investigation deck preserves filtering, grouping, timeline, diagnostics and inspection. GPU Smooth/Efficient and a static software fallback share picking geometry. [Design contract and collaboration](themes/event-horizon/DESIGN.md).
