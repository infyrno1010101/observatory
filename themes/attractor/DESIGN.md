# Attractor

Designed through proposal, critique and explicit agreement between Codex, Claude and OpenCode. Claude proposed the phase-space concept; OpenCode shaped the restrained optical instrument and corrected selection, scaling and rendering. Codex implemented it. Both review the implementation again.

Near-black optics, ice calibration, phosphor-lime signal, periwinkle GPU. One large chamber plots real activity against pressure with fixed oblique time depth; Flat 2D removes schematic depth. A glint travels along the measured trail without moving vertices. A history film, selected-snapshot core rug, and separate family ledger complete the instrument. No family/core affinity or pressure causation is implied.

## Coordinates

- CPU utilization versus CPU PSI `some avg10` (both percent).
- Physical RAM occupancy versus memory PSI `some avg10`.
- Read plus write MiB/s for one explicitly selected disk versus I/O PSI `some avg10`. Never sum device-mapper and physical disks. Deterministic sorted default; disappearing selected devices remain selected and show gaps. X maximum is a nice-rounded retained-window maximum; held/replay cursor movement cannot rescale it.
- One identity-aligned GPU's utilization versus VRAM occupancy. Occupancy, not pressure.

PSI is approximately a ten-second exponential average; activity is an interval reading. Loops can reflect averaging lag. Missing either coordinate breaks a segment; missing PSI is never replaced with iowait. Pressure ≥10% and activity ≥80% (I/O ≥80% of displayed range) are printed descriptive thresholds, not diagnoses. Raw coordinates remain visible. Explicit √ scale expands low loads with raw-value ticks.

## Interaction and cost

Mini scopes choose a plane. Shared history film and keyboard slider select a precise snapshot. Hero picking within eight pixels is a convenience, newest wins ties; hover previews timestamps without committing. Workloads use PID plus start time and shared family/member inspection. Core rug uses selected `cores`/`cpuIds`, excludes unknowns, and prints known/total, mean and max. Shared freshness, Diagnostics and bounded alert evidence remain accessible.

At most 120 samples ×4 planes. A 120×12 RGBA texture stores 16-bit coordinates/time and validity/connection flags. Every alpha byte is opaque to prevent premultiplication corrupting payload channels. It changes only with a retained window, disk or GPU selection; Hold/replay cursor changes reuse it. A 119×2 GPU mesh extrudes a feathered line strip. Shader glints run at 17ms Smooth or 50ms Efficient; no Python or Canvas per frame. Static Canvas fallback shares projection/gap data with picking. Scope/grid canvases repaint only on data, selection or geometry changes.

Motion stops in Off, Hold, replay, stale data, overlays, hidden/minimized windows, and when the chamber leaves the Flickable viewport. At 760×600 the hero comes first, lower sections scroll. Controls use at least 11px text and 32px targets. Reduced motion initially selects flat; users independently choose flat/depth and √ detail.

The approximately 8% of one CPU core and 60fps goals are measured budgets, not universal guarantees. No new collectors, family co-traces, 3D evidence pins, full-screen bloom or bundled fonts.
