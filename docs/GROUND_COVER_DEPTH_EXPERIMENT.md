# Shared cover depth mask — main-game default

Enabled by default in the main game after user visual approval (2026-11-20):
http://127.0.0.1:8276/

The explicit `?coverRenderer=depth` switch remains supported.

Revert: http://127.0.0.1:8276/?coverRenderer=legacy.
The choice is read when the combat renderer is created. Reload deliberately;
no saved terrain, MOB, animation, or campaign data is migrated. Depth rendering is the default; legacy is the explicit fallback. Do not combine with Terrain Lab's sparse fast-ground setting for
an apples-to-apples dense-grass comparison.

## Implementation

The existing renderer uses independent model cameras and a painter queue, so
this is a shared **painter-depth silhouette mask**, not a wholesale conversion
to world-space hardware depth. During the actor queue, already-rendered canvas
and GPU composites write their alpha silhouette and foot-relative sort depth
to one RGBA8 screen-size target. The material reuses the original placement and
alpha/discard shader. No second model render and no extra GPU readback.

Ground grass/debris wait until actors are finished, then compare their retained
root sort depth against the mask. Corpse and spreading-crown depth adjustments
are included in the retained depth texture. Leaves keep their original early
pass. Invalid actor depth falls back to legacy ordering. The mask clears every
frame and resizes with the viewport. Setting `?coverRenderer=legacy` avoids mask creation/capture and restores the
original ordered submissions. Removing that parameter restores depth rendering.

Per-actor flushes preserve silhouette identity. Destination-dependent canvas
backdrop copies are not captured as solid actors. Particle-only tree composites
and burn glows do not write the mask. Foreground overlays stay after cover.

## Measurements and checks

- Full combat regressions including the focused mask test: 210/210 passed.
- `node scripts/test-combat-cover-depth.mjs`: default/legacy override, scope, resize,
  invalid-depth fallback, exception-safe render-target/material restoration.
- `scripts/check-combat-cover-depth.cjs`: headless Chrome at localhost 8276;
  requires PLAYWRIGHT_MODULE pointing to installed Playwright. Mixed opaque
  canvas/GPU actors, six rotations and zoom 0.8/1.3 matched the legacy output
  exactly across 840,000 compared pixels; no browser/shader errors.
- Dense 216-face fixture: same 335,975 instances / 1,342,720 canopy blades,
  cover submissions 102 -> 3. Separate 40-actor test includes 40 additional
  silhouette passes: CPU submission averaged 0.93 ms legacy versus 0.62 ms depth
  (about 34% lower). These are synthetic CPU submission tests, not battle FPS.
- Small two-actor whole-compositor test was roughly 0.35 ms legacy vs 0.37 ms
  depth in the latest run: no demonstrated win at that size.

Performance overlay exposes **Cover: depth mask** CPU and **Cover depth mask**
GPU timing separately. Include those and total frame time in any comparison;
cover drawing alone is insufficient evidence. No GPU speedup has been established.

## QA limitations

Translucent edges use an alpha threshold of .05, so soft/translucent scenery
may differ from interleaved source-over blending. Non-monotonic painter
constraints and particle/grass overlap need battle QA. There are still as many
triangles as before, plus a full-screen 4-byte/pixel mask (6.4 MB at 1600x1000)
and retained 4-byte/root depth data. Larger grass batches also consider more
movers in their vertex shader; GPU cost can rise despite lower CPU submission.
Check dense battles, trees, corpses, water edges, burning units, all rotations,
zoom and panning. The user approved its appearance and requested the main-game default. Keep the
legacy switch available for performance comparisons and any visual regressions.
