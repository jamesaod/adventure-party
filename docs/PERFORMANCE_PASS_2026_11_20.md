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

### Corpse landing continuity (2026-11-24)

Corrected the settled-footprint change: the new sample no longer replaces the landing slope or decreases bed depth when it reaches a shallower bank. Corpse clipping and screen drop retain at least the original landing depth; a deeper resting footprint still supports the giant-water correction. Removed water death color attenuation from direct models and return neutral wetShade for sprite paths. Contact fringing and submersion remain enabled.

Targeted production depth-transition, slope-cache, waterline and unit occlusion checks pass. Full regression suite: 223/228; failures in capture parity, surface lighting, WebGL visibility expectation, quiver arrows and saved flail bakes. User visual QA pending; changes remain local.

### Health-bar viewport clipping (2026-11-24)

Removed viewport-edge clamping from the shared health-bar overlay. Bars retain their interpolated, zoom-projected unit anchor and are skipped when their rectangle is outside the viewport; partially visible bars clip naturally at the canvas edge. Focused checks cover movement, rotated projection, large footprints, all four screen edges and partial visibility. User visual QA pending; local only.

### Physical missile trail growth (2026-11-24)

Arrow/bolt and sling trails now use only the already-traversed flight arc, starting empty and growing from release to their existing 96px maximum. The bounded 24-segment calculation clips behind the projectile body and stops at launch rather than extending a full tangent backward through the shooter. Flight speed, timing and arrow artwork are unchanged. Focused tests cover four directions, initial growth, maximum length, both arc types, camera translation and the actual production draw branch. User visual QA pending; local only.

### Missile trail opacity and antialiasing (2026-11-24)

Physical missile trails fade from 50% opacity near the projectile to zero at the tail. Fractional Canvas2D path coordinates retain native coverage antialiasing and linear raster compositing; rounded caps/joins smooth segment connections without an extra render pass. One-pixel width, bounded growth and flight timing remain unchanged. Focused ballistic draw and trail tests pass; user visual QA pending.

### Embedded physical arrows (2026-11-24)

Confirmed bow/bolt impacts now raycast posed target geometry along the incoming trajectory and retain the arrow on the strongest influencing bone (rigid surfaces such as shields use the struck mesh). Confirmed stray hits use the same attachment path; misses, protections, cancelled flights and Mirror Image interceptions do not attach. Reuse the existing Arrow1 model with shared geometry/materials and a bounded eight-arrow display pool per shared rig. Per-entity attachment state is swapped during pose sampling; shadow/outline caches include attachment revisions. Session reset clears attachments. Final corpse capture includes lodged arrows, retaining existing corpse image caching. Exclude arrows from corpse waterline footprint centers, snow pressure and snow-cap geometry so they cannot alter body settling. Prepared unnamed rigid meshes use a matching hierarchy-path fallback.

Tests: synthetic posed contact, full bone transforms, rigid shield motion, identical-unit isolation, corpse capture, count cap, reset and prepared-pose fallback pass. Actual local browser Orc smoke: one attached arrow, zero on the identical clean unit, retained in settled corpse with cache reuse, zero page errors. Full suite 225/231 with the same six unrelated failures (bow visual states, capture parity, surface lighting, WebGL visibility expectation, quiver arrows, Workshop weapon scale). User visual QA remains pending. No publication.

### Depth-visible submerged models (2026-11-24)

Replaced water fragment discard with per-fragment submerged depth. Above-water color/alpha is unchanged. Underwater surfaces progressively desaturate, take a muted blue-green tint, darken and lose visibility (transmission exp(-1.8 * depth in metres)). Opaque model depth writes remain enabled; output is premultiplied for the existing corpse/unit composite, so hidden back faces do not stack through the body. Existing snow occlusion and contact fringe intersections remain intact. Shields/equipment/lodged arrows inherit the same material treatment. No extra render pass or per-frame geometry work; settled corpse image caching remains in use. Shader program key updated.

Reusable GPU probe scripts/probe-combat-submerged-water.cjs verifies the actual direct-unit material: monotonic visibility/color attenuation, identical above-water pixels, field/fallback agreement and hidden-back-surface rejection with no page errors. Focused unit snow and stream-wading regressions updated for depth shading. User visual QA pending; local only.

