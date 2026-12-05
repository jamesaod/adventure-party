# Body-silhouette reuse experiment - R238C498

Status: tested, NOT enabled in production. No runtime source, unit appearance, animation or antialiasing setting changed. No rollout to other units.

## Method

`scripts/check-combat-body-silhouette.cjs` intercepts one actual production Wood Elf Archer body submission in an isolated headless Chrome game. While its current pose is borrowed, it renders that same scene/camera/material state into a private body target. The reference rerenders the geometry with the existing white, double-sided silhouette material into a non-MSAA target. The candidate copies the body texture alpha with one fullscreen GPU draw. Both silhouettes feed the same 12-neighbour edge formula and half-pixel radius, with full occlusion coverage and matching opacity. The 128x128 aligned crop deliberately removes remapping and overlap difficulties: it is a best-case feasibility test, not a completed integrated renderer.

Readback verifies nonblank coverage and compares alpha for the silhouettes and resulting outline textures. CPU submission timings use 20 alternating batches of 50 renders for each silhouette path after initial renders. No GPU execution timing or full-frame FPS claim. Benchmark excludes retaining body targets until the outline pass, isolating batched units, crop/padding conversion and production occlusion-mask handling.

## Results

| Test | Geometry-mask draws | Alpha-copy draws | Reference CPU ms/pass | Copy CPU ms/pass | Differing outline pixels | Maximum alpha difference |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Production 2x MSAA body | 9 | 1 | 0.048 | 0.002 | 264 | 132/255 |
| Private no-MSAA control | 9 | 1 | 0.050 | 0.002 | 0 | 0 |

The production-AA case also had 90 differing silhouette pixels. The no-MSAA control matched both silhouette and outline alpha exactly. Production still uses its original 2x MSAA; the control modified only a private disposable test target.

## Decision and implications

Reject direct body-alpha substitution for now: it saves submission work in the isolated test but changes the existing outline. MSAA resolves multiple coverage samples into fractional body alpha; the current silhouette is rendered with a separate non-MSAA coverage decision. Those are not interchangeable. Matching in the no-MSAA control identifies this discrepancy in the tested dry pose, but does not establish parity in water, snow, transparency, other poses or mixed-unit batches.

Do not disable unit AA, change outline appearance, or claim the 0.046 ms isolated difference as a whole-game gain. A future attempt would need a separately preserved compatible coverage representation or an explicitly accepted outline appearance change, plus target lifetime, per-unit isolation and environmental clipping validation. The existing production animation/outline paths remain intact.

Raw results: `body-silhouette-reuse-r498.json`, `body-silhouette-reuse-control-r498.json`. Syntax, runtime graph and whitespace checks passed. Runtime graph remains `57a5937ff6e3e07515f7`.
