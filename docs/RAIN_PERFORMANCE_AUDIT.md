# Rain performance audit — 2026-11-29

Investigation only; production remains R238C484. User reported approximately 30 seconds of severe slowdown after enabling rain in Firefox. Latest preserved Firefox receiver session was R238C483 (1795959400387-1j95xe); it records repeated 250–406 ms renders but no precisely timestamped rain switch, so it cannot prove the full reported episode's cause. Evidence preserved under the staging diagnostics/preserved-rain-investigation directory before browser tests.

## Production mechanisms

- adventure-party.js: viewport rain overlay (up to 660 cached streak sprites, each transformed and drawn separately), tint, weather animation scheduling, weather-dependent solar lighting and looping audio. Rain slider input reconfigures weather/audio and requests redraw. Rendering uses the shared frame scheduler.
- combat-wet-basins.mjs: two scalar wetness/water values at 4 Hz; no map-wide fluid simulation. The rain-mud-sim.mjs grid solver is a lab, not this production path.
- combat-puddle-effects.mjs: bounded rain impact sampling (80/sec at full intensity, credit capped at eight and eight attempts/impact), up to 96 rings and 384 particles; unit footfall and idle-wake effects, spatially indexed ground-face queries.
- combat-puddle-particles.mjs: per-frame particle visibility/water checks, packing/upload of reusable buffers, GPU points.
- combat-webgl.mjs: water/shoreline/wet-ground shading and an up-to-96-ring loop per wet fragment. GPU setup includes snow.begin(); the chart label does not mean GPU execution time.
- combat-corpse-waterline.mjs and combat-direct-units.mjs: stationary/corpse mesh-water intersections and shared 1024-square distance mask. Global basin water level participates in all waterline revision keys, including units unaffected locally. Changed revision resamples all cached vertices and rescans all triangles. Global stream-active eligibility can include standing units on dry banks. Corpse rendered-image keys also include water level.
- combat-snow.mjs / combat-snow-coats.mjs: rising water excludes flooded snow texels. Threshold work is bucketed, but changed eligibility calls accumulationLimits: full RGBA copy plus whole-field eligibility scan, full texture upload and mask render, including when snow is not visible. Target is 1024 square (4 MiB RGBA).

## Controlled diagnosis

Repro: scripts/profile-combat-rain.cjs; numeric output docs/rain-profile-20261129.json. Isolated headless Chrome, 1600x1000 viewport, standing combat-test scene, full rain; no user tab manipulation. Phases are sequential, water depth changes over time, so these are diagnostic ablations, not identical-state benchmarks. Audio startup and Firefox-specific behavior are not reproduced by this run. Median frames remain near 10 ms; changing water adds large intermittent spikes.

Average CPU elapsed ms:

| Phase | Frame | Models | GPU setup |
|---|---:|---:|---:|
| Clear | 8.37 | 2.04 | 0.03 |
| Rain before accumulation | 10.26 | 2.11 | 0.02 |
| Rising rainwater | 14.93 | 4.20 | 2.77 |
| Rising water; waterline calculations bypassed | 14.13 | 2.31 | 2.94 |
| Rain continues; water level held constant | 9.99 | 2.26 | 0.03 |
| Rising water restored | 15.22 | 4.34 | 2.83 |

Removing streaks yielded 8.43 ms before accumulation. Removing ripple rings did not remove later spikes (max 400 ms), so rings are not a sufficient explanation. Holding water level fixed leaves existing water and rain visuals active and removes most accumulation-related recurring CPU overhead. First-transition spikes can persist in the fixed phase; its max was 121 ms. This reproduces the expensive rising-water path, not a confirmed 30-second Firefox freeze. GPU timings remain unavailable in the user evidence.

## Recommended sequence

1. Localize waterline invalidation: retain unaffected stream/dry-unit results; cache water-region and height data with prepared geometry; avoid per-vertex resampling when only a uniform basin level changes. Preserve exact shoreline appearance and corpse settlement.
2. Keep the snow-water mask persistent, track dirty texels/rectangles, avoid whole-field copies/uploads for local changes, and skip empty snow-target rendering while retaining correct future snow eligibility.
3. If CPU intersection/packing remains significant, use a dedicated environmental worker with immutable geometry/terrain snapshots retained in the worker. Send coalesced water-level/revision updates; return bounded segment/mask buffers; discard obsolete scene results. Never wait synchronously in the render loop. GPU upload/compositing remain on the renderer thread.
4. Batch rain streak rendering into a single GPU draw; keep current artwork and count. Ripples need GPU-local optimization (spatially bounded influence), not a worker running the same per-pixel shader.

Do not move the trivial 4 Hz scalar accumulation into a worker as the primary fix. No production changes or claimed Firefox fix from this audit.
