# ISOBAR: Telemetry Cartography

**Identity:** Your machine is shown as a surveyed landscape. Per-core load history becomes a mountain range drawn in contour lines and seen at a low oblique angle, like a terrain instrument on an orbital survey ship. It has no ring, no tiles and no glow-soup. It reads as ink-and-bone linework on a night-blue void, with one hot vermilion accent.

---

## Palette

| Role | Hex |
|---|---|
| Void (background) | `#070B14` |
| Deep slate (panels, fog) | `#0E1626` |
| Hairline grid | `#1E2A3E` |
| Minor contour | `#5A6478` |
| Major contour / primary text | `#E8DFC9` (bone) |
| CPU / peak accent | `#FF5A36` (vermilion) |
| GPU weather front | `#A48BFF` (ultraviolet) |
| Memory water body | `#2E5C7A` |
| Memory waterline | `#8FB8D0` |
| Warning | `#FFB03A` |
| Critical | `#FF2E63` |
| Secondary text | `#8A93A6` |

Cyan and amber are not used anywhere, which keeps it clearly separate from Process Orbit.

## Typography

- **Barlow Condensed SemiBold**, all caps, +12% tracking: labels and section heads at 11–13 px.
- **IBM Plex Mono**, tabular numerals: all values. Hero readouts are 34 px Light; secondary values are 14 px.
- **Newsreader Italic** at 18 px, used only for the wordmark "Isobar" and the replay timestamp, for a cartographer's-plate feel.
- Ship these fonts bundled. Fallbacks are DejaVu Sans Condensed and DejaVu Sans Mono.

## Layout (1440×1040 reference)

- **Header ribbon (0–52 px):** wordmark on the left. A centered "survey line" shows LIVE / HOLD / REPLAY as a bone pill; REPLAY also shows its timestamp. The theme dropdown and Hold button sit on the right. A thin hairline sits below.
- **Terrain field (52–660 px, full width):** the hero, with no frame and edges that fade into fog.
  - The left 220 px overlays three stacked readouts on the void: CPU %, GPU %, MEM %, each with a 1 px colored tick.
  - The right 180 px overlays a GPU dossier: temperature, power (W) and fan %, each as a value with a tiny vertical gauge.
- **Profile ledger (676–900 px):** three horizontal "cross-section" charts stacked edge to edge, 72 px each. They share one time axis aligned with the terrain's depth axis.
- **Strata column + families (916–1024 px):** a horizontal geological core sample (process families) runs across the width, with labels beneath.

## Hero: The Load Range

**Geometry**
- A 256×128 grid mesh. The vertex shader samples a float data texture of cores × 120 samples, and samples are interpolated linearly.
- Rows are cores, running left to right across the ground. Depth is time: the oldest sample sits at the horizon and the newest at the foreground lip.
- Height equals that core's utilization at that moment. Every peak is a real measurement.

**Shading**
- The fragment shader draws isolines with `fract(h*10)` plus `fwidth` antialiasing.
- Minor lines every 10% are drawn in `#5A6478`. Major lines every 50% are drawn in bone.
- Any surface above 90% fills with a vermilion wash.
- Slope-based Lambert shading is kept very subtle, 6% luminance, so the linework stays dominant.
- Distance fog toward `#0E1626` gives depth.

**Motion (live)**
- The range glides toward the viewer continuously. A uniform `scrollPhase` interpolates between sample arrivals, so terrain advances smoothly at 60 fps rather than jumping once per second.
- The newest row rises out of the foreground lip as a bright bone "cutting edge" line.

**CPU control**
- Total CPU sets the brightness of the cutting-edge line.
- The camera sits fixed at a 14° tilt. CPU never moves the camera, which keeps the view legible.

**GPU control: the weather front**
- GPU % drives a translucent ultraviolet aurora band that hovers above the terrain as a vertical curtain, computed in a full-screen fragment pass.
- Band height is proportional to GPU %, its history drawn across depth like a ridge in the sky.
- Curtain shimmer comes from 2D noise. Its speed is mapped from GPU power, clamped to 0.2–1.0, so it stays calm and never strobes.

**Memory control: the water table**
- A flat plane floods the valleys at height equal to memory %. It is drawn in `#2E5C7A` at 55% alpha, with a crisp `#8FB8D0` waterline where it meets the contours.
- When memory is high, cores with low load visibly "drown."
- Fan % adds a fine ripple to the water normal, at most 0.4 px of distortion.

**GPU temperature**
- Temperature shifts the key-light hue across the terrain, from neutral bone below 60°C through warm to `#FFB03A` at 85°C or above.
- This is a lighting effect, not geometry.

**Honesty rule**
- Every animated quantity is either a measured value or interpolation between two measured samples.
- Noise only textures surfaces, such as shimmer and ripple. It never alters a height or level.

## Charts (Profile Ledger)

Each chart is a side elevation: a filled silhouette with a 1.5 px top edge.

- **CPU:** a bone silhouette, with vermilion where it exceeds 90%.
- **GPU:** an ultraviolet silhouette, with a power trace overlaid as a dotted bone line on its own right-hand scale (W).
- **Memory:**
  - drawn as water-level chart: a flat-topped blue fill with the waterline drawn in `#8FB8D0`;
  - GPU temperature is shown as tick marks above it.

All three charts share these conventions:
- Gridlines sit at 25, 50 and 75%.
- Labels appear at the left edge, and current values at the right edge in Plex Mono 14 px.
- The time axis runs right = now, matching the terrain foreground.

**Process families** appear as stratigraphic bands. Each family is a horizontal stratum, with width equal to its share of CPU and hatch density encoding memory. Labels sit beneath with a 1 px leader. The top 6 families are named; the rest merge into "sediment."

## Interaction

- **Hover the terrain:** a ray-picked survey pin, a vertical bone needle. It shows core #, timestamp and that core's exact %, plus memory and GPU at that sample.
- **Hover a ledger chart:** a vertical crosshair synchronized across all three charts and projected onto the terrain as a bone transect line.
- **Hold:** freezes the data texture and stops the render loop. The status pill turns bone and reads HOLD.
- **Replay:** uses the existing history. Dragging across the ledger scrubs time. The terrain re-renders a static frame with a transect marking the chosen sample, and the replay timestamp appears in Newsreader Italic.
- **Click a stratum:** highlights that family's member processes in a popover.
- **Theme dropdown:** unchanged.

## Motion Pausing and Performance

- Time uniforms advance only while the state is LIVE and the window is visible and active.
- On Hold, replay or minimize (QWindow visibility), stop calling `update()` so the GPU stays idle.
- The data texture uploads only on new samples, which cost a few kilobytes each.
- All interpolation, noise and contours run in shaders. CPU work per frame is a single uniform write.

## Small-Window Adaptation (760×600)

- The header shrinks to 40 px and the wordmark becomes "I∕".
- The terrain takes 40–380 px and the mesh drops to 128×64.
- The readouts collapse into one top-left line, `CPU 42 · GPU 67 · MEM 58`. The GPU dossier becomes a compact top-right line, `71°C 182W 44%`.
- The ledger keeps all three charts at 52 px each. GPU power hides until hover.
- The strata band becomes 28 px, with the top 3 families labeled and the rest shown on hover.
- Between 760 and 1440 px, all dimensions scale linearly. Text never drops below 11 px.
