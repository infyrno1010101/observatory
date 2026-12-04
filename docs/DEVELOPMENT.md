# Observatory development notes

Historical implementation notes and measurements from the development workspace. Refer to the repository README for the current overview.

A read-only Linux desktop prototype with live telemetry and an interactive terminal companion. The default visual direction is modern and futuristic; themes can replace complete layouts and instruments.

## Run

Requires Python 3.11+, PySide6 and psutil. For desktop installation and startup options, see [INSTALL.md](../INSTALL.md).

```bash
cd /path/to/observatory
python main.py
python main.py --terminal
python main.py --theme receiver
python main.py --theme process-orbit
python main.py --theme isobar
python main.py --theme meridian
python main.py --view gpu
python main.py --compact --window-size 1000x760
python main.py --renderer auto
```

Space holds/resumes the desktop timeline; Ctrl+F focuses process filtering. The workload picker switches between processes, process families, GPU processes and family members. Families are the default. Select a family, then choose **Inspect members** to drill down. Select any row to inspect it. Drag the timeline to inspect a retained snapshot. Hold pins a separate history window while the bounded live buffer continues collecting. Resume returns to the latest live sample. Each window retains at most 120 snapshots, with up to 100 process rows, 100 family summaries (each retaining up to 32 members), and 100 reported GPU process rows per snapshot. Charts use monotonic sample times, so their horizontal spacing reflects actual collection intervals. The process table can sort its sampled top 100 CPU rows by CPU, RSS, or GPU memory. The dedicated GPU view retains reported GPU rows independently of their CPU rank. Live individual-process search examines the accessible process scan; Hold, replay and grouped views search retained rows.

CPU percentages are normalized to whole-machine capacity, not per-core capacity. Process RSS can include shared pages and should not be summed as unique physical memory. NVIDIA device 0 utilization, memory, temperature, board power, enforced power limit and fan speed come directly from NVML, when supported. Logical processor bars show per-core CPU utilization; hover for values. Missing values display a dash and a reason. Network rates aggregate interfaces and may include virtual/loopback traffic. Disk percentage describes root-filesystem capacity, not I/O throughput.

## Rendering mode

The desktop uses Qt's automatic graphics backend so Process Orbit can switch to its GPU field immediately when selected in Settings. When Qt uses its software scene graph, Process Orbit switches to Canvas. A shader error also switches the ring to Canvas. If Qt reports a graphics initialization failure, Observatory retries with software rendering.

Run `python main.py --renderer software` to force software rendering for the whole desktop. Qt environment variables can also influence automatic selection. The terminal frontend is unaffected.

## Desktop layout and selected history

The desktop supports windows down to 760×600. At narrower widths it stacks metric cards, CPU/GPU sections and the inspector; the page scrolls vertically so controls remain reachable. **Compact** or **Ctrl+D** toggles smaller spacing, instruments and table rows. Theme and density can be changed independently during live monitoring or replay.

Select a row to see CPU and RSS history alongside the same time window. Family history follows the root PID plus creation time; process history follows PID plus creation time and searches retained process, GPU and family-member rows. Gaps mean the identity was not retained, not zero usage or necessarily that the process exited. A reported zero remains a measured zero. CPU uses a fixed 0–100% machine-capacity scale; RSS uses an explicitly labeled adaptive MiB scale. These plots are calculated from existing snapshots without additional polling. Changing recorded/live sources clears selection to avoid associating identities across hosts.

## Save and replay a session

**Save window** (or **Ctrl+S**) saves the currently visible live/held/replayed window under `recordings/`. **Replay saved** loads the latest saved window. In replay, **Space** plays/pauses, **Left/Right** step samples and the timeline scrubs the recording. The interface labels recorded data explicitly and shows its original host. **Return live** resumes current telemetry when replay was opened from a live session.

Replay preserves recorded intervals rather than assuming exactly one second between samples. Offline replay launches no collectors. Both desktop and terminal can open the same file:

```bash
python main.py --capture recordings/session.obs.json --seconds 30
python main.py --replay recordings/session.obs.json
python main.py --terminal --replay recordings/session.obs.json
```

The format is versioned JSON with up to 120 samples and a 32 MiB file limit. It records process names, PIDs, usernames, ancestry summaries and metrics already shown in the application. It does not capture command lines or environment variables. It is a telemetry window, not a full process inventory or indefinite recorder. Invalid files are rejected before replacing the current view. Saves use a temporary file and atomic replacement. Recordings do not contain executable themes; the selected theme remains independent.

## Workload identity and GPU attribution

Families follow currently observed parent ancestry, stopping at known session launchers, shells, user boundaries, missing parents and parent identities newer than the child. This is explicitly a heuristic: it does not prove application, container or model identity, and membership can change when processes exit or reparent. Each process belongs to one family in a sample. Root PID plus creation time identifies a family. RSS totals include shared pages; they are not unique physical-memory totals.

GPU memory is queried using NVML compute and graphics process APIs on every discovered NVIDIA device. Per-PID memory totals combine reported allocations across devices. Overlapping records for a PID use the maximum reported allocation rather than adding duplicate values. Unsupported/sentinel values stay unavailable. The collector rechecks process creation time before joining NVML PIDs to its process snapshot; this reduces reuse errors, but the two APIs cannot provide an atomic snapshot. Unmatched NVML records are not invented as processes. These are process memory readings, not per-process GPU utilization. Family GPU memory sums only reported members and displays their count, so it is not advertised as complete attribution.

## Terminal controls

The interactive terminal uses curses and the same collector, bounded history and inspection state as the desktop:

