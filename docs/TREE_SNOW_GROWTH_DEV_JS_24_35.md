# DEV-JS-24.35 — continued tree snow growth

This pass corrects the near-stalled tree snow in 24.34 and removes native hover helper text. Original fir/maple geometry, textures, ground-snow algorithms, shelter history and actor movement are preserved. Earlier executable folders remain intact.

## Causes and adaptations

The Hinks/Museth-inspired implementation already used a dynamic union field; it was incorrect to imply that it had no snow-on-snow support at all. Three restrictions defeated that support in practice: reconstruction demanded original wood directly below each vertex; the contact circle required its entire rim to be buried; and four failed attempts retired a candidate site. Deposits smaller than a field cell also made very little visible progress.

Reconstruction now retains the connected field's support anchors, including overhangs. Packages start at a resolvable size and adapt with existing snow depth. A buried center plus at least four of twelve rim contacts admits bounded cohesive overhangs. Successful deposits reset their rejection count, and failed sites have a larger retry allowance. These contact choices are explicit game-scale adaptations, not a claim of a complete reproduction of the paper's physical model.

Fearing's missing neighbours were treated as an immediate 0.2-world-unit drop, draining narrow supports. Isolated needle samples also lacked enough neighbours to make visible triangles. A diameter-related edge retention limit now replaces that artificial drop. Two grid cells of snow-only apron allow transferred deposits to form a connected surface. Apron cells have zero direct snowfall exposure; alpha gaps in the original foliage do not become rectangular snow-catching cards. Ground canopy shelter is unchanged.

Rounded extraction is compacted on a two-cell spatial grid before smoothing, eliminating redundant tetrahedral subdivisions. Solver mass remains separate from presentation. The rendered-depth integral is a visibility/growth diagnostic over upward-facing triangles, not an exact enclosed-volume measurement. Snow methods still share incident inches and have separate retained-volume curves. Existing 18-inch tree calibration limit remains; this is not an unlimited-depth simulation.

## Hover help

Removed combat/environment, Workshop stage, model-gallery and timeline hover helper text. Visible labels and controls remain. Workshop selection now reads its stored model label rather than repurposing tooltip text as data.

## Validation

All ten variants passed increasing rendered-depth-integral checks at 1, 3, 6, 12 and 18 inches. From 3 to 12 inches, Fearing's metric increased 2.77–3.42 times; Hinks/Museth's increased 3.66–5.35 times. These are presentation diagnostics, not exact enclosed volumes. Input/retained/shed mass checks passed. Narrow-branch visible height increased through successive deposits after compaction.

Matched camera images at 1, 3 and 12 inches were inspected on a fir and bare maple. Fearing has broad connected coverage; Hinks/Museth has uneven rounded mounds. Full visual acceptance remains with the user.

Live mixed forest: all 40 records, 10 firs/all 5 variants, both methods, clear, seasonal rebind, winter shelter and accumulated-history preservation passed. Sustained 300% snowfall added 0.30024 inches in approximately 10 seconds. Worker shutdown reached zero active workers.

Ground baseline rate, coverage, shelter history, 4,200 persistent tracks, refill, water history, melt and clear passed. Smooth movement passed 64 distinct deterministic routes, endpoints, obstacle sweep and bounds. Workshop layout/save/field checks passed, including label-based selection and empty gallery/stage tooltips. Combat hover-help check passed.

RTX 3070 at 1280x720, median whole-frame timings:

| Camera size | Tree snow hidden | Fearing | Hinks/Museth |
|---|---:|---:|---:|
| 30 | 39.488 ms | 41.506 ms | 41.103 ms |
| 80 | 41.018 ms | 43.724 ms | 42.934 ms |

First uncached depth command: 227.571 ms. First method switch: 94.932 ms. Close-up integration timings: about 8.7–9.0 ms. These are whole-frame/local machine measurements, not isolated GPU timings or universal performance guarantees.

The exported 24.35 executable passed ordinary baseline startup, gauge, both selectors and two scene transitions; workers started 2, stopped 2, active 0. Package audit against 24.34 found no removed resources and 119 protected resources byte-identical, including ground/shelter/movement code and original tree asset references. Changed resources are tree-snow meshes/calibrations, hover-help controls, tests and build metadata.

Review executable: C:/Users/james/Tools/GodotJS-development/dist-24.35/AdventureParty.exe. Previous builds preserved; local checkpoint only, no push. Logs and comparison images: .local/tree-growth-*.

Reproduce with scripts/build-object-snow.mjs into a staging folder for OBJECT_SNOW_KIND=maple and fir; run scripts/test-tree-snow-assets.mjs against that folder; bake with object_snow_bake.gd, then copy only validated object-snow resources. Use scripts/run-godot.mjs for native fixtures and scripts/audit-tree-snow-package.mjs for exported-package comparison.


## User review — December 4, 2026

James approved the result and chose Fearing for current use. Retain Hinks/Museth as an alternative; Fearing is already the default. Follow-up QA: correct bright nighttime blood splatter and add environmentally lit particles for running through snow. Recorded in USER_FOLLOW_UPS.md; these effects are not implemented in 24.35.
