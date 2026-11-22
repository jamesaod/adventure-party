# Performance pass and Giant fixes — 20 November 2026

## Research applied to this engine

- [MDN WebGL best practices](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices): budget VRAM, release resources, avoid blocking GPU queries/readbacks, and limit unnecessary render work. The engine already has bounded target caches and asynchronous GPU timer queries. This pass addressed render-target area and cache eviction rather than increasing the memory budget.
- [Three.js renderer diagnostics](https://threejs.org/docs/pages/WebGLRenderer.html): aggregate renderer information across multiple passes with explicit frame resets. The combat renderer already uses `info.autoReset=false`. CPU submission timings must not be interpreted as GPU elapsed time.
- [Three.js rendering on demand](https://threejs.org/manual/pages/rendering-on-demand.html): coalesce requests and render when something changes. Preserve the existing shared scheduler; animated weather, vegetation and effects still require frames.
- [Three.js optimizing lots of objects](https://threejs.org/manual/pages/optimize-lots-of-objects.html): scene traversal and draw-call overhead matter; merging/batching is useful where state and ordering permit. Ground cover already uses batched instances and cached layout. Do not merge across actor/terrain painter-order boundaries blindly.
- [NVIDIA GPU Gems: off-screen particles](https://developer.nvidia.com/gpugems/gpugems3/part-iv-image-effects/chapter-23-high-speed-screen-particles): smoke/fire overdraw is a fill-rate risk. Soft smoke can tolerate reduced-resolution buffers better than sharp debris. This is useful design guidance for the queued fire pass, not evidence that simply lowering all flame resolution will improve its appearance.

## Measured problem and correction

The angle-dependent corpse clipping fix used a conservative crop three times the standing frame in each direction. This was correct for visibility but could consume nine times the target area. With twelve corpses it caused repeated eviction from the 64 MiB final-image cache: every corpse redrew, every frame.

Settled corpses now project cached geometry bounding boxes through the current facing/slope and camera to derive conservative screen bounds. Only box corners are transformed; mesh vertices are not reskinned for this measurement. The initial death/falling pose and burning/effect cases retain the expanded fallback. Snow adds a .06 m guard for the .0508 m four-layer cap displacement. Pixel-grid snapping, world position, scale and projection remain unchanged.

Local Chrome headless integration benchmark, 1600 x 1000, twelve copied direct units, 35 warm-up and 100 sampled frames per state:

| Measurement | Before | After |
| --- | ---: | ---: |
| Settled corpse cache hits/frame | 0 | 12 |
| Settled corpse cache misses/frame | 12 | 0 |
| Retained image cache at end | 64,894,140 bytes / 10 entries | 1,925,208 bytes / 12 entries |
| Unit target pixels/frame | 2,685,207 | 100,347 |
| Model CPU submission average | 1.102 ms | 0.222 ms |
| Whole-frame CPU submission average | 5.823 ms | 5.186 ms |

Cache retention and target-pixel reductions are the strongest evidence. Initial terrain/random state differed between runs, and CPU/GPU timing varies with headless/browser/hardware conditions; these numbers are not an FPS guarantee. GPU grass was about 1.6–1.9 ms and trees about 1.0–1.2 ms in these samples. Ground-cover CPU work was about 1.0–1.1 ms. Cover means ground vegetation/debris, not tactical cover. Layout and sorting were reused in steady state; no justification to rewrite them emerged from this sample.

The existing benchmark needed its imports aligned with the production versioned module instances and a wait for actual model readiness. Snow, lighting, rotation and zoom invalidation checks passed after optimization. No browser page errors. The original failing baseline report is retained as evidence.

## Giant armed locomotion

The actual Hill Giant `Great Sword Walk` track moves nested `CC_Base_Hip` by approximately +.35349 m X and +.71685 m Z per cycle in world coordinates. `RL_BoneRoot` itself is stationary, so the old root-only filter missed this travel. Looping reset the hips, creating rubber banding on top of tactical movement.

Locomotion now removes the linear horizontal cycle displacement from the semantic hips track in its parent's world basis. This preserves cyclic sway and vertical bob, including CC5 parent-local Z-up clips. It is enabled only for locomotion in Workshop previews and combat; interaction, death and attack hip movement remain unchanged. Actual source-model validation reduced horizontal cycle drift to floating-point noise (under 1e-6 m). Source assets and authored assignments are unchanged.

## Boulder missile presentation

Boulders already used missile bonuses, range penalties, large-missile AC, scatter and ground-roll collision. They bypassed the shared ranged camera and physical-result context. Throws now enter the physical-result context, frame the thrower through the possible two-hex roll endpoint, focus the impact when ranged framing is disabled, and emit miss audio/flash for the existing miss-result feed. A successful action returns explicit hit, impact and landing data. Existing damage, saving throws, two-cell continuation, wall/tree blocking, release pose and stable boulder identity are preserved.

## Verification and follow-up

205/205 combat regressions passed. Added crop tests cover facing, slopes, geometry containment, reduced area and fallback. Locomotion tests cover nested CC5 hips, axis conversion, sway/bob and action isolation. Boulder tests cover shared result context, camera endpoint, impact focus, hit/miss audio/flash, damage, scatter and blockers. Actual Giant motion audit and live browser cache benchmark passed. Visual gameplay approval remains with the user. Local only; no publish.

Workspace evidence: `C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/work/performance-pass/` (before.json, after.json, profiler and staged changes), `work/giant-followup/` (source backups, motion-validation.json and staged corrections).

Next: fire appearance, especially tree fires. Inspect flame placement on trunk/branches/crown, silhouette/depth occlusion, smoke/embers and transitions while measuring overdraw. Fire visuals were not changed in this pass.

## Follow-up: 21 November 2026

Scrolling profile identified viewport-dependent broadleaf crown membership as the trigger for repeated ground-cover layout, sorting and packing. Ground-cover crown constraints now use the scene decoration collection; camera clipping no longer changes them. Animated actor rendering remains culled normally. Retained floor overscan from the preceding pass remains active. Illumination maps now retain a bounded two-cell margin until the required viewport leaves it; existing light, door, daylight and resolution cache keys still invalidate lighting. Zero snow-depth adjustments skip the full-field conversion/upload. Water fringing remains active and only simulated surface waves are disabled.

Initial terrain-lab profile before this pass: CPU submission 32.49 ms average; frame interval p95 90.8 ms, max 165 ms. After stable crown inputs: 20.34 ms CPU, p95 43.9 ms, max 51.5 ms; ground cover 13.21 to 0.70 ms, no layout rebuilds in the sampled pan. Separate runs have scene/hardware variance; these are local headless measurements, not a universal FPS guarantee. Reports: .local/performance-overall-before.json, .local/performance-overall-after.json and final/corpse profiles.

Full combat regression run: 213/214 passed. Capture-parity fixture references a removed catalog model and fails reading mobType; this pass does not change model catalogs or that fixture. User visual QA remains pending; local only.

Final profile including lighting retention: {"cpu":18.594285714413445,"intervals":{"median":18.799999997019768,"p95":24.400000005960464,"max":52.20000000298023},"errors":[]}. Live/corpse benchmark completed without page errors; twelve corpse images retained in 1,925,208 bytes.

## Camera motion follow-up

Rotation now advances in the shared combat scheduler rather than a separate requestAnimationFrame loop. Zoom interpolates over 180 ms, accumulates repeated input toward its target, respects reduced motion, and cancels stale scene transitions. Rotation also respects reduced motion and scene cancellation. Automatic movement following integrates a linearly moving target with exponential damping; matching 30/120 Hz trajectories pass, while hidden-enemy/manual-player/idle/reaction ownership guards remain intact. Terrain Lab held arrow keys use elapsed-time movement, stop on key release, blur or hidden document, and no longer rely on OS key repeat. Direct drag remains pointer-locked. Floor overscan invalidates on actual containment/geometry changes rather than every zoom/rotation increment; animated scenery and fringing remain live. Targeted camera, ranged framing, preparation and scrolling-cache regressions passed. User visual QA remains required.

## Rotation/zoom cache implementation

Lighting resolution now uses upward half-zoom buckets, preserving at least the requested sampling density while avoiding per-tween-frame bitmap allocation. Vegetation camera-only changes retain placement and instance records, update ordering separately, and reuse stable slots with the depth renderer; the legacy renderer continues sorting. Depth-mask activation precedes vegetation preparation, and renderer-mode changes invalidate the layout. Stable tree IDs cache canopy membership across rotation; radius/tree-set changes invalidate it.

The actual transition benchmark has no page errors. Zoom terrain costs fall from about 50 ms to low single-digit milliseconds after bucket entry; rotation remains expensive, with camera-dependent model work and occasional full face-set rebuilds. Do not describe rotation as fully smooth. Full regression run had the known removed-model capture fixture failure and an outdated camera harness; the camera harness was updated for shared scheduling and rerun.

Final zoom headroom validation: frame submission ms [15.400000005960464,18.400000005960464,18.399999991059303,14.199999988079071,15.299999997019768,12.399999991059303,14,14,12.099999994039536,13.400000005960464,17.900000005960464,20.5,12.799999997019768]; terrain ms [2.7999999970197678,1.5,1.5,1.5,2.9000000059604645,1.2000000029802322,1.5,1.199999988079071,1.4000000059604645,1.2000000029802322,1.2000000029802322,2.300000011920929,0.8999999910593033]. No browser errors. Rotation remains expensive despite removal of camera-only sorting/repacking. Lighting resolution retains upward headroom with hysteresis, not a new bitmap at each bucket crossing.

### Initial combat loading: shared templates and standing shadows (2026-11-21)

- Verified a Terrain Lab load with 12 orcs and six archers: matching units use one appearance key and share the in-flight preparation. Warm appearance requests for 100 orcs took 4–5 ms; repeated model loading was not the count-dependent bottleneck.
- Frozen, validated Workshop templates now receive an opaque session-local identity. The appearance cache no longer serializes/hashes embedded animation tracks at first use. The repository retains one template per MOB; replacement objects receive new identities. Mutable/non-Workshop recipe hashing remains content-based. These identities are for runtime appearance caching, not persistent asset integrity checks.
- Matching living, stationary units can share a bounded (24 entries per asset) shadow transform/bone snapshot cache. Animated units, corpses, tree interactions and individual carried attachments bypass shared snapshots. Per-actor reuse remains in place; keys include pose, facing and capture camera.
- Headless browser comparison: first key creation fell from 132–143 ms (archer) and 163–285 ms (orc) to about 0.1 ms each. Initial presented frame remained about 310 ms. Controlled 1/12/50/100-orc frames remained approximately 17/85/296/530 ms, so no broad rendering speedup is claimed. This benchmark repeats existing placement positions and is not a hardware gameplay FPS measurement.
- An isolated experiment rendering each unit into its own cropped target was slower at high counts; production batching was retained. No image/shadow quality reduction or gameplay changes.
- Measurement harness/reports: `.local/profile-loading.cjs`, `.local/loading-profile-before.json`, `.local/loading-profile-after.json`. User visual QA remains pending.
- Validation: appearance/cache tests and the new standing-shadow sharing tests pass; headless load reports no page errors. Full combat suite: 215/218 passed. Remaining failures are in `test-combat-capture-parity.mjs` (retired catalog fixture), `test-combat-surface-lighting.mjs` (missing outline helper in fixture), and `test-combat-webgl.mjs` (old 10% unseen-wall expectation); their failing paths were not changed by this loading pass.

### Wading, mixed-map LOS and post-combat Aim (2026-11-22)

- Walking uses channel water depth / authored standing height (72 inches only when unspecified). Below 25% costs 1; 25% costs 1.5; 50% costs 2; 80% costs 3; at or above full height blocks walking. Logical Enlarge size applies; swimming and water attack penalties are not implemented.
- Each step takes the deepest sampled cost along its occupied footprint paths (nine samples per cell path). This is a conservative per-step adaptation, not the DMG whole-round terrain rule. Indoor floors ignore the channel beneath them. Fractional points feed reachable-area/click routing, weighted AI searches and both registered movement execution owners. River revision and unit height invalidate the movement overlay. Water-adjacent curves stay conservative to avoid cutting across deeper water.
- Experimental LOS bypass applies to outdoor/outdoor pairs within mixed maps. Indoor and cross-boundary architectural visibility remains, as do physical projectile/movement walls, invisibility and magical obscurers. With an outdoor observer the LOS darkening overlay is limited to authored indoor polygons; the original visible polygons reveal their accessible interiors.
- After combat Aim remains available for map browsing via its button/A, existing directional keys and mouse. Center works; activating a target centers the view and cannot dispatch an attack or spell. Units remain stationary.
- Focused wading, active AI-budget, mixed-LOS, action-entry, archer and walk tests pass. Disposable browser smoke: Aim enabled, cursor moved, Center enabled, unit unchanged, no page errors. Visual QA remains with the user.

### AI water routing verification (2026-11-22)

The active R222 pursuit planner now trims a route by summed water movement cost, preserving fractional budgets, instead of slicing by hex count. Existing weighted searches already priced wading and rejected over-head steps; the execution guards remain authoritative. Added `test-combat-ai-water-pathing.mjs` against the registered production search/planner: cheaper bank detour, taller creature's direct crossing, detour around deep water, no route across an uninterrupted deep channel, and fractional/impassable route-prefix checks all pass. No swimming added.

### Ranged framing OFF: launch-to-impact camera handoff (2026-11-22)

Arrow and sling flight now holds the attacker for the opening 18%, eases to the target over the next 55%, and leaves the final 27% for the incoming missile/impact. The OFF-mode flight uses a 900 ms presentation baseline, scaled by existing combat effect timing. Endpoints are reprojected as the camera pans; zoom is unchanged and framing ON keeps its existing whole-path view. The existing next-turn return handles the subsequent actor. The projectile frame loop owns the pan; no extra animation scheduler. Changing framing cancels camera ownership without cancelling the attack; replacing the combat session cancels the old flight. Focused arrow/sling, six-rotation framing and next-turn return tests pass; user visual QA remains pending.

- Correction: removed the 900 ms OFF-mode missile duration. Arrows and sling shots retain their original distance-based flight timing (arrow 130–300 ms, sling 150–320 ms before combat timing scaling). The camera handoff fits within that existing flight, without slowing projectiles. Camera tests now assert the original duration caps and pass.

### Correct AI movement regression (2026-11-22)

Fixed two regressions introduced by water movement accounting: AI `turnMoves` accumulated across rounds because only player-controlled units had reset logic, and melee/dragon callers supplied route hex count as the executor's movement-point budget. Every roster unit now resets movement at round start; melee/dragon execution receives remaining movement points and post-move attack eligibility uses actual spent points. Ranged/LOS repositioning budgets use summed route cost. Caster planning uses cost and no longer overwrites executor spending with hex count. Added a four-round reset regression for enemies, allied AI and player; updated caster fixtures to model executor-owned spending. Focused wading, active AI execution, route, caster and archer checks pass.

### Settled corpse water placement (2026-11-22)

Settled corpses now retain the center of their actual posed ground footprint in the existing waterline record. Water/bed depth and terrain slope sample that point rather than the old standing anchor. The point is reused across water revisions and view/tilt changes, avoiding feedback and extra per-frame mesh traversal; new deaths and repositioned units invalidate it. Living units retain their existing samples. Contact fringing still comes from real mesh/water intersections; simulated surface waves remain disabled.

Local browser reproduction with the current Hill Giant: standing anchor water 0 m, resting footprint water 0.488 m; corrected bed drop 0.711 m and 533 waterline segments. Focused waterline, production placement, corpse motion and unit occlusion checks pass. Full combat regressions 219/222, with the existing capture-parity, surface-lighting fixture and old WebGL visibility-expectation failures unchanged. User visual QA remains pending; no publishing.
