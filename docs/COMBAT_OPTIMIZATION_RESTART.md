# Stable-baseline optimization review

R238C463: isolated winter branch-card shadow fix. Winter alpha cards use texture alpha in ground and depth shadows; decorative snow shells are excluded from both ground-shadow override paths. Summer/fall filled canopies, resolutions, animation timing and simulation are unchanged. 261/261 combat regressions passed. Actual WebGL shader fixture: opaque 4096 pixels, half-transparent 2048, transparent 0; no browser errors. Visual acceptance remains with James.

## Next targets (reviewed, not yet changed)

1. Actor Dispatch / Unit Shadows: combat-render-frame.js invokes each unit's actor function in both passes. drawSpriteFacing repeats directional-frame lookup and presentation setup. Consider a frame-local presentation record reused by shadow and body, preserving painter order and mutable animation isolation.
2. Pose selection: combat-workshop-unit.mjs calls the selector before its existing shared-rig cache. workshop-animation-runtime.mjs snapshots inventory and resolveAssignment validates authored clip assignments on every selection. Pre-resolve immutable combat assignments once at asset preparation; keep the editable Workshop resolver live. This is the smallest first optimization candidate. Test every fallback, equipment profile, death selection and reload before adoption.
3. Models Total: combat-webgl.mjs times offscreen model rendering plus nested flush/composite work. Existing batching, corpse images and shared idle poses already help. Measure unitSubmission, unitPasses, unitTargetPixels and target-pool churn before changing batching or image retention. Do not add an unbounded idle-image cache.
4. Unit Shadows: liveShadow samples poses before consulting cached geometry. Existing per-entity and standing-pose caches must remain valid across shared rigs, equipment, embedded arrows, death and camera changes. Reusing a rig merely by entity/frame can silently apply another unit's pose; do not implement that shortcut.

These categories overlap and cannot be added as independent costs. No speed gain is claimed from this source review. Keep future optimizations in separate commits and compare identical encounters with walking, firing, death, water and snow checks.

## R238C464: prepared combat assignments

Combat Workshop assets opt into resolving all known action-slot assignments once when the selector is created. Body/shadow/outline selection uses those prepared lists. The default resolver remains live for editable callers; unknown slots retain the original fallback. Per-entity equipment, death choice, animation time and shared rig state are unchanged. Reloading an asset creates new prepared lists.

Validation: 262/262 combat regressions passed. New parity coverage compares every action slot across living/dead actors, five weapon types, walking and held poses at multiple timestamps; checks invalid-assignment fallback, live edits and asset reload. Prepared selection performs zero clip validation reads during repeated movement selection. Isolated 50,000-selection measurements: live 27–33 ms, prepared 8.7–9.6 ms. This is selector-only evidence, not an overall FPS claim.

Pushed baseline: 9c3ba5d on codex/development-snapshot-nov22, verified on remote. Proton recovery folder updated with 17 changed files, SHA-256 checked, and full-history bundle verified; cloud sync unverified. R238C464 performance work is a separate local checkpoint.

## R238C470: tree image placement during panning

A production browser probe found unchanged full tree image keys despite changed unrounded screen bounds during subpixel panning. The retained key included the rounded/clipped framebuffer crop but omitted the exact tree center and scale. Those three values now join the tree key, so movement cannot reuse artwork rendered at a different position inside an identical crop. Stationary image reuse remains enabled. This establishes a source of small stick/snap motion; it does not prove the entire reported intermittent jump has been reproduced. Browser regression: scripts/check-combat-tree-pan-cache.cjs.