### Water shadow caster alignment (2026-11-24)

Unit shadow submission now subtracts the same combatUnitStreamPresentation bed depth as the visible body. GPU model transforms retain ground x/z while lowering physical y; legacy model/sprite heights also receive the offset. GPU ground-mask projection permits signed travel to its virtual zero-height plane for submerged geometry, then the existing stream receiver remaps that mask onto the bed. Wall projection retains forward-ray rejection and dry models keep their established projection. This fixes the extra lateral shadow displacement caused by treating a submerged corpse as an above-ground caster.

Focused shared-depth transform, signed receiver-alignment, projected-shadow and stream-shadow tests pass. User visual QA pending; local only.

### Random facing impacts and giant settling (2026-11-24)

Physical arrow hits choose a random location within the posed body silhouette viewed from the shooter, using bounded ray attempts and the first facing body/shield intersection. The chosen point is prepared before launch, used as the flight endpoint and retained for attachment, avoiding a jump from a fixed torso endpoint. Hit/miss and damage rules are unchanged. Direction-reversal and distributed-height tests added.

Actual Hill Giant inspection confirmed the old horizontal-limb settle left the hands raised at shoulder height. Added ground-aware distal-joint targets with thickness clearance, toe settling and a 450ms post-fall relaxation interval. Workshop pose invalidation includes relaxation progress, and corpse caching waits for it to finish. Bone lengths and authored yaw are retained; the final pose remains cached with no ongoing physics simulation. Current model probe lowered the left-hand height from about 0.430 to 0.261 capture units compared with the previous settling algorithm. The thick torso can still protrude above shallow water; user visual QA pending.

### Smooth final corpse depth adjustment (2026-11-24)

The first settled footprint now starts a finite 300ms smoothstep blend from landing depth to the deeper resting depth. The shared presentation value drives body, water clipping and shadow elevation, retaining the no-upward-pop rule. Existing animation scheduling requests frames only while adjustment is active. Corpse geometry stays frozen; waterline calculations reuse transformed vertices as bed depth changes. Intermediate corpse images bypass retention, with normal final-image caching restored at completion. Tests verify zero/half/full progress, stable start time, monotonic shared depth and geometry reuse. User visual QA pending; local only.

### 2026-11-24 water/model CPU pass
- Waterline mask membership is now order-independent and excludes empty intersections. Camera/depth sorting and dry records no longer cause twelve redundant 1024px canvas strokes plus a texture upload. Wet record removal still clears the mask.
- Mesh/water intersections reuse vertex scratch fields, reject same-side triangles before edge work, and allocate only actual crossing segments. Depth-only corpse easing reuses water samples; water revision changes still resample them. Existing world-space fringing and submerged shading remain intact.
- Embedded-arrow synchronization refreshes changed arrow subtrees instead of traversing the entire rig a second time. Bone-following, shared-rig isolation and frozen corpse attachments pass.
- Isolated Node benchmark: 12,096-triangle sphere, 7 batches of 100 updates, median rain/revision batch 60.09 -> 20.35 ms; depth-easing batch 44.60 -> 6.57 ms. 40 varied-depth/revision cases produced exactly equal segment arrays against the pre-edit implementation. These are kernel measurements, not whole-frame or player-scene FPS claims. Scratch reproduction: .local/benchmark-waterline.mjs and .local/waterline-before.mjs.
- Focused waterline tests cover reorder/dry insertion without mask uploads, wet removal, sample reuse and fresh-geometry parity. Required combat regressions: 226/232; existing failures: bow-visual-states, combat-capture-parity, combat-surface-lighting, combat-webgl, quiver-arrows, workshop-weapon-scale. Final arrow-only edit also passed the embedded-arrow test.
- Remaining investigation: Workshop's shared.entity guard forces pose reevaluation between otherwise identical units. Do not simply delete it: corpse profile, tree constraints and entity-dependent equipment/aim need explicit cache dependencies. Full-scene water/model performance and visual QA remain to be checked by the user.

