# Observatory

A native Linux system monitor with animated GPU visualizations, live telemetry, eight complete themes, process inspection, alerts, and session replay.

Built with Python, PySide6 / Qt Quick, and psutil. NVIDIA telemetry uses NVML when available.

Developed with AI assistance, including Codex implementation work and Claude and OpenCode theme design briefs. The repository is labeled `ai-assisted` to make that involvement explicit.

Latest preview: [0.31.2-preview.4 — Event Horizon Stars and Wayland fixes](https://github.com/infyrno1010101/observatory/releases/tag/v0.31.2-preview.4). The [stable release remains 0.28.0](https://github.com/infyrno1010101/observatory/releases/tag/v0.28.0).

## Animated theme gallery

These looping previews use synthetic CPU, GPU, memory, and workload readings. Select a theme from the dropdown or launch it with the corresponding command.

### Event Horizon

![Event Horizon Stars animated preview](docs/media/event-horizon.gif)

A black-hole theme designed with Claude and OpenCode. In **Stars**, up to32 real processes or ancestry families slowly spiral toward a lensed accretion disk. Color shows the selected CPU/RSS/reported GPU-memory reading on a fixed scale; core area shows relative known RSS within the matching directory. Readable caps preserve small stars, a hollow glyph marks unknown RSS, and exact readings remain in the name rail and inspector. The orbit is schematic: workloads fade back to the outside without implying termination.

```bash
python main.py --theme event-horizon --view processes
```

Hover or select a star to pin it for inspection. **Tracks** retains the original numbered workload view; Alt+S switches views. Hold freezes the current layout; timeline inspection and replay use repeatable sample positions. GPU geometry keeps per-frame animation off Python; a static software fallback preserves selection and unavailable readings. [Design and collaboration notes](themes/event-horizon/DESIGN.md). Available in the [0.31.2-preview.4 prerelease](https://github.com/infyrno1010101/observatory/releases/tag/v0.31.2-preview.4).

Cool slate-indigo dust adds depth behind the scene without adding fake process markers. The atmosphere is a cached static texture, with quiet areas behind names and charts. Toggle **Atmospheric background** in **How to read** for the plain view; this choice lasts until the theme is reloaded. [Asset and rendering notes](themes/event-horizon/ASSETS.md).

### Attractor · Workload currents

![Attractor workload currents animated preview](docs/media/attractor.gif)

Each luminous curve represents a named process or ancestry family. Its color and thickness show the selected CPU, resident-memory, or reported GPU-memory reading on a fixed, labeled scale. Click a curve or name to inspect its exact PID/start-time identity and measured history. Switch grouping, filter by name or PID, and use Hold or replay to inspect an earlier sample.

```bash
python main.py --theme attractor
```

CPU is a percentage of the whole machine; RSS may include shared pages. GPU memory is reported across devices, with `≥` marking partial family readings. Gray dashed curves mean unknown, while measured zero stays blue. Sweeping highlights emphasize nonzero readings at a fixed speed; they do not depict data transfers. **System phases** (Alt+P) opens the existing measured phase portraits. [Design and measurement semantics](themes/attractor/DESIGN.md).

Included in the 0.31.2-preview.4 prerelease. The stable v0.28.0 release retains the earlier Lightfold design.

### Process Orbit

A twisting filament ring with sweeping white, cyan, and amber highlights, live instrument rails, and animated workload charts.

![Process Orbit animated theme preview](docs/media/process-orbit.gif)

```bash
python main.py --theme process-orbit
```

### Isobar · Claude

Telemetry cartography with measured per-core terrain, bone and vermilion contours, a RAM waterline, and workload strata. Designed from an independent Claude brief.

![Isobar animated theme preview](docs/media/isobar.gif)

```bash
python main.py --theme isobar
```

### Meridian · OpenCode

A refractive prism with sweeping facet light, GPU heat shimmer, and a magenta RAM floor. Compact windows turn the prism into a horizontal blade. Designed from an independent OpenCode brief.

![Meridian animated theme preview](docs/media/meridian.gif)

```bash
python main.py --theme meridian
```

### Signal Atlas

A dense telemetry console with a deforming particle field, linked history charts, core-load instruments, and dedicated resource views.

![Signal Atlas animated theme preview](docs/media/atlas.gif)

```bash
python main.py --theme atlas
```

### Obsidian Signal

The default command-center layout with CPU, GPU, memory, storage, network, and workload instruments.

![Obsidian Signal animated theme preview](docs/media/modern.gif)

```bash
python main.py --theme modern
```

### Receiver

An analog instrument panel with tuner-style controls, damped needles, memory displays, and a stereo-console layout.

![Receiver animated theme preview](docs/media/receiver.gif)

```bash
python main.py --theme receiver
```

## Run

For a standalone x86_64 Linux AppImage (Python and Qt included), use the [latest release](https://github.com/infyrno1010101/observatory/releases/latest) and [AppImage instructions](INSTALL.md#standalone-appimage-x86_64). A Python source package is also available.

Requires Linux, Python 3.11 or newer, and the packages in `requirements.txt`. The pinned dependencies were tested with Python 3.14.

```bash
git clone git@github.com:infyrno1010101/observatory.git
cd observatory
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python main.py
```

For a user-local desktop launcher, run the installer with the interpreter that has the dependencies installed.

```bash
python install.py --python "$(command -v python)"
```

The desktop supports Wayland and windows down to 760×600. Qt selects the graphics backend automatically. On Wayland, automatic rendering uses Qt’s basic render loop to avoid cross-thread rendering waits and high-refresh control-animation bursts; shaders still run on the GPU. An explicit `QSG_RENDER_LOOP` environment override is respected. GPU-capable themes activate their shaders when supported. `--renderer software` uses the software scene graph. Isobar and Meridian display static geometry in software mode. Attractor preserves its measured path with a static software fallback.

See [installation and update instructions](INSTALL.md).

## Diagnostic controls (0.26.0)

Every theme has always-visible sample freshness, Hold/Resume, and a scrollable **Diagnostics** panel, including at 760×600. Diagnostics brings Linux pressure readings, per-device storage/network readings, GPU availability, observer overhead, and workload search/sorting to every theme. A stale live source pauses decorative motion; Hold and Replay identify the selected sample.

Alerts retain bounded local trigger evidence that can be reopened from the event history. Clearing alert history removes these evidence files. Captures keep at most 40 samples with reduced workload lists, up to 12 files of 2 MiB each. First process CPU readings remain unknown until a valid counter delta exists. New recordings use format version 2; old version 1 recordings still open, while older Observatory builds cannot read the new format.

These improvements are included in the latest release. Branch builds validate candidates; version tags stage new draft releases without replacing published assets.

## Live telemetry and investigation

- CPU utilization, logical cores, physical RAM, temperatures, disk activity, filesystem capacity, and network rates.
- NVIDIA GPU utilization, VRAM, temperature, board power, fan duty, and reported process memory.
- Process-family grouping, filtering, sorting, individual-process details, and selected-workload history.
- A bounded 120-sample history with Hold, scrubbing, save, and replay.
- Configurable alerts, desktop notifications, optional sound, tray behavior, and login startup.
- A terminal companion using the same monitoring backend.

```bash
python main.py --terminal
python main.py --capture /tmp/session.obs.json --seconds 30
python main.py --replay /tmp/session.obs.json
python main.py --theme-list
```

CPU percentages use whole-machine capacity. Process RSS can include shared pages. Process families follow observed ancestry and session boundaries. Missing or unsupported readings display as unavailable. The ring and prism are labeled schematics. Isobar's terrain uses measured core history.

## Controls

| Control | Action |
|---|---|
| Space | Hold/resume live history or play/pause replay |
| Left / Right | Step through retained samples |
| Ctrl+S | Save the visible history window |
| Ctrl+F | Focus workload search |
| Ctrl+, | Open Settings |
| Theme dropdown | Switch themes during live monitoring or replay |
| Alt+P (Attractor) | Switch workload currents / system phases |
| Alt+1–4 (Attractor) | Select a resource |

Motion pauses in Hold, replay, and hidden or minimized windows. Smooth GPU visualizations target approximately 60 fps on supported hardware. Frame rate and CPU use depend on the renderer, window size, device, and workload. Process Orbit, Isobar, Meridian, Attractor, and Event Horizon wait 1.5 seconds between telemetry scans.

## Themes and packages

Themes can replace layouts, instruments, typography, and animation. The original Isobar and Meridian briefs are included in their theme directories.

See the [theme reference](THEMES.md) and [theme authoring guide](THEME-AUTHORING.md). Custom QML themes execute application code, so install packages from authors you trust.

## Development

```bash
python -m unittest discover -s tests
QT_QPA_PLATFORM=offscreen python main.py --theme process-orbit --renderer software --window-size 760x600 --smoke
```

GPU shader source and compiled `.qsb` files are included. Rebuild changed shaders with Qt's `qsb` tool. Historical implementation notes are in [the development log](docs/DEVELOPMENT.md).

To capture a fresh gallery sequence with synthetic telemetry, run this in a desktop session.

```bash
python tools/capture_gallery.py process-orbit /tmp/orbit-gallery-frames
```

Convert the captured PNG sequence into an animated GIF using FFmpeg with palette generation.
