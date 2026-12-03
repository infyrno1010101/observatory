# Design Brief: "Meridian"

**Name:** Meridian — a cinematic vertical-prism instrument.

**Concept:** One tall refractive monolith stands in a dark volumetric field. Telemetry is not tiled into cards; it is encoded as light traveling through and around a single coherent object. Process families become colored motes orbiting the prism's base. The whole window reads as one instrument, not a dashboard.

**Palette (hex):** Void `#05080F`, Deep `#0B1020`, Prism core `#EAF2FF`, Primary cyan `#4CE6FF`, GPU heat `#FFB04D`, Memory `#FF5FA2`, CPU violet `#8A7CFF`, OK green `#5DFFB3`, Muted `#56657F`, Text `#DCE6F5`, Dim `#7A8AA6`.

**Typography:** Headers "Space Grotesk" 600; numeric telemetry "JetBrains Mono" 500 tabular-nums; labels "Inter" 400 small-caps. Monospaced digits keep readouts stable.

**Layout (1440×1040):** 48px top bar (title left; theme dropdown + Hold/Replay right). Central prism column 320px wide, centered, y=48→968. Left rail 260px (big CPU %, 24 per-core micro-bars stacked vertically, process-family list). Right rail 260px (GPU temp/power/fan, memory readout, history scrubber when held). Bottom oscilloscope 72px full-width. Rails are translucent glass (rgba 12,16,32,0.45) with a 1px cyan edge — no solid cards.

**Hero (prism):** An 8-facet extruded column, slightly tapered (wider at base), rendered by one vertex+fragment shader on a single mesh at ~60fps with low CPU (time uniform + four scalars). Motion: a sine wave travels upward along the column (0.35 Hz), outward normal displacement amplitude = CPU% × 14px (breathing). A second high-frequency ripple (9 Hz) on the "heat" facet, amplitude = GPU% × 6px (shimmer). Memory% raises a luminous floor plane at the base (height = mem% × column height) whose caustics refract into the prism. A virtual light orbits the column (18s period); specular streaks sweep facets. CPU drives front-facet luminance; GPU drives amber hot-facet glow plus shimmer; memory drives floor height plus caustic intensity. Process families render as ≤8 colored point sprites orbiting an ellipse at the base (radius = column half-width + 50), size ∝ per-family CPU, speed ∝ aggregate load. All motion is driven only by live scalars + time; it pauses when Hold/replay/minimized (time uniform frozen). No fake measurements.

**Charts:** Per-core micro-bars (left rail) height∝utilization, color cyan→amber by load, 2px width, 1px gap, 200ms smoothing. Oscilloscope (bottom) is a shader line with three traces (CPU/GPU/mem) over up to 120 timestamped samples, glow plus trail decay; on Hold it becomes scrubbable with a vertical cursor and historical overlay. Process list sorted by load, dot color = family hash, monospaced CPU%.

**Interaction:** Hover a facet → large readout of that metric. Click a process family → highlight its mote and bold its row. Hold freezes shader time and enables scrub; Replay animates the 120 samples; theme dropdown is a glass pill top-right. Minimizing pauses motion.

**Small-window (≤900×700):** Prism becomes a 110px-tall horizontal blade across the top (full width); rails collapse to a bottom tabbed sheet (CPU/GPU/Mem/Procs); oscilloscope 48px at bottom. Text scales to 0.85.

**Distinctness:** A central vertical refractive column — fundamentally unlike Process Orbit's tilted twisting ring and unlike any tiled card grid. Single-object encoding keeps it unmistakable.