### 2026-11-24 published-guidance submission pass
Sources reviewed:
- NVIDIA, Advanced API Performance: CPUs (2023-05-17): https://developer.nvidia.com/blog/advanced-api-performance-cpus/ . Fine-grained timing queries have CPU overhead. Native D3D12/Vulkan queue/thread guidance is not directly available through this WebGL renderer.
- Mozilla WebGL best practices: https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices . Avoid potentially blocking get/readback calls, minimize transfers and batch compatible work.
- AMD GPUOpen, Understanding GPU context rolls (2018-06-29, GCN-specific mechanism): https://gpuopen.com/learn/understanding-gpu-context-rolls/ . Batch compatible materials/states to reduce submission overhead. Do not assume its register-bank details describe every modern GPU.
Changes:
- GPU diagnostic polling now occurs on the existing every-15-frame sampling cadence, instead of checking disjoint and pending results on every frame. Async availability checks, pending budget of two sampled frames, disjoint cleanup and elapsed timing remain. Readout results can arrive up to 14 frames later; rendering never waits for them.
- Splash particle attributes upload only the active prefix after initial buffer allocation; zero drawable particles trigger no dirty buffers. Removed per-particle temporary coordinate arrays. Same shader, particle counts, positions, transparency and existing one-draw batch.
Verification: new test-combat-submission-overhead.mjs exercises unavailable results, bounded queues, disjoint cleanup, rendering callback continuity, empty/full particle batches and active update ranges. 75 frames: 75 -> 5 disjoint status checks. Twelve particles: subsequent requested upload bytes 9216 -> 288 (96.875% reduction); first allocation still allocates full bounded buffers. These are deterministic call/byte counts, not measured FPS improvements. Required regressions 227/233, same six existing failures (bow-visual-states, combat-capture-parity, combat-surface-lighting, combat-webgl, quiver-arrows, workshop-weapon-scale). Diff whitespace check passed.
Further batching audit: existing pendingUnits overlap flush and Canvas blend/backdrop boundaries preserve composition order. Do not sort all draws by material without validating water, outlines, cover depth and transparent overlaps. Shared Workshop pose evaluation remains a separate candidate requiring complete entity-state dependencies. No new rendering backend, workers, asset compression or quality reductions introduced. Whole-scene timing and visual QA remain with the user.

### 2026-11-24 deeper shared-idle model pass
Found Workshop shared.entity invalidating identical held idle poses between actors. Ordinary isIdleSlot poses now share mixer/hand/bow evaluation when selected clip/time key, slot, settling, aim, held item, ammo and arrow scale match. Sharing is restricted to non-animating idle with zero aim and no flail/tree controller. Death and moving/action states preserve entity identity guards. Entity arrows still synchronize separately in sampleDirectPose, and facing transforms remain per-unit.
New test-combat-shared-idle-pose.mjs executes the actual production workshopSample method with a real Three.js AnimationMixer and bone track: 40 units across three passes produce 1 evaluation rather than 120. Bone output matches; clip, ammo and arrow-scale changes reevaluate; movement/death/flail/tree cases retain isolation. Embedded-arrow regressions pass. This is a controlled work-count reduction, not measured whole-scene FPS. Existing corpse caches, shadow LODs, water rendering and final-pose settling are unchanged. Player visual/performance QA remains pending.

