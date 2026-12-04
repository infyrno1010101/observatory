# Attractor · Lightfold

The owner rejected Attractor's original panel grid and wireframe cube, then explicitly chose **sleek and cinematic — bold shapes, dramatic lighting, minimal chrome**. Codex, Claude and OpenCode converged on Lightfold: one contiguous folded optical ribbon, two offset curls, a dark open cleft and fine luminous edges. This replaces the original phase-chart hero rather than rounding its panels.

## Composition and motion

An edge-free near-black field, restrained opal/ice/periwinkle, a modest wordmark, large floating measurements and one thin history undertow. Lower instruments use open rows and a light comb, with no card fills. Shared freshness, Hold, Diagnostics, workloads, theme switching and Settings remain reachable. At 760×600 the hero is 300px tall, the main value 36px and lower instruments scroll; targets are at least 32px and labels at least 11px.

A 64-strip ribbon and four edge/glow passes, each 96 steps, total 6,528 segments. Fixed bounded precession (±0.11 rad yaw) keeps the cleft visible. White light sweeps and the slow material drift depend only on time and continue at idle. No shape represents a core, workload, causal relationship or measured trajectory.

The GPU vertex shader creates the folded surface from one static grid mesh; the fragment shader only feathers line geometry with premultiplied alpha. No full-screen bloom, raymarch, per-frame Python or Canvas. Software draws a cached static counterpart using the same projection constants. Camera and extreme RAM-envelope bounds are tested. Smooth uses the existing 17ms clock; Efficient 50ms. Off, Hold, replay, stale data, overlays/popups, hidden/minimized windows and an off-viewport hero stop decorative motion. Changing the selected snapshot changes shading once, without easing or restarting a clock.

## Honest measured accents

- CPU utilization adds ice luminance above a visible decorative base.
- RAM occupancy changes the schematic envelope width within ±12%; unknown RAM uses neutral width.
- The selected GPU's utilization adds periwinkle rim light.
- CPU PSI `some avg10` at or above 10% adds a small amber edge, alongside the numeric PSI value.

Missing inputs display dashes and skip the corresponding measured accent. They are never presented as measured zero. Base shape, precession and white sweeps are decorative. The caption **Schematic light · measured readings** explains these mappings on hover, click or Enter in a focusable 32px control.

## Precision and investigation

**Precision** (Alt+P) replaces the sculpture without changing selected sample or workload. Alt+1–4 selects/focuses CPU, memory, single-device I/O or GPU in either view. The shared history film and keyboard slider are the primary exact snapshot controls. Precision preserves raw axes, optional√ detail, gap-aware measured coordinates, retained-window I/O range, disk/GPU identities, eight-pixel nearest-point picking and descriptive thresholds. Missing either coordinate breaks a segment; PSI is never replaced with iowait.

CPU and memory utilization are plotted against their PSI `some avg10`; one explicitly selected disk's read+write MiB/s against I/O PSI; one GPU's utilization against VRAM occupancy (not pressure). PSI is approximately a ten-second exponential average whereas activity is an interval reading, so loops can reflect averaging lag. Hold/replay cursor changes reuse the bounded 120×12 data texture; no silent disk switching or device-mapper/physical aggregation.

The selected-snapshot core comb excludes unknowns and prints known/total, mean and max. Workloads use PID plus start time and preserve family/member inspection and CPU/RSS/GPU-memory histories. Diagnostics and bounded alert evidence remain shared with other themes.

## Validation budget

The previous installed 0.27.0 look measured 6.76% of one CPU core and 58.74 animation updates/sec over 10 uninterrupted minutes after 120 live samples; peaks 11.00% over 1 second, 8.71% over 5 seconds, 7.22% over 30 seconds. Those are baseline measurements of the previous look, not Lightfold performance claims. Native idle/busy/unknown-GPU/compact/Precision previews and new full-history measurements are required for this revision. Near 60fps and ≤8% sustained CPU remain measured goals, with means and peaks reported separately.
