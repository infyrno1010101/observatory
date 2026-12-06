# Attractor · Workload currents — local preview

The centerpiece is a workload view, rather than a decorative object. Each ribbon identifies one real process or current ancestry family from the existing directory. Names, PID, rank and selected resource readings remain visible. Click a ribbon or name, or focus a name and press Enter, to open that exact workload’s inspector and CPU/RSS/GPU-memory history. Stable keys include kind, PID and process start time; a different family root is intentionally a new ancestry group.

## Reading and navigation

CPU (whole-machine capacity), resident memory (MiB RSS) and reported GPU memory (MiB across devices) each use fixed labeled absolute scales. Color and width increase with the selected reading. Above-scale readings saturate visually but retain their exact numeric value. CPU includes a logical-CPU capacity reference. Family Σ RSS may double-count shared pages. Partial family GPU memory displays ≥ and gaps; unknown is gray and dashed, measured zero is blue. Color never substitutes for the numeric value or thickness.

The view contains up to 12 matching directory records, rather than every OS process. At narrow widths it pages six at a time. Processes, families, reported GPU processes and selected family members reuse existing grouping, sorting and filtering. A selected matching workload is pinned if it falls below rank 12; its actual rank is shown. Lanes stay attached to identities during rank changes. New-to-view labels describe entry into this bounded view, not process birth or exit. An empty filter result shows no invented ribbons.

## Motion and rendering

The curved paths are layout, not measured trajectories or communication links. Fixed-speed traveling highlights emphasize nonzero measured readings; speed does not encode throughput. Geometry remains stable for reliable picking. A rolled cross-section, shaded face, offset shadow, luminous edges and a soft local halo give each path depth. Sweep brightness and halo intensity increase with the selected resource heat; speed stays fixed. Resource color remains visible through the highlight, and selection adds a fine white edge. Names and exact readings stay in separate, high-contrast text columns outside the effect.

A static grid drives a bounded GPU vertex/fragment shader: 12 lanes × seven passes × 64 segments. One 12×3 data texture changes only on telemetry, selection or directory publication. No per-frame Python, texture regeneration, Canvas or full-screen effects. The software fallback paints a cached static counterpart with the same centerline and hit testing. Smooth retains the existing 17ms clock; Efficient uses 50ms. Off, Hold, replay, stale data, hidden/minimized windows, overlays and an off-screen hero stop motion. All-zero/unknown views also stop the clock.

## Existing diagnostics

System phases (Alt+P) preserve the original measured phase portraits, raw axes, gap-aware I/O/PSI data and retained-window device ranges. Alt+1–4 selects a resource while that view is open. Shared Diagnostics, freshness, timeline, theme dropdown, Hold/resume, alert evidence and the process inspector remain available. Minimum window size is 760×600 with scrolling and targets of at least 32px.

This is an owner-review preview. Performance must be measured with live telemetry and a full retained history; measurements from the earlier Lightfold implementation do not describe this renderer.

History hover picking searches ordered sample positions rather than scanning the retained window on every mouse move. Nearest-sample behavior, earliest ties and missing-reading gaps are preserved. This changes lookup work only; the 17ms Smooth clock and chart rendering remain unchanged.