- **Tab** switches processes/families/GPU processes.
- **j/k** or **Up/Down** selects a row.
- **Enter** on a family opens retained members; **Backspace** returns.
- **Space** holds/resumes live data or plays/pauses a recording; **Left/Right** steps the timeline.
- **s** saves the visible window, **r** replays the latest saved window, **l** returns to live data when available.
- **/** edits a name/PID filter; **Enter/Escape** ends editing.
- **q** or **Ctrl+C** exits and restores the terminal.

It redraws on new samples, input and resize, rather than continuously. The selected row has a CPU history sparkline using the shared identity-aware history layer; missing points are marked `?`. Non-interactive output prints one text snapshot after CPU counters warm up. Both terminal themes use capability-based terminal colors; desktop material effects remain specific to QML.

## Full desktop themes

Themes now replace complete desktop layouts inside a persistent `Shell.qml` window. Each manifest's `entry` chooses a root Item, while instruments, materials, typography, panel arrangement and control placement belong to the theme.

- **Obsidian Signal** remains the futuristic default: dense resource cards, aligned signals, per-core fabric and a side inspector.
- **Analog Receiver** is an optional console layout: a workload mixer, paired CPU/GPU analog meters, secondary RAM/VRAM displays, a prominent time tuner and channel inspector with a continuous brushed-metal faceplate, walnut side cheeks, recessed backlit meter faces, bezel shadows, engraved controls and a functional knurled timeline dial. **Damping** selects smooth or direct needle response without changing numeric measurements.

Theme changes preserve telemetry, selected workload, replay cursor, density, view, sort and filter state. The theme picker is populated from registered manifests. Layout and instrument paths, token values, names and versions are validated. Bundled and installed user themes are supported. QML executes code; package validation is not a sandbox. Install only from trusted authors.

See `THEMES.md` for the authoring contract and `check_themes.py` for the twenty-switch integration check. Theme packages and saved preferences are implemented. Renderer requirements and a visual designer remain planned. See `THEME-AUTHORING.md` for package creation and sharing.

## Scope

Independent PySide6/psutil prototype; the existing C++ btop fork is untouched. This validates the native frontend and data/view boundary before isolating C++ collectors. The terminal companion shares this prototype's collector and inspection state. It does not replace btop's mature terminal UI. Container/model relationships, remote hosts, long-running recording, AMD/Intel GPU utilization/memory metrics remain planned. Multiple NVIDIA GPUs are supported through NVML.

## Verification

```bash
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software python main.py --smoke --screenshot preview.png
```

An eight-second host capture is included as `recordings/host-demo.obs.json` for trying offline playback.

The smoke run checks QML loading, real collection, process/family selection, family-member drill-down, GPU view loading, filtering, keyboard Hold/Resume, historical selection, live instrument switching in both directions, saved-window round trips, replay controls, compact/comfortable instrument switching, scrolling and rendering warnings. Small-window and analog-theme runs use the same checks. Regression tests cover buffer rollover while pinned, collection-error visibility during Hold, recovery, theme-state preservation, invalid theme IDs, ancestry grouping, user boundaries, parent PID reuse, duplicate GPU records, recording validation, playback timing, offline/live isolation and atomic-save failure behavior:

```bash
python -m unittest discover -s tests -v
``` Use a normal desktop session for hardware-accelerated visual review. No process-control actions or network services are included.


## Performance checkpoint

The incremental table model avoids resetting delegates on each sample, and the desktop receives summary fields instead of nested history payloads. Hold and paused replay suppress view notifications while collection continues. Derived state is invalidated before notifying the UI.

The first display-data optimization checkpoint, before the newer sampler changes, showed about 11% lower live CPU and 15% lower end-of-live RSS, with no redraws in the measured Hold interval. These are software-renderer measurements, not native GPU results or a long-session stability guarantee. See `performance/PERFORMANCE.md` and its raw JSON reports. Run `python benchmark.py --output performance/current.json` to repeat the check.

The main chart now has labeled scales, current CPU/GPU legend values and hover sample readings. Click or drag the chart to inspect the nearest retained timestamp. Table rows and filter controls have visible keyboard focus.


## Process sampling and observer cost

Process attributes and CPU counters share one `oneshot()` read window. The sampler keeps psutil's fresh PID-reuse check before the other fields, tracks CPU baselines by PID plus creation time, and reads each process's real UID on every sample. UID-to-name resolution has a 60-second TTL and a 256-entry LRU bound; account renames may take up to 60 seconds to appear. Changed process UIDs are observed on the next sample.

The observer footer uses this application's own process row, with no extra polling. It shows RSS and CPU normalized to whole-machine capacity; in Hold/replay it describes the selected historical sample, like the other readings. Recordings created before this field was added simply omit it.

`python benchmark_collector.py --output performance/collector-current.json` measures collector-only CPU and cadence. `python benchmark.py --backend native --output performance/native-current.json` opens a timed native-renderer window and closes it automatically after its live and Hold phases. Native and software results must be compared separately.


The second checkpoint reduced collector-only CPU by about 23% (7.18% → 5.54% of one core). A separate 150-second native Wayland/OpenGL run measured 6.82% of one core live, roughly 386 MiB RSS and 55.6 MiB GPU allocation. Hold generated no redraws while collection continued. Native memory cost remains substantial, and these short checks are not long-session stability guarantees. See the full performance report for private/proportional memory, raw measurements and measurement conditions.


## Receiver control feel

The receiver tuning knob uses relative dragging: grabbing it pins the current window without jumping to a mouse angle. Drag right/up to advance, left/down to reverse. **Ctrl-drag** gives fine movement; **wheel/arrows** step one sample, **Shift** steps five, **Page Up/Down** steps ten, and **Home/End** reaches the stops. Reversing at a stop responds immediately. The knob stays synchronized when the chart or slider selects another sample.

The smaller **Function** and **Priority** knobs select workload view and sort order using discrete positions. They do not move the time cursor. **Hold**, **Compact**, and **Damping** reflect their actual state through latched controls. Hold/Compact use pushed-in keys with pilot indicators; Damping uses a chrome toggle lever with Smooth/Direct state text. Momentary actions have visible press/release travel. Focused keys respond to Space as buttons; the global Hold shortcut remains available outside editing and focused hardware controls.

`python check_receiver_inputs.py` sends mouse drags, wheel events and keyboard input through the actual Qt window. It checks relative movement, fine input, stops, source synchronization, key travel, latched state, keyboard feedback and independent selector behavior.

### Desktop settings

Open **Settings** at the bottom right, or press **Ctrl+,**. Choose the theme, compact layout, control/needle animation, workload view, and sort order. Theme, appearance, view, sort, and window dimensions are saved on a normal exit to `preferences.json` beside `main.py`. Search text, selected workloads, and replay position are not saved. Member inspection reopens in Families view. **Restore defaults** returns to the modern theme and standard layout.

Explicit `--theme`, `--view`, `--compact`, and `--window-size` arguments override saved values. Use `--preferences PATH` for another file or `--no-preferences` for an isolated session. Smoke checks, screenshot runs and capture do not read or write desktop preferences. The terminal companion reads only the temperature-unit choice and never writes desktop preferences. Malformed values fall back to defaults.

### Focus mode

In the modern theme, select **Expand** on Resource signals, Logical processor fabric, Workload matrix, or the workload inspector. Each view fills the workspace using its existing live controls. CPU cells show larger per-core percentages. Filtering, sorting, chart scrubbing, selection, and recording controls continue to work. Press **Esc** or **Return / Esc** to restore the dashboard and its scroll position. **Ctrl+F** opens workload search, leaving another focused panel when necessary. Focus mode is temporary and is not saved as a preference.

Run `python check_focus.py` to check panel expansion/restoration and retained investigation state.

### Workspace presets and reading explanations

The modern dashboard has **Overview**, **GPU Workstation**, and **Investigation** presets. GPU Workstation emphasizes GPU load/VRAM and selects GPU processes sorted by GPU memory. Investigation places a larger workload table and inspector first; Overview returns to the balanced arrangement. Selecting Overview or Investigation starts in Families sorted by CPU. Filtering, selection and replay position remain intact, and the preset is saved with your desktop preferences. Presets are also available in Settings; the receiver keeps its stereo arrangement.

GPU temperature, GPU power, and GPU fan speed have **What this measures** help. GPU power is graphics-card power, not motherboard or whole-system power. GPU fan speed is the NVML percentage reading, not RPM or a motherboard/case-fan sensor. Unsupported readings remain a dash.

Run `python check_layouts.py` for preset, explanation, and minimum-window checks.

### Alerts and durable event history

Open **Alerts / … active** in the footer, or use Settings → **Configure alerts & events**. Enable CPU utilization, system-memory usage, GPU utilization, GPU temperature or GPU-memory usage rules and choose thresholds. All rules start disabled. Each rule can use a duration of 0–86,400 seconds; 0 triggers on the next qualifying sample. Quick rules inherit the default duration until given an individual duration; recovery uses a five-percentage-point margin, or 3°C for temperature, bounded at zero. Rules evaluate new live snapshots even during Hold or while viewing a recording; recorded samples never create alerts. Missing readings reset pending dwell and mark active readings unknown rather than recording a false recovery.

Events include threshold crossings, recoveries, unavailable readings, and active-alert resets after configuration changes. The newest 500 events are saved atomically to `events.json` beside the preferences file. Rules save with desktop preferences on exit. Active state starts fresh on restart; historical events remain. Clear history removes events without disabling active rules. Alerts can also use desktop notifications and an optional sound; configure delivery at the top of Alerts & events. Isolated/smoke sessions do not read or write the event file.

### User theme framework

Settings now includes starter creation, folder packaging, package installation and export. Share `.obs-theme` ZIP packages through a website or directly with friends. Download a package normally, then install it locally. Installed themes appear in both theme pickers and are remembered across launches. See [THEME-AUTHORING.md](../THEME-AUTHORING.md) for API 1, CLI commands, the complete authoring contract, trust requirements and the editable Aurora example.

### Targeted alerts and multi-device monitoring

In Alerts → **Add a targeted rule**, search for a target, select a metric, set **At or above**, and set **For at least** in seconds. For example: all CPUs at 100% immediately, GPU 1 at 100% for 30 seconds, CPU package 1 at 95% for 60 seconds, a process at 100% for 10 seconds, or an NVMe temperature sensor at 70°C. Up to 64 targeted rules can be enabled, edited, disabled or removed; each has its own duration. The five quick rules remain available, and their GPU readings explicitly refer to device 0.

Targets include the whole CPU system, individual CPU packages/sockets, logical CPUs, system RAM, every NVML-visible NVIDIA GPU, exposed temperature sensors, exact-name process groups, and individual PID + creation-time identities. Process CPU uses **100% = one logical CPU** and can exceed 100% for multithreaded or grouped processes. System/package/core CPU uses the total capacity of that target. Process memory is RSS in MiB; named groups sum RSS and can count shared pages more than once. Targeted process rules evaluate the full accessible live process scan, not just the retained top 100. The picker lists up to 512 unique process names and 4,096 individual processes; it refreshes about every five seconds.

GPU rules bind UUIDs when NVML exposes them, so reordering device indices does not retarget a rule. The fallback identity is an index when UUID is unavailable. Sensors bind device/channel identifiers from Linux hwmon; labels retain their driver and device names rather than guessing a motherboard or CPU assignment. CPU package topology comes from Linux sysfs. Missing targets reset pending dwell and active targets become unknown. Disconnected devices never count as measured zero.

Settings → **Displayed GPU** selects which GPU drives the main GPU instruments and chart when multiple GPUs are present. Process GPU memory remains the sum across reported GPUs. Recordings retain optional device inventories and remain compatible with older windows. Current host validation used one CPU package and one RTX 3090; two-package/two-GPU behavior is covered by synthetic tests. AMD/Intel GPU utilization requires a future provider; their temperature readings can appear if the OS exposes sensors.

Run `python check_target_alerts.py` to verify the targeted-rule UI, independent GPU selection/history, and sustained rules for processes outside the retained table.

### Desktop notifications and optional sound

At the top of **Alerts & events**, configure **Desktop notifications**, **Play an alert sound**, **Only when Observatory is in the background**, and **Also notify when a reading recovers**. Defaults: desktop notifications on, background-only on, sound off, recoveries off, sound volume 35%, minimum batch gap 10 seconds. Volume (0–100%) and minimum batch gap (0–300 seconds) save with desktop preferences on exit.

Fresh threshold crossings and lost readings queue delivery; enabling recovery notices also includes recoveries. Nearby events are grouped for about 700 ms, with at most one popup and sound per batch. During cooldown, later events wait and are summarized rather than silently removed from history. Long batches show the first five messages and a remaining-event count. Historical events are never replayed as notifications, and continued over-threshold samples do not repeat a crossing. Background-only filtering applies to both popups and sound.

**Test notification** submits a desktop test even while Observatory is foregrounded. **Test sound** plays the bundled original chime at the configured volume, even if automatic sound is off. Volume zero is muted. The helpers are non-blocking, timeout after five seconds, and report failures in the delivery section and footer. The app requests that the desktop suppress its own notification sound to avoid doubling the optional chime. Desktop notification/Do Not Disturb policy and system audio settings remain authoritative; successful submission does not guarantee a visible popup or audible sound.

Linux delivery uses `notify-send` (libnotify) and `paplay` (PulseAudio or PipeWire's PulseAudio compatibility). Missing helpers are reported without disabling event history. Keep Observatory running/minimized, or enable close-to-tray on a supported desktop. Quit Observatory stops monitoring. Smoke, screenshot and `--no-preferences` sessions disable external delivery, including test buttons. The terminal companion does not currently enable desktop delivery.

### System tray and close-to-tray

On supported desktops, a native Observatory tray icon shows active-alert and unread-event counts. It turns amber for active alerts. Click it to reopen the app, or use its menu to open **Alerts & events** or **Quit Observatory**.

**Keep monitoring in tray when window closes** is available in Alerts & events and Settings → Background monitoring. It starts **off**, preserving normal close-to-exit behavior. When enabled, closing hides the window, saves preferences, and keeps the same collector, alert rules and delivery queue running. Quit from the tray menu or Settings to stop monitoring and save state. The choice persists across restarts.

If a tray is unsupported, closing exits normally even if the saved preference is on. If the tray host disappears while Observatory is hidden, the window is restored within about five seconds so it cannot become inaccessible. Desktop policies may restrict focus-stealing when reopening; the app requests activation. No auto-start or independent background daemon is installed. Smoke/screenshot/isolated sessions do not register a tray icon.

`python check_tray.py` checks hide/reopen, live alert state, tray-loss recovery and unsupported-host fallback with a deterministic tray host. Native registration and hide/reopen are also verified on the development desktop. Qt Quick Controls use the Basic style underneath Observatory's own renderers, avoiding desktop-style assumptions about custom control content.

### Celsius or Fahrenheit

Settings → **Temperature units** chooses Celsius (°C) or Fahrenheit (°F), saved across restarts. Both bundled themes, temperature alert editors, target metric units, new alert events and desktop notification messages use the preference. Temperature inputs support one decimal place. Existing event history retains the explicit unit used when each event was recorded.

Sensors, recordings and saved thresholds stay in Celsius. Switching units does not change thresholds, pending dwell, active alert state or recovery behavior; the 3°C recovery margin is 5.4°F. Use `--temperature-unit C` or `--temperature-unit F` to override the saved choice. The terminal companion reads this one display preference without enabling desktop alerts or writing desktop preferences; `--no-preferences` uses Celsius unless overridden.

### Installation and login startup

`python install.py` installs a user-local versioned runtime, application-menu entry, icon and `~/.local/bin/observatory` launcher. It uses your selected Python environment and does not download dependencies or enable login startup automatically. Settings → Startup controls **Start Observatory at login** and **Start hidden in the tray at login**. Normal launcher clicks reopen the existing GUI; `--show-alerts` opens events, `--quit` stops it, and `--start-hidden` requests the tray with a visible-window fallback.

Normal runs now use standard XDG config/data/state folders. Legacy project preferences, themes, user recordings and events are copied only when missing; originals and existing destinations stay untouched. See [INSTALL.md](../INSTALL.md) for exact paths, migration, isolated profiles, building a release, and uninstalling while retaining user data.

### Process investigation (0.2.0)

**Ctrl+F** in the modern or receiver theme switches to individual processes. In live Process view, entering a name or PID searches the full accessible process scan and shows up to 500 sorted matches. An empty search keeps the busiest retained rows. Family, GPU, Hold and replay views continue searching their retained source; they do not mix in unrelated live rows.

Select an individual process and choose **Details** for executable path, shell-quoted command line, status, thread count, uptime, parent and direct children. Reads run in the collector thread, refresh about every five seconds for the selected identity, and report permission failures or disappearance. Paths/command lines are selectable text; they are never executed. Command lines are capped at 32 KiB and truncation is indicated. This metadata is live-only and excluded from recordings.

**Pin history** retains future samples for up to eight processes even when they drop out of the busiest list. Pinning does not invent earlier history; missing samples stay gaps, and PID + creation-time identity prevents reuse from inheriting history. Pins last for the session, persist across theme changes, and appear in the process inspector's pin list. Unpinning stops future retention without erasing existing samples. Saved windows include pinned CPU/RSS/GPU samples, not command lines. Settings → **Process investigation / pins** opens the shared inspector in either theme.

CPU explanations distinguish machine-capacity percentages from the one-logical-CPU scale used by targeted alerts; RSS and GPU attribution caveats are shown in the inspector.

### Process investigation readouts (0.2.1)

The process drawer shows current CPU usage, resident RAM and reported GPU memory, with CPU and RAM history. Click either chart or use Previous/Next to inspect a retained sample; Resume live preserves the process selection. Missing samples remain gaps. Pin a process to retain future samples beyond the busiest-process list. CPU is shown as a percentage of total machine capacity, with a separate one-logical-CPU reading in live mode.

## Disk and network monitoring (0.3.0)

Use the modern sidebar's **I/O** shortcut or scroll down in either theme. Choose a disk, mounted filesystem or network interface independently. Disk panels show read/write rates, device active time and both histories. Filesystem free space is separate from drive activity. Network panels show receive/send rates, history, interface status and reported link speed. Click a chart to inspect that snapshot; Hold and recordings preserve the same device history. Missing or reset counters remain gaps. In the terminal, press **i** for I/O and **j/k** to scroll through devices, filesystems and rate histories.

Live readouts adapt between B/s, KiB/s and MiB/s; each history chart labels its current units (1 KiB = 1,024 bytes; 1 MiB = 1,048,576 bytes). Alert thresholds remain in MiB/s; link speed uses Mb/s (bits). Device active time is the percentage of elapsed time with I/O in progress, not fullness or an exact measure of drive saturation. Whole-device counters omit partitions; layered storage can still overlap. Interface traffic can include virtual adapters and loopback. An interface being up does not establish internet reachability. Capacity checks cover accessible local device-backed mounts; network filesystem capacity is excluded. Linux reserved blocks can make used plus user-available free smaller than total.

Alerts → Targeted rules supports disk active time, filesystem used-space percentage and interface receive/send rate. For example, **90% used** alerts at **10% free or less**; network thresholds start at 0.1 MiB/s. Each rule supports a sustained duration and the existing notification, optional sound and event history. Missing devices become unknown rather than recovered. Drive targets prefer hashed hardware identity when available; filesystem targets identify a device path and mountpoint, and network targets identify interface names. A filesystem replaced at the same location retains that location's rule. Selectors keep the chosen ID when a device disappears.

New recordings include optional I/O inventories and counters. Old recordings remain readable and show unavailable I/O. These windows retain at most 120 snapshots; they are not long-term disk/network logs.

### Review fixes (0.3.1)

Counter families use their own read timestamps, so a variable process scan does not distort disk/network rates. Device selectors include the retained history inventory: selecting a moment without the device shows unavailable current readings while preserving its history and gaps. Selections survive theme changes and reset when changing live/recorded sources. Small rate scales and fractional axis labels stay readable; device picker keyboard input does not trigger timeline shortcuts. Long local mount paths are supported in recordings. Aggregate footer traffic covers active adapters, preserves unknown/reset readings, and can include overlapping virtual/loopback counters. Root used-space percentage follows the same total-minus-user-available-free definition as filesystem alerts. First/reset aggregate readings can be null in new recordings; use 0.3.1+ to read these windows.

Claude reviewed both theme screenshots and the relevant source. Concrete findings were fixed and tested; its receiver-specific styling suggestions remain future design work. OpenCode could not produce a review because both attempted models returned a provider quota error. Review outputs are in the project research directory, excluded from release packages.

### Vintage I/O instruments (0.3.2)

The receiver now has illuminated moving-coil style read/write and receive/send meters, cream dial faces, fine calibrated ticks, needle shadows and inset glass bezels. These measure linear throughput, with an explicit shared automatic range and exact digital readings. Capacity has a separate segmented used-space indicator. Histories remain available beneath the meters. Missing readings show NO SIGNAL without a needle; disabling animation disables needle easing too.

Receiver I/O refinement 0.3.3 adds stepped metal bezels, corner fasteners, recessed glass and clear 1–2–5 automatic meter ranges. Dial scales remain linear and are labeled independently of the history scale.

Receiver instrument refinement 0.3.4 adds brushed housings, tapered counterweighted needles, shaded pivots, asymmetrical lamp glow, glass reflections and decorative zero-adjust service plates. These physical details are presentation only; telemetry and calibration stay automatic.

Receiver controls 0.3.5 add six-detent disk/network meter range knobs (Auto, 1, 10, 100, 1,000 and 10,000 MiB/s full-scale). Drag, wheel, or use arrows; Home restores Auto. Fixed scales affect only the analog meters. Exact readings and chart scales stay independent; an over-range marker indicates values above the selected dial. Calibration survives theme switches during the session and resets on a new data source or app restart. Needle settling respects the animation preference.

Receiver controls 0.3.6 enlarge the range knobs, add fixed engraved stops, rotate machined flutes under stationary lighting, and apply a small detent dead band to prevent drag jitter from changing ranges. Keyboard and wheel input remain discrete. Glass edge shadows are deeper; all existing unknown/over-range behavior remains available.

Receiver instrument refinement 0.3.7 adds ivory pointer inlays, metal mounting collars and larger range legends. Analog meter interpolation uses a 160 ms rise and 420 ms return; digital readings remain immediate. Disabling animation or losing a reading stops interpolation immediately.

This refinement also pins instrument component sources to their owning layout and defers/coalesces layout replacement, preventing cross-theme loading during rapid switches.

Receiver panel refinement 0.3.8 adds a shared I/O header, matching metal legend plates and cabinet fasteners. The running app version appears in the persistent footer in every theme and on the receiver nameplate; it is read from the installed VERSION file.

## Signal Atlas (0.4.0)

Choose **Signal Atlas** in the theme picker or launch `observatory --theme atlas`. This optional theme takes its dense navy, cyan and magenta styling from the reference, with measured CPU/GPU trend panels and an animated schematic signal field. Live CPU/GPU load shapes the particle meshes; peripheral values are real telemetry. Curves/particles are decorative, not traced process or network connections. The normal workload investigation, I/O, alerts, layouts and recording controls remain available below the field.

Efficient animation is bounded to 10 updates per second; Smooth offers 30 updates per second and pauses when disabled, held, hidden, minimized, behind a drawer/focus panel, or outside the viewport. Charts remain readable with animation off. Settings → Create & share can export the complete theme; a portable package is also built in dist. The default modern and receiver themes remain selectable.

Receiver range knobs additionally have grip press feedback and double-click-to-Auto. Existing detent hysteresis, keyboard controls and over-range indicators remain supported.

### Interactive Signal Atlas (0.5.0)

Click the cyan CPU or magenta GPU mesh, or use their keyboard-accessible Inspect buttons, for live readings and resource history. Clicking inspector history holds the shared timeline at that sample; Open timeline navigates to the full chart. GPU readings include its name, utilization, VRAM, temperature in your preferred units, and power. CPU readings explicitly use total machine capacity. The schematic paths remain decorative, not observed connections.

The dense top strip includes CPU/GPU utilization, RAM, VRAM, GPU temperature and aggregate traffic. The field adds longitudinal filaments and a selection outline. Animation quality is available in the theme header and Settings: Off, Efficient (10fps), Smooth (30fps). The choice persists across restarts. Global animation disable still takes priority. Off keeps telemetry and interaction live; Smooth uses more CPU. Inspectors, hidden/minimized windows, Hold, focus panels, drawers and offscreen content pause decorative motion.

Signal Atlas depth refinement 0.5.1 replaces regular wire shells with organic, perspective-projected particle surfaces, depth sorting, shaded silhouettes, front/back ribbons and trailing light packets. Measured load changes interpolate smoothly while exact readings remain immediate. Cached palettes and surface deformation terms reduce repeated work. Efficient remains the default; motion still pauses when not being viewed or when disabled/held.

Signal Atlas depth refinement 0.5.2 adds a perspective-twisted ribbon envelope, translucent membrane strips, inner particle layers and softly rounded foreground particles in Smooth mode. Fixed scene lighting now follows rotated surface normals. Frame progression uses elapsed time with pause resets and a capped catch-up interval, keeping motion speed consistent across quality modes without jumping after hidden/held periods. Shared curve calculations and particle palettes are cached.

Signal Atlas chart conversion 0.5.3 replaces round resource gauges with compact trace/capacity strips, square console frames and a denser logical-CPU matrix. Main charts use fine traces, min/max whiskers over adjacent retained samples, last-value tags and right-side frequency profiles. FREQ counts known readings by value band; widths are relative to the largest count. Overlaid profiles describe the first trace (CPU, disk read, or network receive). Legends explain the marks; gaps stay unknown and measured zero remains zero. Charts use retained telemetry rather than synthetic financial data.

### Linked Atlas investigation (0.6.0)

Hover any Atlas chart to synchronize crosshairs by sample timestamp across differently sized plots. Tooltips show precise readings, original recorded clock labels and offsets from the latest retained sample. Leaving the charts clears the shared cursor; timestamps outside a retained window remain unavailable. Clicking still holds the shared timeline.

Disk read/write and network receive/send now use stacked fills: the upper boundary is the sum of the two known rates, while tooltips preserve each individual rate and units. Missing contributors produce gaps in the combined band. FREQ still describes the first trace.

Selected workload CPU history is compared with total machine CPU in gray. RAM history compares selected RSS as a percentage of that sample's physical RAM capacity with host memory usage in gray; RSS includes shared pages and is not unique physical allocation. Raw RSS remains in the workload details. Capacity denominators follow each retained sample, including Hold and replay.

Signal Atlas panel refinement 0.6.1 adds compact measured-window low/mean/high/previous-step statistics, labeled combined I/O summaries, expanded frequency counts, a bottom telemetry ribbon and tighter console controls. Percentage deltas use percentage points; rate deltas retain their rate units. Missing last/previous readings make the change unavailable rather than zero. Summary statistics exclude missing values and include measured zero.

Signal Atlas animates arriving samples across CPU, RAM, process, disk and network histories using one shared 10/30 fps transition clock. Capacity meters ease toward measured readings. Numeric labels, hover values and statistics remain exact; missing readings remain gaps. Off, Hold, replay and hidden windows stop arrival transitions.

Signal Atlas 0.6.3 adds a measured five-sample trailing range envelope to expanded filled charts, fine grid subdivisions, layered trace glow and arriving endpoint lights. The schematic particle field folds and rotates at a more visible pace, with front-facing meridians and softer ribbon light packets.

Signal Atlas 0.7.0 rebuilds the schematic field as two overlapping three-lobe particle unions inside a closed translucent membrane. Surface samples inside neighbouring lobes are culled; reusable typed projection buffers and brightness buckets replace allocating depth sorts. Six fan rails per side frame measured readings. GPU temperature, board-power and fan-duty histories now have dedicated Atlas charts with linked cursors, gap handling, selected-device identity and display-only °C/°F conversion. The single-viewport overview follows in 0.8.0.

Signal Atlas 0.8.0 replaces its scrolling overview with a responsive fixed viewport: six telemetry cells above a large schematic field, CPU matrix and GPU power/fan charts below, plus a compact status strip. The complete composition fits 760×600 through 1920×1080 in native layout checks. The sidebar opens detailed Signals, Workloads, Inspector and Storage & network views; SYS returns to the fixed overview. Investigation state is retained across navigation. Small charts suppress crowded axis labels and retain named units, exact hover readings and click-to-Hold. Faster lobe deformation, closer cloud overlap, surface jitter and animated-centre picking refine the field motion. Detailed selectors remain in the Storage & network view and drive the overview's device traces.

Signal Atlas 0.8.1 adds coherent surface folds and soft lobe-intersection fades, a faster deforming membrane, finer irregular particle grain, and round ribbon light trails. Linked brightness buckets visit each visible particle once; four gradients are shared across ribbon strokes. Efficient/Smooth point counts increase to 2200/3200 per cloud. `capture_atlas_motion.py --frames-dir /tmp/atlas-frames` captures a deterministic fixture animation study with constant telemetry; it is not a real-time performance measurement.

Signal Atlas 0.9.0 adds interior particles and denser translucent volume to the deforming clouds, with broader ribbon membranes. The surrounding console now includes an actual per-core history fan, a selected-time core-utilization histogram, RAM/VRAM capacity rails, directional disk/network rates, and compact power/fan panels. Core histories follow logical CPU identities through reordering and hotplug, with legacy unidentified slots kept separate; at most 64 histories are displayed and the total retained count is labelled. Auto range snaps to labelled ten-point percent limits and includes the measured host average; a 0–100% toggle is available. No simulated future traces are shown.

Signal Atlas 0.9.1 gives overview panels different measured chart styles: CPU lines, GPU sample stems, RAM steps, temperature sample markers and paired disk/network rate bars. RAM steps visually hold the previous reading between recorded sample times; intervening values are not additional measurements. Rate bars remain independent directions rather than stacked totals; missing readings remain gaps. The clouds are clipped inside the closed membrane and selection outlines follow their animated centres.

Signal Atlas 0.10.0 combines the reviewer proposals in a new shared implicit density renderer. All six lobes contribute to one surface, with analytic normals, influence-weighted seam colours, interior samples, back/body/front occlusion and coupled orbital motion. Cached roots use analytic derivatives; bracketed fallback handles initial frames and large motion/phase changes. Efficient/Smooth use 1100/1800 samples per source rather than multiplying shells. The asymmetric membrane uses fewer filaments, boxed measured rails and glowing pinch nodes. Inspect buttons move to the header to recover drawing space. CPU matrix shading encodes measured 0–100% load; the core-history band is the interquartile range of known displayed cores, not a forecast. CPU/GPU charts offer labelled zero-based automatic ranges and fixed 0–100% modes. Source-checkout `check_field_surface.py` verifies convergence, finite normals, colour weights and merge/split density cases in the actual Qt JS engine.

Signal Atlas 0.11.0 adds direct GPU, sensor, disk and interface selectors to the overview. The thermal selector follows stable sensor identities across retained samples and exposes hardware-reported high/critical values as dashed references at the inspected sample; absent limits stay absent. Negative sensor readings and °C/°F plot minima are supported. Sensor selection is session-only and survives theme changes and Hold. GPU default remains NVML with no guessed limits. RAM/VRAM histories are distinct, with reported available RAM and derived free VRAM readouts; older recordings without available-RAM data show a dash. The live sampler records available RAM as an optional field. VRAM percentages derive from each selected device's retained used/total GiB values. Device rate units adapt to B/s, KiB/s or MiB/s.

`benchmark.py --theme atlas --atlas-quality 2 --backend native-software --live-seconds 240 --hold-seconds 30 --output performance/atlas-live-0.11.0.json` measures native live collection, history rollover and Hold. It reports field paint rate separately from whole-window swaps and measures steady memory after the history actually fills.

Full-history profiling led to a rendering optimization: retained per-core curves and their measured band are cached separately from animated incoming segments, and unchanged adjacent readings avoid unnecessary tween redraws. The core histogram follows Hover, Hold and replay selection. Motion remains enabled for changing readings and the schematic field.

The surface solver verifies cached root updates against the density field. For small surface movements it reuses the nearby analytic lighting gradient; interiors and larger changes recompute it. Numerical checks compare this lighting approximation against exact gradients. Animation labels describe frame-rate targets, not a hardware-independent guarantee.

Signal Atlas 0.12.0 adds expanded telemetry inspectors to all six overview panels. Use the ↗ control for an enlarged history, exact hover readings, retained-window statistics and source-specific explanations. Memory and I/O keep paired traces; thermal charts retain hardware-reported high/critical limits and your temperature unit. Tabs switch resources, clicking a chart holds its sample, and Escape closes the inspector. The decorative central field pauses while the inspector is open. Device selection remains in the overview.

Signal Atlas 0.13.0 extends the dense instrument treatment across the overview and thermal deck. Sample-intensity rails show one cell per retained reading (two rows for paired channels), with brightness relative to the chart scale and empty cells for unavailable readings. Hover links the rail to exact chart readings; clicking holds that sample. Compact mean/high captions, thermal statistics and frequency profiles, relative time rulers in expanded charts, measured mean guides and brighter transfer-bar caps add detail without synthetic data. Newest cells follow the shared arrival clock; Hold, motion Off and hidden windows retain the existing pause behavior.

Signal Atlas 0.14.0 adds measured depth contours behind memory, thermal, process and expanded utilization traces. Dashed contours are complete-window 5- and 15-sample rolling means, not extra sensor readings; unavailable samples break those guides. Paired RAM/VRAM and disk/network frequency profiles share bins and count scales, with one color per channel. Wide overview I/O panels add recent five-sample tables with linked timestamp hover/click and arrival-driven background bars. Smaller windows reclaim that space for the graphs. Cached timestamp positions avoid recomputing chart geometry per point and per depth layer. Existing Hold, quality and hidden-window pause behavior applies.

Signal Atlas 0.15.0 replaces the overview CPU tile grid with a measured core-history raster: up to 64 identity-aligned core rows across retained samples, a separate animated newest column and latest-load bars. Hover links timestamps; clicking holds the sample. The expanded processor panel retains individual CPU tiles. Complete 5/15-sample mean contours now form translucent depth ribbons, with gaps preserved. Shared arrival transitions use smoothstep easing, with exact numeric readouts and existing Off/Hold/hidden pauses.

Signal Atlas 0.15.1 refines the overview GPU board-power and fan-duty panels with calibrated segmented level columns, shared eased arrival motion, depth contours and explicit LIMIT/SCALE captions. Power uses the chart’s range and hardware-reported configured power limit when available. Fan duty remains 0–100%, not RPM. Known zero and unavailable readings are distinct; header help explains each instrument.

Signal Atlas 0.16.0 adds smooth shared timeline scrolling when a new live sample extends or rolls the retained window. Exact timestamps and readings remain unchanged; chart picking follows the animated time domain, and larger time rulers show its offset from the newest reading. Flat histories scroll too. Core-history curves and the CPU raster use clipped image transforms to retain their caches; sample strips follow the same arrival phase. Hold, replay, animation Off and hidden windows settle immediately to exact history geometry. Discontinuous sources snap rather than animate across unrelated windows.

The overview gives primary CPU/GPU readings stronger emphasis and offers a Thermal shortcut on wide windows. The grouped thermal deck names the actual sensor and selected GPU alongside its temperature, board-power and fan-duty instruments, so different components remain clear.

Signal Atlas 0.17.0 reallocates space to the overview charts and lower history instruments, enlarges primary readings and source selectors, and replaces repeated footer metrics with live/held state, retention duration and device context. Memory emphasizes separate RAM/VRAM capacities; temperature has a calibrated sensor column with reported high/critical marks, negative ranges and the selected C/F unit. Tight windows retain compact layouts. The shared surface solver now reuses density/gradient evaluations at verified cached roots, keeping particle counts and existing residual bounds while reducing redundant field work.

Signal Atlas 0.18.0 caches chart grids and value-axis labels separately from moving traces. Scroll/arrival animation leaves these backdrops intact; changes to layout, scale or styling repaint them. The default remains software rendering. `--renderer auto` uses the platform renderer (tested as OpenGL on this host); its memory and frame-rate tradeoff is measured separately rather than changing the default automatically.

Signal Atlas 0.19.0 gives the core-history panel layered blue/cyan percentile ribbons (10–90% and 25–75%), a dashed displayed-core median and a brighter host mean. All contours derive from known displayed-core readings at each timestamp; missing timestamps break the bands. The newest ribbon segment uses the shared eased arrival clock, while retained ribbons remain cached and scroll through transforms. Individual core traces and exact hover readings remain available.

Overview disk and network plots now pair the transfer bars with thin same-color rate traces, preserving actual timestamps, separate directions and unknown gaps.

Signal Atlas 0.20.0 refines the schematic central field at unchanged particle counts: more samples fill its interior, coherent directional shear replaces purely rigid surface motion, closer coupled orbits spend more time merging, and a wider shared-color seam softens the boundary. Lower-opacity body shading reveals internal depth while retaining back/front occlusion. Stronger asymmetric ribbon twist and perspective separate front and back filaments. This field remains decorative; charts and numerical readings remain measured telemetry.

Signal Atlas 0.20.1 varies cloud separation and lobe proportions through the motion cycle, producing more stretching and contraction at unchanged particle counts. Filaments are sampled once per frame and split at camera-depth crossings, so back segments render behind the clouds and front segments over them. Moving light packets follow the same depth classification. The animated field remains schematic rather than traced CPU/GPU traffic.

Signal Atlas 0.20.2 clips translucent ribbon surface patches at camera-depth crossings, matching the existing filament and light-packet depth order. Shared samples are reused for back/front passes at unchanged particle and filament counts. The benchmark runner explicitly destroys its QML tree before application teardown and logs shutdown stages so a terminated process can be distinguished from a completed measurement.

Signal Atlas 0.20.3 adds bounded camera-distance size and brightness cues to the central particles and gently varies interior radial positions with the shared flow. Particle satellites scale with their parent sample, helping the cloud read as a volume as it turns. No particles, filaments or extra draw layers are added; fixed counts, shared surface constraints and pause behavior remain in place.

Signal Atlas 0.20.4 adds a faint surface weave between nearby cloud particles. Neighbor links are cached when quality changes, stay on the same source lobe, and exclude interior samples. Back threads render behind the shaded body; front threads follow surface visibility and shared cyan/magenta influence. Long links are omitted as folds stretch or split. Particle and filament counts are unchanged. The added weave is decorative, like the rest of the central field.

Signal Atlas 0.21.0 refines thermal, GPU board-power and GPU fan instruments with calibrated range strips: a thin band marks the retained measured range, a diamond marks its mean, and an eased bright marker follows the current sample. Hover explains the marks. Only hardware-reported sensor high/critical or GPU power limits receive limit marks; these are separate from configured alerts. Known zero and unavailable readings remain distinct, including Fahrenheit/negative sensor scales and held snapshots. Power uses fine comb traces and fan duty uses stepped histories. The expanded deck gives each instrument more room and names its device. Range strips reuse the existing arrival clock with static scene items. The cloud weave uses a flat typed neighbor index buffer to reduce per-frame lookups at unchanged link and particle counts.

Signal Atlas 0.21.1 moves central-field Canvas rasterization to Qt's worker rendering strategy, allowing it to run alongside UI/chart updates. Geometry calculations remain unchanged on the QML thread. Particle counts, interior allocation, surface weave, ribbon layers, lighting and solver tolerances remain unchanged. Fixed-phase checks compare both projected buffers and rendered field pixels against 0.21.0. Optional stage counters and a fixed-fixture profiler separate command preparation from deferred rasterization; live full-history results are documented in performance/PERFORMANCE.md in the source workspace.

Signal Atlas 0.22.0 replaces expanded stacked I/O histories with separate read/write and receive/send instruments on shared zero-based per-device scales. Each direction has an eased calibrated strip, retained range/mean marks, fine comb samples, complete-window 5/15-sample guides, a frequency profile, sample rail and exact hover/hold inspection. Device identity, first/reset/missing gaps and true zero remain distinct. Guide buttons explain rate units, link state, active time and separate filesystem capacity; the same range language extends to resource inspectors. Small fractional scales retain precision, and measured endpoints have a brighter center without another animation timer. The central field retains its threaded rendering, density and geometry.

Signal Atlas 0.23.0 refines memory and workload instruments. RAM/VRAM have separate eased used and available/free tracks, with explicit capacity tooltips and unknown states. Overview memory histories gain low-opacity depth fills. Selected CPU and RSS histories use boxed calibrated instruments, host comparisons on the same scale, paired frequency profiles and linked sample strips; the workload matrix gives their graphs more room. CPU/RSS row bars use the shared arrival clock and reset their previous value on identity changes, retaining exact numeric readouts and gaps. RSS proportions describe physical RAM and can include shared pages; GPU process memory is not incorrectly normalized to the selected GPU. Cloud geometry, density and threaded rendering are unchanged.

Expanded workload panels and resource popups retain the shared animation clock after reparenting. Hold and disabled motion settle to the exact reading. Row bars reset for workload-view or PID/start identity changes; unchanged readings do not repeat a completed transition.

Signal Atlas 0.24.0 refines expanded signal histories with larger measured readouts, zero-based AUTO/100% ranges, calibrated strips, denser traces, sample rails and summaries. The thermal deck uses three stable boxed instrument delegates rather than rebuilding them on every sample; vertical calibrated meters and distances to reported sensor/power limits add context. Temperature differences use the selected C/F unit correctly; missing limits remain unavailable, and fan duty is distinguished from cooling capacity. Expanded timeline content retains its arrival clock. Range/guide controls and the timeline scrubber own their keyboard input without also triggering Hold/step shortcuts. Central-field geometry, density and threaded rasterization are unchanged.

## 0.26.0 · diagnostic trust and compact controls

- A first process reading has no counter baseline and now stays unknown through rows, families, alerts and saved windows. Frozen renderer retries omit the executable from application arguments.
- Every bundled theme has the same always-visible sample-age/stale indicator, Hold/Resume and diagnostics access. Staleness is based on the successful scan's age (including collection duration), with a limit of three expected sampling intervals. Held/replayed labels refer to selected sample time. Freshness ticks use a separate signal and do not rebuild retained telemetry histories.
- The shared scrollable diagnostics drawer exposes per-device I/O, workload view/sort/search, GPU capability limits, observer cost with explicit CPU scale, and Linux pressure data. Missing pressure sources remain unavailable.
- Pressure data includes PSI `some avg10` for CPU, memory and I/O, runnable/blocked counts, iowait/steal fractions and reset-aware swap rates. Summaries are labeled inferences rather than diagnoses.
- Trigger evidence retains up to 12 local files, 2 MiB per file, and at most 40 samples including the trigger. It reduces retained processes/families to 5 each and members to 8 per family. Multiple rules on one sample share a capture. This is pre-trigger context, not an automatic post-trigger recording. Missing/expired evidence fails gracefully.
- Recordings written by this build use format version 2 to allow unknown process CPU and root capacity. It also reads version 1 recordings. Older Observatory versions cannot open version 2 recordings.
- Process Orbit keeps the existing rotation, twist, filament geometry, sweeps and panel animations. CPU strengthens cyan accents; measured family CPU controls amber marker size and localized rim emphasis. Sweeps are explicitly decorative. Missing GPU sources no longer paint Atlas's idle GPU cloud or Meridian's idle heat accent. Isobar software mode draws sample-driven measured core traces.

Validation commands:

```bash
python -m unittest discover -s tests
QT_QPA_PLATFORM=wayland python tools/check_diagnostics_ui.py /tmp/observatory-diagnostics
QT_QPA_PLATFORM=offscreen python main.py --theme isobar --renderer software --window-size 760x600 --no-preferences --smoke
```

A Wayland/OpenGL run at 1440×1040 in Smooth mode filled all 120 samples with live telemetry, then averaged 5.66% of one CPU core over 35 seconds (5-second windows 5.2–6.4%). This was a short regression check on the reference desktop, not a long-duration performance guarantee. Window swap count includes other telemetry repaints and is not a field-animation FPS measurement.

An independent 25-second counter check measured 58.8 ring updates/s on Wayland/OpenGL with the existing 17 ms Smooth timer. No animation cadence was reduced. Clearing alert history also removes managed evidence files.

CI also injects a renderer failure only in smoke mode (`OBSERVATORY_TEST_RENDERER_RETRY=1`) and checks that the frozen AppImage re-executes successfully with software rendering. The injected test does not claim to reproduce a real driver failure.