### 2026-11-24 water sampling follow-up
Reviewed NVIDIA GPU Gems chapters 28 (Graphics Pipeline Performance, https://developer.nvidia.com/gpugems/gpugems/part-v-performance-and-practicalities/chapter-28-graphics-pipeline-performance) and 29 (Efficient Occlusion Culling, https://developer.nvidia.com/gpugems/gpugems/part-v-performance-and-practicalities/chapter-29-efficient-occlusion-culling), plus AMD RDNA performance guidance (https://gpuopen.com/learn/rdna-performance-guide/). Applied workload reduction/early rejection to the CPU water-effects path; native API memory and synchronization recommendations are not drop-in WebGL changes.
CombatPuddleEffects.sampleFace no longer calculates elevation before an authoritative local water sample that makes the elevation result unused. Fallback still samples elevation if no local field is supplied. Splash packing now rejects negative ballistic height before polygon/terrain/water lookup. No simulation lifetimes, particle budgets, shaders or fringing changed.
New test-combat-water-sampling-cost.mjs verifies 384 local-water queries avoid 384 redundant elevation calls; 384 already-below-surface particles avoid all sampleFace calls; fallback and the remaining visible particle are retained. Counts are controlled operation counts, not FPS claims. Whitespace checks passed. Whole-frame gain remains unmeasured.

### 2026-11-24 animation loading hierarchy index
Workshop combat loading previously traversed the full model for every track of every parsed clip. createWorkshopTrackBinder now builds one model-local name index, resolves parsed tracks to the same UUID/property target, and retains the missing/ambiguous-name error. Duplicate names map to an invalid target, including third and subsequent duplicates. No global cache or source animation mutation; each loaded rig owns its UUID lookup.
Controlled fixture with 22 clips, 65 bones and 3 tracks per bone: 283,140 node visits become 66. Tests compare every output target and cover dotted bone names, missing/duplicate rejection and cross-rig isolation. Shared-idle sampler test also passes. This optimization targets initial combat loading, not steady-state FPS; exact load-time benefit remains unmeasured.

### 2026-11-24 stable terrain bounds reuse
Rain candidate placement previously allocated X/Y arrays and scanned extrema repeatedly for unchanged polygons. CombatPuddleEffects now keeps a weak, scene-local bounds cache for renderer-owned faces with _groundKey, shared by rain placement and spatial-index construction. Changed geometry keys replace entries; unkeyed mutable polygons are always recomputed; scene reset drops the cache. Candidate ordering, RNG call ordering, point containment and visual effect budgets remain unchanged.
Focused puddle regression verifies repeated bounds reuse, key invalidation, mutable fallback, reset, and fixed-seed rain parity (792 impacts). Full-frame performance gain is unmeasured; this is removal of redundant polygon scans/temporary arrays, not a new render path.

### 2026-11-24 snow accumulation pass
Traced real landed-grain deposition, CPU coat coverage, GPU deposit batches and snowfall-driven footprint refill. Grain batch buffers already upload active ranges. Trial consolidation of per-texel cap/progress lookups produced exact parity across 100,000 seeded deposits including local melt/refill, but median time was 9.36 ms versus 9.07 ms baseline; reverted completely (verified against pre-edit snapshot). No grain-loop speedup claimed.
Retained fix: footprint attributes now upload only active vertex prefixes and skip empty updates instead of marking their entire retained-capacity buffers dirty. One track requires 168 bytes rather than 4104 bytes on subsequent updates; initial allocation still reserves capacity. test-combat-snow-footprints.mjs inspects real geometry update ranges and verifies snowfall still refills depth. No footprint shader, mask resolution, accumulation budget, snow-layer gate or snow appearance change. Full-scene FPS impact unmeasured; user visual QA pending.
Scratch reproducible grain experiment: .local/benchmark-snow-coats.mjs (pre-edit reference .local/snow-coats-before.mjs); final production loop is restored to baseline, so rerunning now compares baseline with itself.

### 2026-11-24 snow footprint QA correction
User reported parallel rails and human-scale giant tracks. Inspection found legacy /(left|right)foot$/ detection bypassing supported CC/Unreal-style bone names, and hardcoded .27m x .11m stamps. Replaced detection with the shared semantic humanoid resolver. Animated bones are preferred; mesh-derived fixed soles remain only for genuinely bone-free prepared models. Foot length uses foot-to-child/toe world spacing divided by model units/metre (1.7 multiplier), width .41 of length, with human defaults for rigs without a measurable toe. Swept stamp geometry now retains foot heading while expanding along displacement projected onto its axes, instead of overriding orientation with motion direction.
Existing union-derived front/side snow rim shader, kickup, contact depths, finite track budget and active upload ranges are retained. Tests verify CC foot lift stops carving, 3x physical rig yields 3x footprint dimensions, pivots, sweeps, refill and airborne exclusion. Foot dimensions are an anatomical approximation from rig spacing; user visual QA is still required, especially giant bank appearance. No assertion that the last buffer-upload optimization caused the reported issue.

### 2026-11-24 revisit footprint refill geometry
Repeated snowfall-only refill was rebuilding positions, UVs and capsule aspect data even though only depth changed. createFootprintLayer now retains a bounded shape snapshot (existing 4096-record budget) and checks all geometry fields plus owning hex before using a strength-only upload. Adding/removing tracks, movement, angle, scale or foot-dimension changes rebuild geometry. Empty layers explicitly draw zero vertices. Existing footprint/rim shader passes still execute when depth changes; no changes to animated contacts, giant scale or banks.
Measured .local/benchmark-footprint-refill.mjs against .local/footprints-before.mjs: 1024 tracks, 100 refill updates, median of five post-warmup runs 27.4072 -> 14.5018 ms (~47% CPU reduction in this isolated mocked-renderer update). All active position/UV/aspect/strength arrays compared exactly equal. GPU time and whole-scene FPS are unmeasured. Focused tests verify static attribute versions stay unchanged, depth updates, giant-foot dimension invalidation, empty draw ranges and all prior footprint behavior.

### 2026-11-24 footprint width correction after giant QA
User confirmed giant tracks were far too large; other units were not yet checked. Removed the foot-to-toe joint distance * 1.7 and width=.41*length approximation. New combat-foot-shape.mjs selects vertices with >=50% combined skin weight on the foot/toe subtree, caches bone-local bounds once, and projects their eight corners through the actual model/camera ground transform. Width is the side-to-side projected extent; length is the independent heel/toe-axis extent. Stamp center follows the measured foot center instead of the ankle pivot. Conversion uses ground axes directly, avoiding the prior scalar model-height assumption for dimensions. Bones with no eligible mesh use conservative .27/.11 metre defaults rather than potentially misleading joint spans.
Tests cover independent narrow/wide/large feet, 3x rig scale, zoom invariance, deliberately misleading toe spacing and cached vertex reads. Existing lift/pivot/sweep/refill tests pass. This uses bounds of foot-weighted mesh vertices, not a per-frame silhouette or physical snow simulation. User visual QA remains required on the actual giant; previous tracks must be cleared by a fresh combat scene. Other creatures are not claimed visually validated.

### 2026-11-24 corpse hovering above snow impression
User screenshot showed a giant corpse above its snow cut at a riverbank. Found a concrete grounding error: bodyFloor computed each posed local AABB and transformed that box, so rotated models could acquire an imaginary low corner beneath all actual vertices. The support correction could consequently raise the real body. bodyFloor now finds the minimum world Y of actual posed skinned vertices, retaining the existing per-pose scan and final corpse cache. Rest-floor calibration uses the same exact method. No change to snow impression geometry, snow-bank shader, river depth policy or death animation selection.
Regression constructs a slanted skinned triangle rotated 45 degrees whose transformed AABB lies over one unit below its real mesh. Corrected grounding touches the support plane and remains stable across reset/re-evaluation. Existing grounding and locomotion checks pass. This verifies the defect, not visual confirmation of the user's specific giant; fresh-combat QA remains necessary.

### 2026-11-24 measured whole-scene evaluation and rendering research
Ran existing scripts/profile-combat-corpses.cjs in headless Chrome against localhost:8276, current production code, fighter source model with twelve comparison units. Completed exit 0, errors [], cache invalidation checks passed (snow coats/depth/melt/clear, lighting, rotation, zoom). Raw output .local/corpse-profile.json; log .local/current-combat-profile.txt. No production edits this pass.
CPU per-frame means, live / settled corpses: submission 10.785 / 10.718 ms; models 1.078 / .604; unit submission .795 / .212; tree pipeline 1.847 / 2.240; scene queue 2.170 / 2.325; water .099 / .044. Nested categories overlap: do not sum them. Corpse cache retains 12 entries / 2,292,408 bytes under 64 MiB and supplies 12 image hits per sampled corpse frame. Bake measured 10.4 ms once for source. Overall live/dead means are separate workload scenarios, not an optimization before/after benchmark.
Live GPU rolling sample (18 samples): Trees 4.429 ms, Composite 2.822, grass 2.259, Ground shadows 1.538, Models .817. Dead snapshot still includes prior samples; do not use it for clean A/B conclusions. CPU/GPU timing and headless fixture do not establish the user's interactive battle FPS. Fixture does not represent heavy rain or active deep-snow accumulation.
Reviewed NVIDIA GPU Gems 3 Animated Crowd Rendering (https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-2-animated-crowd-rendering): instancing, animation palettes and LOD reduce character submission/geometry work. Existing engine shares assets/idle evaluation but pendingUnits batches compositing only; callbacks still submit units separately. Full skinned instancing requires explicit per-instance lighting/water/outline/equipment state and correct overlapping depth composition. Current model cost in this fixture does not justify that rewrite as first priority.
Reviewed AMD RGP overview (https://gpuopen.com/manuals/rgp_manual/overview_windows/): distinguish CPU submission, queued duration and GPU execution; profiler overhead matters. RGP native tooling guidance is conceptual here, not a claim of running RGP on WebGL.
Next experimental priority from actual profile: tree render-target/composite work (21 tree passes and ~3.12 million tree-target pixels in corpse snapshot), then scene-queue tree contact/ground-shadow setup and grass GPU work. Preserve cutouts, depth ordering, shadows and snow before accepting a reduction. coverMoverCandidates ~2.24 million is a count of movers * vertex workload, not 2.24 million CPU searches (confirmed its increment in combat-ground-cover.mjs). Avoid optimizing that counter under a false interpretation.

### 2026-11-24 gigantic-unit sunlight and tree submission
User requested directional sun as an exception for gigantic creatures while retaining generalized uniform solar fill for ordinary units. Added a shared DirectionalLight with no shadow map, enabled for huge/gargantuan/gigantic size or physical height >=144 inches. The current hill-giant package is 4.8768m tall but tagged medium, so physical height is required. Ordinary-unit AmbientLight sun remains unchanged; directional and uniform sun intensities are mutually exclusive. Direction follows solar.direction transformed by battlefield rotation, matching tree light convention; existing hemisphere and point lights stay active. Corpse image key includes exception eligibility.
Moved treeScene crop rejection before flush, renderer-state reads, tone/shadow setup and render-target changes. Production-path regression confirms fully offscreen trees/units perform zero flushes and visible calls still flush. Cropping and visible composition are unchanged. This addresses offscreen CPU submission only, not a measured reduction to the earlier 4.43ms tree GPU sample. Larger tree/composite optimization remains a candidate requiring controlled rendering parity.
Tests: giant height/class eligibility and rotated sun direction; production offscreen branch and visible flush; full combat suite separately logged .local/tree-giant-sun-regressions.txt. Directional-light appearance requires user visual QA, including giant corpses and camera rotation. No real self-shadowing/raytracing introduced; the dark side is normal-based diffuse shading plus sky fill.

### 2026-11-24 bounded static-tree image retention
Implemented retained GPU images for static direct trees, separate from corpse images: max 48 entries / estimated 64 MiB including color/depth/MSAA. Same RGBA8 format and sample count as existing tree targets. No polygon reduction, resolution reduction or image readback. Existing composite/depth-capture ordering remains. Animated wind/blast stamps, falling trees, fire and falling-leaf variant bypass retention; lighting/view rotation, instance/variant, snow/light keys, burnt state, crop/zoom/viewport/sample changes invalidate. Context loss, scene changes and renderer disposal clear tree images. Cache misses retain existing live render fallback if budget cannot fit. Callback explicitly reports completion before marking the image ready. Diagnostics expose treeImageCache plus hit/miss counters. Diagnostic toggle adventurePartyTreeImageCacheEnabled=false supports A/B.
Same-scene production Chrome comparison: .local/profile-tree-cache.cjs -> .local/tree-cache-comparison.json (log .local/tree-cache-comparison.txt). Cache off then on with same live-unit scene and GPU history reset before on: average CPU frame submission 8.382 -> 6.113 ms (~27%); tree CPU 1.154 -> .341 ms; tree GPU rolling 1.191 -> .0768 ms (17 baseline / 8 cached samples). Tree redraws 18 -> 4, 14 cache hits per frame. Trees still requiring live redraw remain active. Final cache 15 entries, 52,411,176 bytes under 67,108,864 budget. Browser errors []. Corpse snow/light/camera invalidation checks still passed. Timings are one sequential automated fixture, not guaranteed user-scene FPS or a randomized benchmark. Wind-heavy scenes and continuous rotation invalidate/bypass more images and benefit less. Compositing is still performed, not eliminated.
Production descriptor tests cover motion/fire/fall/leaves exclusions, light/snow/state invalidation, cache reuse, bounded eviction and disposal. User handles visual QA; static image retention should preserve current authored models, canopy cutouts and snow. Lower-polygon tree assets remain separate future work per user.

### 2026-11-24 giant corpse grass flattening
QA showed tall grass through the giant's prone torso. Ground cover used actual corpse triangles for ordering but only fixed-radius mover circles for deformation, leaving most of a large corpse unflattened. Both initial placement and order-only refresh now mark grass types 0/3 inside the cached corpse triangle footprint, including roots already behind the actor anchor. Encode the flag in the sign of the existing grass field slot and decode the original variation before shader use; affected blades use the existing full-pressure shear/compression path. No extra texture, draw pass, per-frame mesh scan or grass removal. Stones/sticks retain ordering only. Corpse-triggered refresh now repacks fields instead of applying only sort-depth updates, so pressure cannot stay stale on death/revival.
Focused checks cover inside/background roots, outside triangles, revived entities, field round-trip and packed flag invalidation. Required regressions 234/240, same six known failures. Production browser smoke/profile pending separately in .local/grass-corpse-profile.txt. Actual giant visual QA remains with user.


### 2026-11-24: Review of six baseline regression failures

All six failures were stale test fixtures/contracts; no production behavior was changed.
- Bow visual states: retain legacy named-variant coverage, but validate current runtime-resolved GLBs for string anchors and Draw morph displacement. Existing procedural-bow tests exercise actual animated assets.
- Capture parity: cover every current uploaded-FBX catalog model, with an explicit Carl guard against empty coverage; remove assumptions about three retired source model IDs. Existing capture/frame/equipment routing checks remain.
- Surface lighting: execute the production outlined-sprite draw adapter in the VM, supplying only the cached artwork provider. Brightness, mirror images, emissive effects and context restoration assertions remain.
- WebGL walls: preserve base exposure before the shared continuous LOS overlay instead of expecting the obsolete per-wall 10% fade. The separate continuous-mask regression still requires 50% darkness; sealed black-face tests remain.
- Quiver arrows: measure authored mesh bounds instead of looking for a removed CylinderGeometry. Width ratios, shaft length, pickup transitions, ammunition counts and both rig scales remain covered.
- Weapon scale: use the axe's actual preset revision (now 101), rather than triggering migration with hardcoded 100. Added explicit old-fit migration and subsequent slider-edit checks; physical size and both-hand parity checks remain.

Validation: all six focused scripts pass. Full combat regression result recorded after completion below. No visual/runtime changes or publishing.
Full validation: node scripts/run-combat-regressions.mjs — 240/240 passed. Targeted test diffs pass git diff --check.


### 2026-11-25: Corpse snow blue shading and outline

The snow cap previously replaced surface lighting with a uniform ground-display color. It now uses surface slope and an active directional sun to blend toward the terrain impression palette (.62, .77, .93), retaining local point lights and display-space opacity. Disabled directional lights contribute no shade. Cached corpse submissions supply an outline color that transitions with snow coverage toward the same blue palette multiplied by local ground illumination; bare bodies retain their normal ink. Half-pixel width, accumulation, corpse cache invalidation and pass counts are unchanged.

Validation: combat regressions 256/256 passed; focused corpse-snow assertions pass. Chrome WebGL opacity/blending probe passed. Directional pixel probe produced overhead RGB 230/234/237 and shaded RGB 182/204/228, confirming darker blue shadows. User performs final in-game visual QA. Existing mixed-line-ending diff warnings were not normalized across unrelated work. Changes remain local.
