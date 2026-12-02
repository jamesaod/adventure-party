# Combat architecture and extension guide

Local build R238C316. Updated November 12, 2026. Includes the November 5 ownership cleanup and November 12 validation/corpse hardening. These latest changes are local; no remote publication.

## Ownership

| Responsibility | Owner | Inputs and dependencies |
| --- | --- | --- |
| Launch/configuration, shared catalogs and UI bindings | adventure-party.js | Authored data, equipment, UI controls; retains shared bindings |
| Session initialization/results/exit | combat-session-state.js and combat-runtime.js | Scenario/roster, rendering readiness, exploration return; owns encounter transitions |
| Rounds, initiative, active-unit progression | combat-turn-flow.js | Units, status services, casting lifecycle, result holds, shared frame scheduler |
| Casting records and completion | combat-casting-lifecycle.js | Initiative, resource services, legal-target selection; no independent rendering loop |
| Public action admission | longbowAttack/slingAttack/castPreparedCombatSpell in adventure-party.js | Environmental target validity before costs/effects |
| Melee and sweep | combat-melee-actions.js | Explicit result context → melee sound → Slow → perception → physical hit resolver |
| Missile resolution | combat-missile-actions.js | Explicit result context → protection → bow/sling hit resolver; common equipment/ammo and impact services |
| Bow audio | bow-audio.js | Selected CC0 samples share the existing audio context and SFX gain; bow preparation opts in, projectile launch/arrival owns release and misses, missile resolver confirms Flesh after Mirror Image. No extra scheduler. |
| Movement/footprints/pathfinding | combat-movement.js | Occupancy and wall/door geometry; reactions before movement commit; area effects/guards afterward |
| Opportunity attacks, Guard/Ranged Ambush | combat-reactions.js | Existing reach and previous-target rules, shared attack entry points |
| Prepared-spell orchestration | combat-spell-actions.js | Sound → caster focus → completion cleanup → casting context → dispatch |
| Spell families | combat-spells-damage.js, combat-spells-control.js, combat-spells-support.js | Existing spell commit/resource and result services; level-3 extensions remain named registered stages |
| Persistent environment | combat-environment-state.js, combat-environment-actions.js | Doors/windows, blocked edges, scorch, arrows and fire lifecycle; shared encounter data |
| Visibility | combat-visibility.js | Friendly observers, geometry, fog; CPU gameplay authority |
| Targeting/area selection | combat-targeting.js | Visibility and projectile obstruction; intact glass remains visible but untargetable beyond it |
| Frame composition | combat-render-frame.js | Read presentation state, queue terrain/actors/effects through shared scheduler |
| Terrain/architecture and unit drawing | combat-render-surfaces.js, combat-render-units.js | Lighting/exposure, assets and projection; drawing does not decide attack legality |
| Lighting and effects | combat-lighting-services.js, combat-effect-animation.js | Shared light/effect sources, shader backend and existing animation scheduler |
| GPU resources | combat-webgl.mjs and existing specialized renderers | WebGL 2, geometry, sampling/compositing; no combat-rule ownership |
| Legacy extension composition | combat-services.js | Named ordered stages, stable facades and captured previous implementations |

## Persistent combat loop

```mermaid
flowchart TD
    Entry[Combat Test / Exploration / Previewer] --> Session[Shared session and roster]
    Session --> Round[Round reset, status and fire expiry]
    Round --> Initiative[Effects-adjusted initiative + casting slots]
    Initiative --> Turn[Active unit or casting completion]
    Turn --> Input[Player command / AI / completion AIM]
    Input --> Admit[Shared legality and resource checks]
    Admit --> Resolve[Movement / melee / missile / spell / environment]
    Resolve --> State[Encounter units, effects and environment state]
    State --> Beats[Target-by-target results, sounds and death holds]
    Beats --> Outcome{Encounter finished?}
    Outcome -->|No| Initiative
    Outcome -->|Yes| Return[Rewards, survivors, retreat and exploration return]
    State --> Frame[One shared presentation scheduler]
    Frame --> Scene[Terrain, lighting, units, effects and UI]
```

## Service boundaries and remaining shared state

This is a classic-script modularization, not a conversion to isolated ES modules. The game, terrain, catalogs, UI and presentation bindings still share the existing engine scope. Ownership is explicit; complete dependency injection is not claimed. The extraction audit in combat-module-manifest.json records 208 function bodies and their owners. Tests verify unique ownership and parseability; the original extraction hashes are historical records. Behavioral regressions cover subsequent feature changes.

Legacy extensions now call AdventurePartyCombatServices.register(name, stageId, implementation). A stage captures its predecessor using current(name), never the live public facade. Registration preserves original manifest order, detects duplicate IDs and keeps public identity stable after first registration. inspect() exposes the installed order for diagnostics. combat-service-stages.json inventories the 198 migrated stages across 125 services. These stages retain their historical closures; the registry does not pretend their implementation dependencies have disappeared.

Primary turn, missile, spell orchestration and casting transitions use direct named calls. Prefer a direct owner change for new work. Use a registered stage only where a genuine extension boundary is needed; never add another bare function reassignment. Do not capture the facade as a predecessor or install a new frame loop.

## Adding features

- New weapon: use equipment/catalog and shared eligibility/ammunition rules; enter the existing melee or missile action owner.
- New spell: add its resolver to the appropriate family and dispatch through the prepared-spell owner. Keep AI, battlefield and Previewer on the same production path.
- New environment object: persistent encounter state belongs to the environment owner; separately define movement, sight, targeting and presentation behavior.
- New visual: read the existing scene/effect state and use the shared frame scheduler. CPU LOS/targeting remains authoritative.
- New encounter route: feed a scenario to startCombatSession; do not fork combat initialization or result handling.

## Validation

Use Node 24 (.node-version) and node scripts/run-combat-regressions.mjs. The runner discovers combat, Workshop, bow/arrow, racial and related regression families; new matching tests enter CI automatically. The runner reports the current suite count; historical counts below describe their checkpoints. scripts/test-validation-workflow.mjs guards YAML command boundaries and suite inclusion. The remaining validation workflow commands cover Studio, assets and exploration. The old work/run-cleanup-tests.cjs report records the historical November 5 sweep. New core checks include test-combat-module-boundaries, test-combat-turn-flow, test-combat-casting-lifecycle, test-combat-spell-actions, test-combat-missile-actions and test-combat-action-entry. Legacy extraction tests read current owners through scripts/combat-test-source.mjs rather than retaining dead copies in the main file. Startup validation uses the real ordered manifest. Isolated owner tests declare camera/audio dependencies in scripts/combat-presentation-test-context.mjs and browser image decoding/notifications in scripts/combat-image-test-context.mjs; production bow audio, camera movement and ordered startup still have separate behavioral tests.

Two final-suite issues were resolved separately: Falling correctly borrows the documented one-handed Ready pose; Wizard Staff explicitly refuses implicit weapon-pose fallback. Sprite-package temporary files now live in the workspace, and its path-safety test uses a Windows junction (directory symlink on other systems). Windows sandbox policy can still require running that one fixture outside the sandbox; no safety assertion is skipped.

Browser validation results and final test totals are recorded in COMBAT_CLEANUP_CHECKPOINT.md. Player visual QA and publishing are separate from automated/browser smoke validation.

### Shared projected shadows (local prototype, 2026-11-05)

See PROJECTED_SHADOWS.md. combat-projected-shadows.mjs is a renderer-owned GPU pass; lighting services adapt physical casters/emitters, unit-sun-shadow supplies cached alpha/foot contacts, and the frame owner schedules ground shadows before scenery. CPU gameplay visibility/targeting remains authoritative.


### Settled corpse presentation (November 12, R238C316)

- combat-direct-units.mjs keeps one final geometry pose per entity/death/source, preserves registered shadow LODs in that pose, and supplies a complete image key to the GPU owner. Animation and gameplay rules are unchanged.
- combat-unit-image-cache.mjs retains final body images with an LRU limit of 64 entries and 64 MiB estimated color/depth/MSAA storage. combat-webgl.mjs owns targets, composition, eviction and disposal; encounter changes/context loss clear the cache. Oversize entries use the normal render path.
- Keys include the final pose/view, dimensions, crop/resolution/MSAA, solar and local lights, ambient, opacity, charring and snow amount/color. Changed keys refresh once. Burning reactions and flaming weapons use the animated path. Shadows retain their existing dynamic projection.
- Bare corpses register accumulation immediately but defer exposure-mask baking until snow first lands. They skip terrain snow-light queries; snow color conversion runs once per body render. Snow accumulation, melting and clearing invalidate retained images. No new scheduler or gameplay visibility authority.
- scripts/test-combat-corpse-performance.mjs covers posed shadow budgets, no settled resampling, retained-target reuse/eviction/disposal, view/light/snow invalidation and resurrection/replacement. It also exercises production lighting to require zero snow-light queries for bare bodies.
- Optional live check: with the local game server running, run node scripts/profile-combat-corpses.cjs. Provide PLAYWRIGHT_MODULE and BROWSER_EXECUTABLE when Playwright/Chromium are not on their defaults; GAME_BASE_URL defaults to http://127.0.0.1:8276/. This uses an isolated headless browser, saves numeric results to .local/corpse-profile.json, and never touches the user's open game. It compares the same 12 models alive/dead and requires cache refresh/reuse after snow/melt/clear, lighting, rotation and zoom.

Measured local Chrome check (1600x1000, grassy battlefield, 12 settled Carl copies plus one living character): model passes fell from 13/frame to 1/frame; retained-body hits were 12/frame. Model CPU submission fell from about 0.90 ms before to 0.09–0.10 ms after. Total submission was about 19.7 ms before versus 16.6–17.3 ms after in these samples. Both runs remained at the existing 30 FPS cap; these numbers do not promise an FPS gain in every encounter. Cache used 6,367,680 bytes after zoom testing; no page errors. Full visual QA remains with the user.


### Local R238C322 � display submission optimization (2026-11-12)
CPU sampling identified repeated Canvas clip construction and exhaustive indoor-space queries as major recurring costs. clipExplorationFloor now retains one Path2D keyed by spaces identity/length and the exact camera projection. Architectural space queries retain up to 8,192 exact point results, including misses; encounter geometry replacement or length changes discard them. The terrain/session owners replace architecturalSpaces rather than editing its polygons in place. Future in-place geometry editors must explicitly clear architecturalSpaceAtWorldPoint.cache and clipExplorationFloor.cache (or replace the spaces array). Original polygon predicate and reverse overlap priority remain authoritative. Canvas adapter method wrappers are also retained rather than allocated on every method access; flush/backdrop semantics are unchanged.

Seeded Chrome 1600x1000, same terrain/camera/12 models plus player, 100 measured frames after 35 warmup frames: living submission 14.288 -> 8.719 ms (39.0% lower); corpse submission 13.926 -> 8.480 ms (39.1% lower). Terrain CPU 5.075 -> 2.489 ms. Floor triangles remained 2,628 and corpse-scene composite draws remained 39. Retained corpse targets remain 9,551,520 bytes, with 12 cache hits/frame. Both builds remained at the existing 30 FPS cap. This is scene-specific CPU headroom, not a universal FPS claim. Baseline/after reports: .local/display-r322-baseline.json and .local/display-r322-after.json.

Validation: 81/81 combat/Workshop regressions passed. Browser checks retained correct invalidation for three snow layers, melt/clear, light, rotation and zoom. 24 pixel-exact clipping comparisons (grass/wall, six rotations, two camera positions) matched the original immediate Canvas path; live frames had no rendering errors. New scripts/profile-combat-display.cjs uses deterministic seed 322 and accepts optional CPU_PROFILE output; scripts/probe-combat-display-clipping.cjs performs the pixel checks. Same PLAYWRIGHT_MODULE / BROWSER_EXECUTABLE environment conventions as the corpse profiler. No visual previews or remote publication; user visual QA pending.


## Local audit R238C357 (2026-11-12)

Scope: current uncommitted combat display/snow, contextual grid/input, and Elf AI changes. This is a focused change audit, not a complete repository security or performance certification.

Findings and corrections:
- Removed abandoned ground-to-corpse synchronization and its unused ground-coverage reader. Its test had kept passing after gameplay stopped using the path. The replacement tests fresh corpses on fully covered ground, four timed layers, independent whitening, melt, and revival cleanup.
- Restored committed newline conventions. The apparent tracked diff fell from roughly 28,000 inserted/deleted lines to hundreds without reverting gameplay changes.
- The recent Space crash and instant corpse coating demonstrated an integration-test gap. Added a single browser regression runner for the real runtime paths; keep this alongside the unit suite for rendering changes.

Current ownership: ground grain/depth fields remain in combat-snow/coats; corpse deposition uses its own elapsed snowfall clock; corpse body whitening is derived from its own snow amount; heat expiry belongs to encounter rounds. Hot grains are bounded transient presentation, not persistent snow deposits. Preserve these boundaries. Foot-trail storage/cap is unchanged as requested.

Validation: 96/96 combat regressions and all six browser checks passed (Space-start grid, snow controls, fireball with active snowfall/fresh corpse, GPU opacity/local light, static/skinned snow burial, destination movement). No screenshots delivered; visual acceptance remains with the user.

Repeatable checks from repository root:
- node scripts/run-combat-regressions.mjs
- node scripts/run-combat-browser-regressions.cjs (local server on 8276; PLAYWRIGHT_MODULE and BROWSER_EXECUTABLE configured)

Remaining maintenance risks: bow accuracy prediction duplicates attack inputs; heat collection currently refreshes state during rendering; a large fireball's gradient rebuild/upload has not been benchmarked under worst-case map sizes. Prefer small shared-rule/lifecycle refactors with integration tests, not a wholesale combat rewrite. No remote publication.


## Targeted cleanup R238C358 (2026-11-12)

- `bowAttackRollInputs` in combat-missile-actions.js now owns bow accuracy inputs for both real attacks and Elf AI probability evaluation. It is read-only. Explicit owner fixtures load that helper rather than duplicating or mocking its formula.
- Tree neighbor heat is refreshed on ignition and round advancement. Expired records are pruned during round updates; combatGroundHeat is a read-only filtered query. Steam lifetime updates run on the existing transient FX tick, outside rendering. No new loop.
- Feather distance uses squared distances and early rejection, with one square root per affected texel instead of per candidate rectangle. Full output bytes match the prior algorithm at tested radii, including deep snow and non-unit projection squash.

CPU benchmark: 61 affected hexes, 441-hex synthetic map, three samples per resolution, median milliseconds (gradient computation plus CPU upload-array construction; excludes GPU transfer and frame time):

| Texture | Before | After |
| --- | ---: | ---: |
| 512 squared | 19.1 | 6.0 |
| 1024 squared | 132.3 | 68.1 |
| 2048 squared | 628.9 | 171.6 |

Reproduce using `node scripts/benchmark-combat-snow-feather.mjs`. These are local measurements, not FPS guarantees. Large/high-resolution melts may still hitch; GPU upload remains a separate future measurement target.

Validation: 96/96 combat regressions; 6/6 real-browser checks; added explicit ignition/round-expiry/read-only-render checks and reference-gradient byte equivalence tests. All changes remain local.

### Ground cover (local R238C360)

`combat-ground-cover.mjs` owns presentation-only instance placement, curved blades, stones, branches, wind and snow burial. The floor renderer collects eligible faces; `combat-render-frame.js` prepares visible batches and draws successive root-depth intervals around the existing ordered actors. Movement/LOS/terrain rules stay unchanged. Reuse the floor exposure map, shared snow depth/shelter/cuts, shader wind and the existing scheduler. No per-blade objects or per-frame geometry generation. Root ordering is an approximation for low cover, not a shared per-pixel unit/terrain depth buffer. See the R238C360 checkpoint and ground-cover CPU/GPU tests before extending this system.

R238C366 grass asset trial: the grass batch asynchronously replaces its procedural template with locally vendored CC0 Poly Haven Grass Medium 01 geometry plus diffuse/alpha/normal textures; stones/sticks stay procedural. Asset provenance and geometry preparation are recorded in `assets/models/ground-cover/polyhaven-grass-medium-01/source.json`. Keep the ready promise, fallback diagnostics, disposal guards, original UVs, and shared lighting/snow bindings when revising the asset. The GPU probe must await asset readiness, so a successful fallback render cannot masquerade as a successful import.

R238C369 supersedes the sparse grass trial with complete authored large_a LOD1/LOD2 from the original Blender asset, preserving UVs/normals and uniform proportions. Imported vertical projection converts metres using root scale and camera squash before both snow-height comparison and screen elevation. Keep bounded alpha smoothing with near-zero discard to avoid black atlas fringes. The original roughness map and approximate leaf transmission supplement the custom shader; this is not full Blender PBR. Source manifest documents exports and texture provenance; checkpoint records regression and performance results.

R238C370: user rejected the Poly Haven trial; runtime is restored to the pre-import procedural renderer. R238C366/R238C369 asset/material instructions above are historical, not current runtime behavior. Preserve existing placement density, half-size grass/stones and triple tufts. The unused source assets retain provenance.

R238C371 refines procedural grass using independent neighboring-tuft seeds, twisted/tapered curved blades and softer two-sided foliage lighting. Central fold shading is analytic rather than added geometry. Retains R238C370 procedural runtime and existing triangle budgets; no imported foliage atlas. See checkpoint for focused validation.

R238C372: ground-cover instance storage is now a 256-wide growable RGBA float texture (128 two-texel instance records per row), not a 2x8192 fixed-height texture. Never truncate the sorted visible rows: shader indexing and CPU upload must remain aligned. The standalone grass-scatter-test.html lab includes a static six-foot Orc reference, actual terrain textures, optional tuning and nonblocking performance counters. Game tuning defaults remain unchanged.

R238C373: shared GROUND_COVER_DEFAULTS is the approved two-tuft preset and is reused by the lab. Placement cache records now hold ephemeral sort/visibility and revision-keyed shelter samples; do not share these mutable records between renderer instances. Packed float comparisons gate uploads. Grass templates omit only zero-area tip triangles. Preserve shelter invalidation and all ordered actor boundaries when optimizing further.

R238C385: scatter layout lists persist across frames. Numeric snapshots invalidate for camera/viewport/zoom, grass-face coordinates/visibility/scale and canopy shelter revision; scene() invalidates explicitly. Dynamic uniforms remain live even when layoutReused is true. Extend this snapshot whenever adding another input that changes instance selection/order.


### R238C386 - VFX efficiency

Fireball targets use 64-pixel-aligned effect bounds with 50px blur padding.
Body/sparks retain full resolution; glow targets use half resolution with the
original world-pixel blur radius. Only active shape vertices are uploaded.
Offscreen/transparent smoke skips rendering and the preceding batch flush.
Tree snow coverage invalidates its own entry, not the entire tree image cache.
Corpse cache dependencies and empty-outline rejection were audited and retained.
Local RTX 3070 Chrome isolated 1600x1000 blast: median GPU 0.73ms -> 0.076ms,
CPU ~0.10ms unchanged. Center, edge, offscreen and zoom pixel comparisons differ
by at most 2/255 per channel. This is not a whole-frame FPS claim.
Combat regression suite: 101/101 passed before added cache regression.


Local R238C388: `combat-lighting-profile.mjs` owns shared direct-unit highlight/material controls for combat and `lighting-lab.html`. Physical model radiance and corpse snow display color use separate hue-preserving knees; do not apply a physical-radiance knee to inverse-encoded snow display color. Profile uniforms must be reconstructed after prepared-asset JSON hydration. Default profile is frozen/reused; overrides are lab-only draw options and participate in corpse image-cache invalidation.


R238C390: procedural grass uses analytic pixel coverage. Cached template cross-sections/tangents follow the existing wind/bending transforms; the vertex shader pads ribbon sides by half a physical viewport pixel and the fragment shader weights true projected coverage. Keep renderer.getCurrentViewport sizing (including DPR/targets), zero-width tips, both LODs, actor/corpse ordering and shared snow masks. No separate antialiasing render pass or history buffer. tuning.edgeAntialiasing=false is an isolated A/B diagnostic; the game and grass lab default on. The GPU scrolling fixture compares subpixel camera steps to an 8x reference and checks cover behavior plus unchanged draw/triangle budgets. This corrects missing thin-blade coverage, which can make tufts look fuller without changing density.


R238C391 supersedes R238C388's total snow-color compression and inverse display encoding. Corpse caps receive terrain-tinted ambient display RGB directly (corpseSnowGroundDisplay), bypass model tone mapping for that baseline, and bound only the extra point-light contribution. Preserve exact ambient equality, low-light color, independent body whitening and display-space partial alpha. The cap uses the existing pass/composite/cache path; scene lighting and snow simulation remain unchanged. The production snow-ambient GPU fixture checks floor-versus-cap pixels through the real compositor, bright/no-lamp ambient equality, extreme night lamps, partial opacity and both target formats. Lighting lab comparison now disables highlight limits only; its optional background is an explicitly labeled ambient snow reference.

### Ground-cover scrolling cache repair (2026-11-15)
Measured oak crown x/sortY cancellation noise (~5.68e-14) invalidated resident cover layouts during camera pans. Only projected crown/corpse snapshot coordinates now tolerate 1e-8 difference from the retained snapshot. Rotation matrices, terrain geometry, visibility, exclusions and shelter revisions retain exact invalidation. No density reduction or new render pass. Reused frames retain GPU root textures; camera/wind/snow remain shader-driven. A 24-frame fall-season pan with 100,139 instances improved from 22 rebuilds / 38.83 ms average CPU prepare to 8 rebuilds / 14.69 ms on the local hidden-browser run. These are prepare timings, not whole-frame FPS or GPU measurements; rebuild spikes remain. Grass-pan, ground-cover and grass-scatter tests pass, including subpixel cancellation versus real crown movement.


### Snow/terrain GPU refinement (2026-11-15)
Refined homogeneous outdoor floor batches now upload compact source triangles and interpolate attributes in the vertex shader, retaining the existing snow/water displacement and one floor pass. Other surface batches retain updateSurfaceBuffers. CPU snow coverage bookkeeping and retained depth-upload resources were optimized without changing layer gates or water/footprint semantics. See [SNOW_TERRAIN_GPU_OPTIMIZATION.md](SNOW_TERRAIN_GPU_OPTIMIZATION.md) for measurements, lifecycle and validation.


## Environmental ownership audit — local 2026-11-15

The six audit findings are addressed incrementally within the existing classic-script ownership model. No gameplay-engine or GPU-animation rewrite.

- **State/actions:** combat-environment-actions.js owns tree felling, reset and God Tool commands. combat-environment-state.js owns updateTreeEnvironment: captures wind, prepares leaf deposits once per seasonal change, and advances settlement before frame presentation, including offscreen trees. combat-oak-fall.mjs reads encounter state; its update no longer creates leaf deposits or writes settlement/wind. Rendering still owns derived screen-space caches.
- **Collision:** tree-collision.mjs reads baked tree-collision-data.mjs, independent of Three.js or a live renderer. It supplies navigation capsules and canopy dimensions for grass ordering. Data covers five families, three distinct seasonal forms (Spring shares Summer), and 24 orientations; unsupported orientations fail explicitly. This preserves the current six-direction falls. No collision query poses a render model. Run node scripts/bake-tree-collision.cjs after geometry changes; --check verifies the existing bake without writing it. The baker uses a separate hidden browser and configurable GAME_BASE_URL, PLAYWRIGHT_MODULE and BROWSER_EXECUTABLE.
- **Catalog/loading:** broadleafNamedAssets centralizes the compatibility mapping from legacy numeric model slots to green/fall/winter/stump/fallen/limbs. Numeric IDs remain for existing scene data; fall preparation consumes named assets. The showcase explicitly requests its five families and excludes fir model downloads; scenario.treeFamilyIds supports subsets and placement respects the loaded set. Adding another catalog family no longer automatically loads it into the showcase. Original fir assets remain available to callers with includeFirs enabled.
- **Preparation/cache:** combat-asset-cache.mjs shares in-flight selections, retains one current asset set, supports retry after failure, and disposes superseded asynchronous results. Cut/torn fracture geometry is created on first use rather than both modes at startup. Seasonal source hierarchies are snapshotted before snow shells are attached. GPU wind, particle trajectories, rendering and the shared scheduler stay in place.
- **Lifetime:** combat-resource-owner.mjs deduplicates owned geometry/material/texture disposal. The tree subsystem has idempotent dispose(), releases shadows, snow maps, fire/leaf resources, cached images and its auxiliary renderer, and unregisters context listeners. Cache replacement/page exit releases assets; persisted pagehide retains them. Background construction does not publish the wind service; only the selected asset set activates it. Draw adapters tolerate the period when assets are unavailable during reload.
- **Coverage:** the combat runner now includes torn/fallen trees, outline masks, Beech/Maple, canopy snow and debris pressure. test-combat-environment-architecture.mjs guards the new ownership, collision/catalog, rollback, async cache and resource contracts. check-combat-environment-lifecycle.cjs is the optional production-browser check for five falls, state preparation before drawing, frozen render inputs, teardown/reload, selected-family loading and unused-fir download exclusion. It is separate from Node-only CI.

Validation: final 153/153 Node regressions passed after the reload guards and import-cache refresh. Hidden browser: five simultaneous falls and three seasonal forms in both cut/torn modes; lifecycle and subset checks passed without page/shader errors. Offline regenerated collision differs by at most 0.0000047166 model units (traversal order normalized by piece identity). No new FPS improvement is claimed.

The rejected SpeedTree branch-end fitting experiment is removed from runtime. Its source remains archived under tools/tree-production/branch-breaks and is explicitly marked rejected/deferred. Original detached limbs and the accepted torn trunk/stump remain. The torn-break workflow still awaits user visual acceptance before inclusion in the production workflow.


### Corpse resting placement — 17 November 2026
Death presentation reserves a final continuous world offset, testing size-scaled corpse clearances against existing and still-falling bodies. A bounded nearby search avoids wall crossings, off-map locations and tree cells; confined areas fall back to the death location. Translation and yaw use the existing smooth death clock. Immediate Small/Medium giant-club prone poses retain the 2.4-second impact timing; a displaced victim eases to its resting offset over 600 ms.
Outdoor ground/stream-bed finite differences provide a cached support-plane slope, blended into the actual model quaternion during the fall. Living shared rigs reset tilt. Settled pose capture, shadows and waterline intersection consume the same tilted mesh; terrain revision invalidates the fitted plane. This is a rigid support-plane approximation, not ragdoll articulation over rocks/steps. Corpse clearance uses conservative size proxies rather than exact mesh-to-mesh collision. Corpse placement/slope/waterline focused checks and all 178 combat regressions passed; user visual review remains pending.

### Volumetric fog, chart order and tree yaw — 17 November 2026
Layered mist trial replaced by up to 12 world-anchored local volumes, each integrating a 3D noise density field over 32 ray steps with three self-shadow probes. Shared 32-cubed noise texture; bounded local lights; sky and direct sun separate so cloudiness does not change extinction density. Fog is composited through existing actor painter order: it has real volume integration, but not a unified scene-depth buffer or tree-cast volumetric shadows. Weather checkbox remains the comparison switch. CPU/GPU charts sort descending and render side by side; Volumetric fog has an explicit timing row.
Direct trees use a stable mixed-coordinate integer yaw from 0–359 degrees; cached-image fallback rounds to its available 12 frames. Fall navigation uses the same world yaw. Noninteger tree yaw no longer incorrectly flags a stationary camera as rotating.
Next performance pass: GPU unit outline shape targets are currently cleared/redrawn on every outline call, despite static poses. Cache silhouettes independently from changing occlusion masks. Grass wind is vertex-shader sine work; freezing time alone does not bypass it or remove grass draws. Investigate per-vertex 32-mover loops, overdraw, depth-order batch splits and geometry density before claiming wind is the dominant cost.

### Static outlines and camera-motion grass budget — 17 November 2026
GPU outline entries retain the rendered silhouette separately from the occlusion canvas revision. Static pose/asset/camera/size keys reuse that target during panning; changed angles, animated poses, appearance and target dimensions invalidate it. Camera clones are created only on shape misses. Occlusion signature comparison tolerates floating-point subtraction noise below 1e-8, without freezing occluders. Existing 32-entry target ownership remains bounded; counters expose outlineShapeCacheHits and outlineShapeBuilds.
A camera-motion budget watches the world projection, pan, zoom and viewport. While moving and for 180 ms afterward, grass uses lower ribbon subdivision and at most eight mover interactions instead of 32. Placement, root density, water/snow exclusion and ordinary stationary detail remain unchanged; wind keeps animating. Canopy ribbons use 12 triangles instead of 20 while moving. No extra render pass or frame scheduler.
Production Chrome check: seven outline shape hits and zero builds before/during/after a pan. At the same new view, moving grass used 1,077,456 triangles versus 1,779,600 after detail restoration (about 39% fewer), with 87,883 instances in both. This measures geometry reduction, not a promised frame-time improvement. No rendering errors; 180/180 combat regressions passed. User fog settings untouched.

### Ground-cover attribution and frame pacing — 17 November 2026
Profiler now starts before tree/camera setup, measures GPU/lighting setup, scene queue, unit-shadow preparation, actor ordering/dispatch, cover inputs, water effects, foreground FX, visibility overlays, weather, HUD and diagnostics. Ground cover reports validation, layout, placement misses, sorting, packing, uniforms, deferred flush and submission phases. GPU timer labels split grass, leaves and debris; the chart derives their aggregate. CPU DETAIL offers largest costs or the ground-cover breakdown, bounded to 18 rows. Rolling frame intervals expose median/p95/max and snapshot retains the slowest CPU frame; startup/idle gaps can affect the initial rolling interval window.
Important: ground-cover flush drains previously queued unit draws. Its inclusive CPU total is not grass-only computation. A production scrolling sample measured coverFlush 1.82 ms, coverSubmit .58 ms, coverValidation .16 ms, no layout/packing rebuilds, and residual unattributed .24 ms. Earlier GPU samples showed grass around 2.7 ms and debris around .1 ms. These are local headless observations, not a promised speedup or a diagnosis of the user's hardware. CPU submission is not GPU execution time; nested rows overlap.
Chart snapshots refresh at 5 Hz and dataset export at 4 Hz to reduce instrumentation overhead; timing collection stays per frame. Diagnostics averaged .32 ms in the follow-up sample. Browser checks and all 181 combat regressions passed. Scrolling frame-pacing root cause remains to be established from user-side measurements; the scheduler is uncapped and camera follow is time-based.
Queued next pass: rain particles remain too bright at night; apply appropriate nighttime lighting without conflating that visual fix with this profiling change.

### Ground-cover patch reuse (2026-11-17)
- Grass density, geometry, wind, snow appearance and painter-order rules are preserved. This pass targets CPU layout, not a claimed GPU reduction.
- `cover-patch-cache.mjs` retains filtered world-space placement lists per terrain face. Camera rotation, corpse ordering and visibility changes reuse filtering; sorting/packing still run when painter order changes.
- Patch dependencies: placement source identity, season, snow-shelter revision, grass/debris toggles and local tree exclusion records. Scene/tuning/terrain invalidation clears both placement and filtered caches; filtered cache is bounded to 16,000 faces. Snow shelter revision currently invalidates filtering globally for correctness.
- Conservative spatial buckets restrict tree exclusion/seasonal litter candidates per face and crown ordering candidates per projected grass root. Exact exclusion/ellipse tests remain authoritative; source tree order is preserved.
- Fallen leaf deposits remain dynamic and are appended to retained base patches. Unchanged base patches avoid per-blade filtering and copying when there are no deposits.
- Diagnostics: `coverPatchHits`, `coverPatchBuilds`, `coverRebuild_initial/season/leaves/trees/crowns/rotation/shelter/corpses/faces`; `groundCover.diagnostics().rebuildReasons` records the current rebuild cause.
- Validation: 182/182 combat regressions; new spatial parity test compares 340,600 full-list tree checks with 16,200 indexed candidates and identical exclusion results. Production combat startup: 78,610 cover instances, no JavaScript errors. User owns visual/performance QA.
- Remaining work if necessary: GPU geometry/interaction cost, per-patch mover lists, incremental sorted-buffer assembly. This pass does not eliminate global sorting/repacking when the view rotates.

### Conservative ground-cover draw refinement (2026-11-17)
- Preserve all painter-order draw boundaries and existing density/geometry. Flush queued actors once before each uninterrupted `drawUntil` cover run, instead of repeating a no-op flush for every material in that run. Never merge across actors.
- `cover-range-index.mjs` builds conservative bounds over 128-instance blocks after sorting. Existing draw ranges select only movers whose influence can reach their bounds. No extra draw calls. Preserve mover order, existing 8/32 limits and the original bend formula. Unknown cover types, missing/invalid bounds and unusual mover radii retain the full/original candidates. Shader rectangular rejection skips expensive distance work only outside the influence radius.
- Rebuild range bounds whenever sorted items rebuild. Dynamic mover selection occurs per draw, so moving units cannot leave stale cached influence. New attributes that expand root-space interaction must extend the range-bound contract or use the fallback.
- Counters `coverMoverCandidates` / `coverMoverSelected` are instance-weighted candidate counts, not timings or vertex counts. Isolated production probe with three controlled movers: 246,231 -> 115,694 (53% fewer candidates), 82,077 instances, 99 draws; no JS/shader errors. This is not a claimed 53% frame-time gain.
- Validation: 183/183 regressions, including exact influence inclusion for varied scales/partial ranges, stable mover order, empty ranges and invalid-data fallback. User owns visual QA. No geometry reduction or cross-actor batching introduced.

### Streambed shadow receiver pass (2026-11-17)
- Shared `combat-stream-shadows.mjs` supplies stream-depth remapping to the lightweight tree shadow shader and the projected unit-shadow composite. Previously both composited flat-ground shadows over rendered water.
- Reuses the existing stream RG depth/water texture. Three bounded inverse-projection steps estimate submerged receiver coordinates; source-ray projection maps those coordinates back to the existing planar mask. Tree UV derivatives supply the texture transform; unit masks use the combat view. Depth attenuates coverage with exp(-2.6 * water depth), consistent with the water shader's existing depth falloff.
- No new render passes, shadow geometry or CPU per-vertex terrain sampling. Dry/out-of-field pixels, disabled streams, contact overlays and wall receivers retain the prior path. Shared mask remains planar and reusable; stream changes are read live at composite time.
- This is a visual approximation: it does not separate reflected/refracted light or compute underwater refraction, and sharp/steep banks may need visual tuning. Existing terrain basin presentation uses 10 screen-world pixels per metre, retained here rather than inventing a second vertical calibration. Puddle-only basins are not included in this stream-specific pass.
- Validation: 184/184 combat regressions; focused receiver bindings/camera inverse; production browser toggled stream on/off/on with 366 shadow batches and 195,957 shadow triangles unchanged, no JS/shader errors after fixing a reserved GLSL identifier caught during validation. User visual QA remains pending.

### Giant footsteps on snow (2026-11-17)
- Snow sole-contact events now pass their unit identity to the audio callback. Hill Giants resolve through the shared terrain-step pool and keep the existing heavy footstep sound/volume, rather than switching to snow crunch. Other units retain the existing snow audio; unavailable heavy playback falls back to snow.
- Preserves sole-plant timing, mute/context guards and selected-audio voice limits. Targeted snow/giant/selected-audio tests pass, including giant routing, ordinary snow, mute and fallback.

### Giant tree-seeking stall — continuous collision yaw (2026-11-17)
- Reproduced in a two-Hill-Giant combat: tree search threw `RangeError: Unsupported tree collision orientation 4.7472956958882335`. The tree-hauler catch logged it and ended each turn. Root cause was the earlier arbitrary tree yaw change meeting a collision lookup restricted to 15-degree baked poses; snow audio was unrelated.
- `treeCollision` now accepts finite continuous angles. Exact baked angles retain their original arrays. Other angles match capsule pieces between adjacent poses, align potentially reversed endpoints, blend endpoints and enlarge radii to contain both neighboring baked capsules. This is deliberately conservative navigation, not a new exact collision bake. Cache bounded to 512 entries. Unknown assets/seasons and nonfinite angles still fail explicitly.
- Preserves continuous visual tree rotations, piece identifiers used by log pickup, and the heavy giant footsteps on snow. Regression coverage now includes every whole-degree orientation for every family and the exact reported runtime angle; 185/185 combat regressions pass.

### Expanded attachment fitting range (2026-11-17)
- Position XYZ limits expanded from ±2 to ±20 model units, with existing .005 precision retained. `equipment-position-limits.mjs` is shared by numeric editor/runtime normalization and gizmo readback, preventing one layer from silently undoing another.
- Existing transforms unchanged; future exports preserve the wider offsets. Fit/normalization and persistence tests pass. Separate legacy studio equipment test remains blocked by a stale fixed catalog count (expects 32, current catalog has 39); no catalog entries were changed in this pass.

### Helpless targets and prepared-caster movement (2026-11-17)
- Physical d20 resolution accepts an optional defender. Sleep, held-person and held-undead force a hit before natural-one handling. Melee/missile weapons, small-device attacks and attack-roll spells pass the defender; preview wrappers forward it. Unrelated prone/web/unconscious states are unchanged. Damage, defenses such as Mirror Image, and saving throws keep existing rules. Automatic helpless hits suppress natural-roll audio; ordinary critical damage rules remain.
- Repository caster selection is now reusable from a proposed position. Casters with prepared spells try casting, then a bounded safe movement search for spell range/LOS; short movement retries casting, longer movement ends the turn, no safe path holds position. Traversal avoids opportunity-attack exposure and known hazards. Only exhausted casters fall through to generic melee AI. Target selection remains faction-relative, with allied-area rejection for Sleep/Fireball.
- Regression coverage includes every d20 roll for sleeping/held targets, unrelated conditions, stop-at-casting-position, short-move casting, blocked holding, and exhausted fallback.

Prepared-caster melee fallback (2026-11-17): after no legal immediate spell is found, a visible, reachable sleeping or held enemy allows ordinary melee AI even when unusable prepared spells remain. Empty prepared lists already use melee. This preserves visibility/reach and the sleeping/held automatic-hit rule. Covered by test-combat-caster-positioning.mjs.

Scrolling investigation (2026-11-17): camera positions already fractional, follow is elapsed-time based, combat scheduler uses browser-refresh pacing (fps:0). Canonicalize world-space crown constraints before cover layout snapshots; screen painter order is irrelevant to min-depth grass constraints and previously caused pan-only rebuilds. Real geometry, visibility, season, shelter, corpse and view-angle changes still invalidate. Cover range indexing no longer allocates a temporary validation array per instance. Added profile-combat-scroll.cjs for repeatable pan timings/rebuild reasons and test-combat-scroll-cache.mjs coverage for reorder, fractional pan and real crown edits. Headless pan crown rebuilds fell from 23 to 6 of 70 frames; timing is machine/load dependent, user visual QA pending. No extra frame buffers or image copies.

Scored Workshop caster AI (2026-11-17): combat-caster-ai.js owns tactical spell metadata and pure scoring; repositoryCasterTurn executes bounded (192 examined nodes) turn-level spell/movement/retreat choices. Current evaluators: Magic Missile, Sleep, Fireball, Shocking Grasp, Shield, Armor, Mirror Image, Protection from Evil, and light/serious/critical priest cures. Unknown tactics fall back safely to normal combat. Only currently perceived creatures are scored; proposed destinations recheck LOS/range without revealing hidden targets. Area spells forbid allied casualties by default. Disabled enemies are not Sleep targets; nearby helpless melee has a strong score. Movement requires a concrete cast destination or low-health safer retreat; no endless holding for unusable preparations. Cast legality/effects, consumption and animations remain with existing execution owners. Workshop Spellcasting AI adds role, spending, risk, friendly-fire and opt-in explanation log settings. Last decision/rejections also retained on unit.lastSpellAiDecision. Existing exports normalize to mixed/balanced/cautious/forbidden.

Wizard tactical coverage (2026-11-17): combat-wizard-tactics.js now owns scoring for all 38 combat-enabled wizard entries in the Workshop catalog. See docs/WIZARD_AI.md for purpose table, ownership, bounded candidates, turn-local caches, and extension workflow. Clerical scoring is unchanged. Regression suite: 191/191; visual balance remains user QA.

Wizard scenario tuning (2026-11-17): 16 deterministic rule/turn scenarios plus browser execution of emergency Shield and grouped Sleep. Emergency wizard self-defense below 35% HP uses reduced casting-risk penalty, preventing cornered injured casters from preferring weak melee solely because of the generic risk weight. Decision logging suppresses duplicate same-round explanations. See docs/WIZARD_AI.md for results and repeatable commands.

- Giant corpse landing is a standalone experiment in `corpse-landing-test.html`, with no combat hooks. See `docs/CORPSE_LANDING.md`.

- Giant in-place corpse policy lives in combat-environment-state.js / triggerDeathFx; articulated end-of-clip settling lives in giant-corpse-settle.mjs via Workshop grounding. Existing corpse caching and terrain slope owners remain authoritative. Older-body layering uses orderSurfaceActors; no corpse is displaced.

19 November 2026: Hill Giant boulder combat is owned by combat-boulders.js and combat-boulder-rules.mjs; presentation uses combat-boulder-render.mjs and the existing tree-hauler animation adapter. See COMBAT_BOULDERS.md for house rules, test results and test-map placement scope.

## Standing water contact fringe (2026-11-20)

The existing world-space corpse waterline mask also holds actual posed-mesh intersections for stationary living units. Skin deformation is evaluated before intersecting the water surface; separate legs retain separate contours. Walking units are excluded using walkPresentation, and their records are discarded immediately so stopping samples the new stance. Fled units, dry surfaces, and fully submerged meshes produce no contact boundary. Root/pose, placement and water revisions invalidate the cached intersection; unchanged standing poses reuse it. No additional render pass or animation loop is introduced.

Contact fringe distance scaling changes from 2.0 to 1.25 (60% wider), and its maximum foam blend rises from 0.30 to 0.48. Shoreline-only foam retains its previous width and blend. Existing walking splash/ripple behavior is unchanged. Focused automated checks cover separated legs, posed skinning, stationary reuse and walking/stopping transitions; visual acceptance remains with the user. Local only.

### Corpse crop correction (20 November 2026)
Direct dead-unit submissions now use the existing expanded model crop (three times the standing frame in both dimensions, same center and anchor), throughout death and settlement. The prior standing-frame crop cut prone bodies at certain view angles, including cached corpse images. Model size, pose, camera projection and terrain placement are unchanged; ordinary living units retain compact bounds. Actual Orc Warrior death-clip geometry was checked at 11 times per clip and 24 angles (528 combinations): 164 exceeded the old frame; all fit the expanded crop (maximum normalized extent 1.6053, new limit 3). Regression covers dead-unit bounds and unchanged living bounds. Audit: work/corpse-crop in the Adventure Party Development workspace.

### Combat review fixes — 24 November 2026 (local)

- Ground cover does not submit retained batches when the current frame has no eligible floor/settings or no prepared instances. Cached placements remain reusable when grass returns. Covers grass-to-indoor/empty transitions, scene changes and toggling without changing vegetation density or appearance.
- GPU timing drops pending/current query handles and old history on context loss. The renderer explicitly notifies the profiler on loss/restoration; restoration reacquires the optional timing extension. Invalid pre-loss queries cannot fill the pending queue permanently. Rendering continues when the extension is unavailable.
- Added test-combat-ground-cover-lifecycle.mjs and test-combat-gpu-performance.mjs. Focused checks passed; Node 24 combat regression discovery passed 242/242. GPU recovery was tested with a context-generation mock, not a live hardware context-loss test. User visual QA remains pending. Local only; no push or publication.

### Combat graphics baseline — 24 November 2026 (local)
Added scripts/benchmark-combat-graphics.cjs and a fixed 40-tree fixture. See docs/COMBAT_GRAPHICS_BENCHMARKS.md and docs/benchmarks/combat-graphics-2026-11-24.json. Five production-renderer presentation workloads, two repeats, 1,800 sampled frames; zero page errors and unchanged runtime source fingerprint. Explicit startup snow reset, actual coat sampling, phase-specific GPU diagnostics, and isolated browser contexts. No rendering behavior change or publication. User visual QA remains separate.



### R238C473: startup ownership and regression coverage (2026-11-29)

Quick Command tests are discovered by the combat runner, including movement chaining; the CI coverage guard requires both existing Quick tests. Avoid maintaining a separate manual CI list for this family.

A startup owns shared-state changes only while its generation and launcher cancellation predicate remain current. Check ownership immediately after every asynchronous preparation/import and before selecting shared tree assets. Capture the new game before awaiting boulder preparation, then verify its identity before initializing obstacles. An obsolete startup must return false without replacing or disposing a newer startup's assets. scripts/test-combat-session-asset-race.mjs reproduces that disposal race using the production initializer and asset cache; scripts/test-combat-runtime.mjs covers all launch routes and existing cancellation behavior.

Remaining audit work: explicit lifetime/reference ownership for temporary registered combat appearances; generated dependency versioning and cached-browser startup coverage; cancellable, responsive path search. These are separate follow-up changes, not completed by this checkpoint.


### R238C474: temporary appearance registration ownership

combat-appearance-registry.js owns temporary registry/pose/sprite-metadata references. Combat-generated sets no longer enter the permanent pixel-editor asset array; getPixelEditorAsset retains a temporary lookup for render dimensions and anchors. Authored Studio registrations remain permanent and cannot be demoted by combat reuse.

Pruning runs on registration, appearance assignment and encounter replacement, never per frame. It protects all current units including corpses, selected/default Studio sets, and keeps at most 24 unused temporary registrations. Removed registrations can be recreated from the existing appearance cache. This bounds registry retention independently of the 24-set appearance cache; it is not a byte-based GPU memory budget. Shared GPU assets retain their existing ownership/finalization behavior; no forced texture disposal was added.

Tests: test-combat-appearance-lifetime.mjs exercises production registration with 100 temporary appearances, active corpse/live/default pins, promotion, encounter replacement and re-registration. Existing directional sprite tests include the registry owner and explicit outline/facing/boulder fixture dependencies.

### R238C475: generated runtime module versions

The main index.html import map canonicalizes local modules and historical query-string aliases to one content-derived build URL. A change anywhere in the runtime JS/vendor graph invalidates the complete graph, including parent imports. Classic script order and shared state remain unchanged. The content hash is independent of line endings and locale; candidate revision remains a separate user-facing identifier.

Workers do not inherit document import maps. The build copies the two existing snow/grass worker dependency graphs into js/generated-workers and rewrites their imports to the same build token. Edit original source files, never generated copies. runtime-worker-url.mjs selects these copies for versioned game clients and original sources for unversioned standalone labs/Node tests. Worker dependencies requiring asset-relative fetch/import.meta are rejected until explicit relocation support is added.

After source edits, run `node scripts/build-runtime-versions.mjs --revision <nextCandidateRevision>`, then `node scripts/build-runtime-versions.mjs --check`. Commit index.html, js/runtime-version-manifest.json and generated workers with the source change. CI rejects stale outputs. New imports should use ordinary relative paths; existing historical aliases are retained for compatibility. Published release metadata is not advanced by this command. This covers the main index game, not independent lab HTML pages or non-JavaScript assets. Deployment should revalidate HTML and publish generated outputs together with source files; this is cache invalidation, not atomic deployment or retained immutable release snapshots.

Validation includes deep-leaf invalidation, canonical alias identity, worker dependencies, subpath URLs, line-ending stability and a real browser immutable-cache test: unchanged reload requests zero JS files, then a leaf-only edit updates main-thread and worker values without clearing cache. Full combat regressions and actual combat/flail startup remain separate checks.

Validation result (29 November 2026): 271/271 combat regressions passed; loader and CI guards passed; isolated Chrome warm-cache and production combat/flail startup checks passed. Local R238C475; no push or publication.

### R238C476: intermittent Quick Command freeze investigation

Preserved Firefox R238C475 session 1795956160860-cqhs7v: Carl completed (2,0) -> (3,0) in 632 ms, then the last delivered snapshot began quick-target at 31,715 ms. No exception or worker failure was delivered. The ordinary receiver sender is throttled to 500 ms and suppresses sends while busy; absence of a nested pathfinding start is not proof it never began. Original indefinite freeze remains unconfirmed.

Local-only checkpoint beacons now identify filtering, candidate IDs/positions, target reach/path, path search progress, reconstruction, completion and Quick return. Progress is sampled every 256 nodes and at least 250 ms apart. The separate /checkpoint receiver stores the last 64 ordered records for each of eight sessions under diagnostics/checkpoints; ordinary full snapshots remain separate. Payloads are capped at 8 KiB and delivery is best effort. No timers, waits, path rules or rendering changes were introduced. The existing receiver must be restarted after receiver edits (done for this local pass).

check-combat-freeze-checkpoints.cjs proves a checkpoint reaches disk during a controlled three-second browser main-thread block, then exercises production Quick choices across water positions x=0 through 6. Isolated Chrome passed (2-39 ms per selection); the prior all-targets-unreachable stress probe took 467-523 ms with the water cache. These are not a reproduction or fix of the reported intermittent Firefox lockup. User must load R238C476 for new instrumentation; an already-open R238C475 page cannot acquire it automatically.

### R238C477: generated-worker output ownership

The runtime builder removes obsolete worker copies when dependencies leave the worker graph. Cleanup is confined to regular .mjs files bearing the generator ownership header in js/generated-workers; source files are preserved. An unowned orphan or symbolic-link output directory fails the build rather than being removed. The --check/CI path detects obsolete outputs without mutating them. Tests cover graph shrinkage, original-source preservation and refusal to delete handwritten files. Focused generator, warm-cache browser, loader and CI checks passed. Freeze checkpoints remain enabled; the intermittent crossing freeze remains unresolved. Local only.

Next architectural work remains explicit shared GPU asset lifetime/budgets and cancellable path search. These require separate ownership and behavior tests; generated module versioning is complete for the main game scope.

### R238C478: shared direct-unit GPU resource ownership

combat-shared-resource-owner.mjs owns reference counts for direct-unit geometry, shadow geometry, materials and textures. Each tracked mesh leases each resource once, even when it occurs in several material slots. Finalizing one mesh cannot dispose a resource retained by another tracked mesh. Texture borrowers retain lifetime without acquiring disposal ownership; exclusively external textures are never disposed by this owner. Release is idempotent and the finalizer token never references its target mesh. Restored poses, captured poses and corpse snow shells use the same owner.

This corrects per-mesh disposal of shared resources. Production release still follows mesh finalization; the explicit release API is provided and tested but is not called on appearance-cache eviction because cached frames, current units and corpses can share those assets. This is not a deterministic GPU memory budget or a fix for the intermittent crossing freeze. No gameplay, visual policy or cache capacity changes.

Validation: 272/272 combat regressions passed; real Chrome combat startup with the prepared Orc/flail graph passed. R238C478 remains local and unpublished.

### R238C479: deterministic parsed-source cleanup and memory budget

combat-model-source.mjs now uses combat-budgeted-asset-cache.mjs: at most eight unused/retained source entries within a 128 MiB estimated payload budget. Each pending/active clone operation acquires a source lease; leased sources can temporarily exceed the budget and are never evicted. Releasing the last lease immediately trims least-recent unused entries. Oversized sources are usable during cloning but are not retained afterward. Failed loads are removed and retryable. clearUnusedCombatModelSources explicitly releases ready, unleased cache entries; combatModelSourceCacheStats reports limits, leases, estimated bytes and automatic eviction count.

Model clones no longer return source parser or shadow-pack references. Their public result contains their independent scene/scenes and cloned animations. This prevents the clone result itself retaining the original loader graph after cache eviction. Geometry, material and texture disposal is deduplicated. Decoded images are never closed: clone textures may still share those pixels.

Accounting includes unique geometry backing buffers, morph attributes, texture pixel payload estimates, animation tracks and shadow numeric arrays. It is not total JS heap or measured VRAM and excludes parser/object overhead and driver allocations. The budget covers the parsed source cache only; it does not cap active appearance rigs, corpse resources, GPU render targets or all application memory. Deterministic disposal of those requires their own leases and remains separate work.

Validation: isolated Chrome combat/source-clear check passed, removing eight source-cache entries (112,084,358 estimated bytes) while live cloned equipment received zero disposal events and combat drew without page errors. Focused tests cover leased sources, shared concurrent loads, byte/count budgets, LRU, explicit clear, oversized sources, failure/retry, deduplicated estimates and disposal.

### R238C480: Quick Command no-progress loop

Captured Firefox R238C479 session 1795957602948-v6cfy0 has successful quick-complete/path results repeatedly at Carl (3,0), reaching checkpoint sequence 6314 by 48,376 ms after the last completed move at 46,871 ms. This disproves the earlier inference that target selection itself never returns. Full snapshots were starved while the independent checkpoint requests still arrived. Evidence is preserved under diagnostics/preserved-water-freeze/20261129-080801.

runQuickCommandPlayerTurn awaited tryPlayerMove but did not check whether the unit advanced. Movement rejection returns an already-resolved promise; the retry chain can indefinitely starve browser tasks. A fractional water step exceeding the remaining move allowance reproduces this with the production functions. Other rejection gates can trigger the same defect; the captured session does not record the exact rejection reason.

The Quick turn now ends once when movement returns with unchanged coordinates, after checking existing cancellation/turn guards. A quick-no-progress checkpoint captures movement budget and position. Valid movements retain continuous timing. Regression tests execute actual tryPlayerMove for insufficient fractional water movement, occupied destinations and active reactions, and retain the existing successful Carl/friendly-MOB movement-chain checks.

### R238C481: reuse pose transforms in the body pass

sampleDirectPose finishes by updating the rig's world transforms. executeDirectUnitCommand previously forced the same hierarchy update again before footfall/contact sampling even when nothing had changed. It now reuses those transforms, retaining the second update after boulder capture or first-time corpse snow geometry preparation. Ordinary Workshop units no longer advertise a no-op captureBoulder callback, allowing them to use this path. Shared rigs still sample when their queued command executes; no per-actor pose snapshot cache, animation cap or quality reduction was introduced.

bodyTransformTraversalsReused counts saved root traversals in the existing profiler. adventurePartyReusePoseTransforms=false enables the previous path for paired profiling. scripts/profile-combat-pose-transforms.cjs alternates both modes in one combat scene and measures completed frames rather than queued draw() calls. 274/274 regressions passed; runtime profiling recorded no page errors. User visual QA remains separate. Local only.

Paired Chrome measurement (same idle battle, two repeats per mode, 40 sampled frames per repeat): transform update calls 10,295 -> 8,388 per completed frame (1,907 fewer; 16 redundant root traversals avoided). Models Total averages: baseline 2.4875/2.4325 ms, reuse 2.3400/2.1725 ms; combined 2.46 -> 2.26 ms, approximately 8% in this scenario. This is a small CPU submission improvement, not an established gameplay FPS gain.

### R238C482: prepared transforms for animated shadow snapshots

snapshotGpuCaster accepts an explicit transformsReady option; default callers still update the hierarchy. Direct-unit liveShadow opts in after sampleDirectPose has updated world matrices, except boulder-capable assets whose capture callback can mutate the hierarchy afterward. Camera updates and bone-palette copying remain authoritative. Shared rigs can still be posed for subsequent actors without changing queued shadow data. Standing snapshot caches and shadow geometry/quality remain unchanged.

The new regression compares full and prepared paths for changed root/bone poses and verifies exact snapshot equality, immutable queued palettes and default-caller updates. 275/275 combat regressions passed. The local A/B override adventurePartyReuseShadowTransforms=false restores the original traversal; shadowTransformTraversalsReused counts avoided root updates. The paired profiler uses valid walking presentations and requires completed render frames.

Paired Chrome walking-pose workload, same scene, 40 measured frames per mode repeated twice: baseline transform calls 25,916/frame; prepared path 23,573/frame (2,343 fewer, 19 root traversals reused). Unit Shadows baseline 2.680/3.538 ms; prepared path 2.402/2.430 ms. Baseline timing varied considerably, so do not present a precise general FPS gain. No page or recorded diagnostic errors in the final run. Earlier two-frame sampling mixed changed poses with cached frames and was excluded from the timing conclusion. R238C482 local only.

### R238C483: animated shadow palette storage reuse

Projected shadow submission can reuse an equal-sized palette texture from an earlier frame for a new immutable bone snapshot. Palettes already used in the current frame cannot be recycled; multiple actors/lights retain independent correct data. Unchanged snapshot identities retain their original texture. New poses still upload their data; unused texture records are released at pass end, and differently sized skeletons require matching storage. The A/B override adventurePartyReuseShadowPalettes=false restores allocation per new snapshot.

Regression coverage exercises actual projected-shadow submission with multiple actors, changed poses, matching/mismatched sizes and unused disposal. Paired Chrome walking-pose workload: 19 new palette textures/frame -> 0 after warmup (19 storage reuses). Unit Shadows baseline 3.2275/3.6775 ms versus reuse 3.4675/3.4325 ms: effectively unchanged average (~3.45 ms). Keep this result characterized as reduced allocation churn, not demonstrated FPS improvement. No browser page or diagnostic errors in the final profile. Existing shadow projection/quality is unchanged. Local R238C483.

### Unit Shadows cost breakdown after R238C483

scripts/profile-combat-shadow-sections.cjs measures 80 completed frames each for the same 19-unit idle and synthetic walking-pose scene, with scoped wrappers restored afterward. Final Chrome run: idle Unit Shadows 1.184 ms, pose/snapshot 0.770 ms (19 calls), queueModel 0.050 ms, projection/submission 0.119 ms; walking Unit Shadows 3.667 ms, pose/snapshot 2.189 ms (19 calls), queueModel 0.059 ms, projection/submission 1.172 ms. Snapshot copying itself was 0.285 ms of the walking pose/snapshot figure. These are nested CPU elapsed costs, not independent additive GPU timings or a gameplay FPS claim. No diagnostic errors were recorded.

The next substantial target is pose preparation (about 1.90 ms excluding snapshot copying in the walking workload), followed by projection/submission. Queue construction and further palette-allocation cleanup are comparatively small. Reusing an actor pose between passes must preserve immutable actor-specific state because other actors mutate the same live rig between shadow and body submission. This profiling pass makes no runtime changes; build remains R238C483.

## R238C484 — frame-local prepared body poses (2026-11-29)

Animated, living Workshop actors with ordinary equipment can reuse their shadow-prepared pose for the body draw. `combat-prepared-pose.mjs` owns a WeakMap entry per actor, keyed by completed-render epoch, exact facing frame, width, walking time, ammo and aim identity. It captures local/world transforms, visibility and morph weights into reusable Float64 buffers. Body rendering swaps the actor snapshot onto the shared rig synchronously and restores the previous rig in `finally`, including `workshopPoseKey`; the mixer and controller caches remain untouched. No rig cloning, worker transport, animation throttling or gameplay timing changes.

Idle actors retain existing shared-idle sampling rather than paying snapshot costs. Death/corpse transitions, procedural flails, tree/boulder controllers, embedded arrows, changed attachment hierarchies and mismatched frame inputs fall back to normal sampling. This is deliberately not universal pose reuse. Independent per-actor shadow palettes remain immutable. `adventurePartyReusePreparedPoses=false` disables the path for comparison.

Validation: focused real-Three regression covers different actor poses, visibility/morphs, exceptions, frame/facing/width/death/topology invalidation. `check-combat-prepared-poses.cjs` verified seven actual eligible Workshop rig instances against independent sampling, including the subsequent shared sampler state. User visual QA remains separate.

Latest isolated Chrome alternating A/B run (`profile-combat-prepared-poses.cjs`, same synthetic walking scene): pose evaluations 41 -> 31/frame, nine body pose reuses, transform visits 25,460 -> 20,381. Body CPU averaged 3.381 -> 2.595 ms; Unit Shadows rose 3.399 -> 3.730 ms due to snapshot capture; combined cost fell 6.780 -> 6.325 ms (~0.46 ms). This is a modest CPU saving, not a guaranteed FPS gain or Firefox measurement. Earlier full-copy prototype erased the savings; final swap loop avoids its extra undo capture and per-node temporary arrays. Test fixture changes between launches can change eligible actor counts.

Final validation: 277/277 combat regressions passed; runtime graph freshness and git diff whitespace checks passed.

## R238C485 — local waterline invalidation (2026-11-29)

Production water samples now identify fixed stream water versus rain-filled basin depth. Direct-unit waterline revisions separate terrain revision from basin level. The per-unit waterline cache retains these classifications with its posed vertices: level-only changes never resample terrain, stream-only footprints keep their existing record, and dry basin footprints keep theirs until their lowest local flooding threshold. Retaining record identity also avoids needless waterline mask redraws. Mixed stream/basin intersections use the unchanged exact basin formula; pose, movement, terrain and vertical corpse-settling invalidation remain intact. Unknown samplers keep the previous full-resampling fallback.

This pass changes waterline calculations only. Snow/water mask uploads, rain sprites, ripple shaders and rendered-corpse image retention are not optimized here. No worker or asynchronous visual lag was introduced.

Regression coverage compares optimized segments with full resampling through rising and falling water across stream-only, dry, flooded and mixed footprints; verifies mask-record identity, terrain edits, movement, pose changes, generic samplers and mixed-bank corpse settlement.

Isolated Chrome comparison: scripts/profile-combat-waterline-invalidation.cjs alternates classified versus unclassified samples in the same scene, clearing waterline records between modes. It deliberately advances water level on EVERY frame (normal accumulation updates at 4 Hz), measuring affected-frame spikes. Two baseline runs: 431,566 terrain queries/frame and Models CPU 56.604 / 57.272 ms. Optimized runs: zero repeat terrain queries and Models CPU 2.548 / 2.410 ms. Fifty measured frames per mode after warmup; no recorded runtime errors. These are water-change-frame costs, not a claim of continuous 55 ms/frame improvement or a confirmed Firefox fix.

## R238C486 — retained snow/water masks (2026-11-29)

Snow coat coverage now retains its RGBA accumulation-limit mask. Water eligibility changes update four bytes per changed texel and coalesce bounded per-row dirty spans. Scene/size/shore-limit changes still rebuild the full field; ordinary rain-level changes no longer copy and scan it. The original accumulationLimits getter remains a reference/compatibility path; rendering consumes takeAccumulationLimits(). Worker deposit state invalidation remains unchanged.

The renderer defers mask construction, upload and masking draws while the GPU snow target is known empty. CPU flooding eligibility and mutation revisions continue updating, and the mask is synchronized before deposits or fill use it. Partial DataTexture update ranges use the bundled Three r180 API; more than 128 dirty rows fall back to a full upload of existing bytes to bound driver calls. Masking draws use the changed bounding rectangle via a temporary render-target scissor, restored in finally. This does not move work into a new worker or change snow/water appearance.

Correction to the initial audit: the snow target starts at 1024 square but scene sizing can grow it to 4096 square. A full RGBA field can therefore be 64 MiB, not merely 4 MiB.

Validation: test-combat-snow-water-mask.mjs compares retained bytes with the original full-field result across flooding, receding water, coalesced pending changes, shoreline limits and resize. check-combat-snow-water-mask.cjs performs actual WebGL readback for fill, depth changes, flood/recession, subsequent natural snowfall and untouched dry banks. The empty-snow fixture recorded zero mask uploads/draws; a localized flood uploaded 49,152 bytes instead of 1,048,576 bytes. Broad-change fallback remains intentional.

Repeated isolated Chrome rain profile saved in docs/rain-profile-r486.json. With rising water restored, GPU setup averaged 0.08 ms versus 2.83 ms in the earlier R484 audit; total frame average was 9.96 ms versus 15.22 ms, but that total comparison includes BOTH R485 waterline and R486 mask changes and different generated scenes. A transition spike of 418 ms remained during the no-ripple phase, and 136 ms during the fixed-water transition. This reduces steady accumulation overhead; it does not establish that all startup/transition hitches or the user's Firefox episode are fixed. Production remains local, no push.

## R238C487 — reuse animated poses for hidden outlines (2026-11-29)

Hidden GPU outlines now borrow the same per-actor, same-frame prepared pose used by shadows/bodies. The availability probe does not swap transforms. Borrowing occurs inside the silhouette callback, AFTER pending body draws flush. Existing frame/width/animation-state/topology checks and finally restoration preserve independent actors; ineligible flails, corpses, attachments and tree interactions retain normal sampling. Stationary silhouette caching and the actual outline shader remain unchanged. No new worker or retained render target. Toggle adventurePartyReuseOutlinePoses=false for isolated comparisons.

Validation: combat regressions 279/279; repeated pose borrowing and non-mutating availability checks; isolated Chrome profile-combat-outline-poses.cjs alternates disabled/enabled twice, with all units walking. Six outline pose reuses/frame reduced Workshop pose evaluations from 26 to 20 and transform visits from 17,413 to 14,113. Outline CPU: disabled 1.820/1.542 ms, enabled 1.055/1.137 ms. No recorded runtime errors. Synthetic fixture, not a Firefox FPS guarantee.

Live-asset audit: combat-model-source.mjs clones geometry per mesh and materials/textures per model load, plus animation clips. Its 128 MiB budget applies to retained parsed sources, NOT the live clones. Independently mutable rigs/controllers must remain separate. Before sharing geometry, account for downstream mutations such as combat-weapon-flame.mjs adding flameBlade attributes and shadow-geometry registration, and ensure shared-resource ownership survives source-cache eviction. Next memory pass should measure live geometry/texture bytes by appearance, then introduce immutable sharing only where ownership and mutation tests prove it safe. No live-resource sharing was introduced in R487.

## R238C488 — live appearance memory inventory (2026-11-29)

adventurePartyDirectUnits.memorySnapshot() provides an on-demand inventory of registered live direct-model groups, including prepared poses and Workshop appearances. Weak references avoid retaining groups/clips. Geometry includes registered shadow LODs; animation tracks, skeleton palettes, decoded images and texture-object storage estimates are separate. Per-row figures can overlap; unique totals deduplicate resource identities. This is not heap/VRAM measurement: source cache, render targets, JS overhead, unregistered assets, driver texture sharing and compression are excluded. No per-frame traversal was added. scripts/profile-combat-live-memory.cjs saves docs/live-memory-r488.json from an isolated real combat startup.

Initial fixture: geometry 8.22 MiB, animation arrays 24.97 MiB, skeleton palettes 0.026 MiB, decoded images 109.59 MiB. Four prepared groups each reference about 101 MiB of decoded images, but these images are shared, not four independent decoded copies. Texture-object estimate is about 637 MiB including mipmaps; it MUST NOT be presented as actual VRAM. Two Orc appearances each hold 9.77 MiB of animation arrays, the Archer 5.43 MiB. Scene rosters can vary.

Sharing assessment: preserve independent mixers/actions, skeletons/bones, morph weights, mutable material uniforms and flail controllers. Decoded images already share identity. Next candidate is immutable animation time/value arrays after track binding and root-travel correction; track objects/names must remain private because names contain rig UUIDs, and grounding mutates values during preparation. Exact post-preparation equality and no-later-mutation tests are prerequisites; identical byte counts alone do not prove duplicate contents. Geometry sharing needs copy-on-write for flameBlade and other geometry edits plus ownership-aware disposal. Texture-object consolidation needs sampler-state and source/driver-sharing verification first. This revision measures only; it does not change resource sharing or animation behavior.

Validation: 280/280 combat regressions; focused shared-geometry/material/image/clip accounting and duplicate registration test; real Chrome combat startup inventory without page errors. Local build only.

## R238C489 — identical prepared animation arrays (2026-11-29)

Workshop clips now intern numeric time/value arrays AFTER per-rig track binding and root-travel correction, BEFORE mixer.clipAction creates interpolants. Track objects, UUID-bound names, clips, mixers, actions, loop state, timing and bones remain private. Hashes only select candidate buckets; typed-array class, length and exact bytes determine sharing. The pool uses weak array references and bounded metadata (8192 entries); eviction changes no active track. No per-frame hashing or sharing work. Any future editor or preprocessing step that mutates published arrays must clone them first; the existing later flail/aim/grounding playback paths mutate rig/controller state, not clip payloads.

Measured isolated combat startup: unique animation arrays 26,183,288 -> 18,153,904 bytes (24.97 -> 17.31 MiB), saving 8,029,384 bytes / 7.66 MiB / 30.7%. Other inventoried resource totals unchanged. Reports: docs/live-memory-r488.json and docs/live-memory-r489.json. These are retained numeric payload savings, not FPS gains or a total process-memory measurement. Metadata eviction and differing corrected tracks mean not every equal-looking appearance shares every array.

Validation: 281/281 combat regressions. Focused test forces hash collisions, verifies unequal values stay distinct, separate rig UUID bindings, independent mixer times, pause/stop/LoopOnce completion, unchanged sampled values and safe metadata eviction. Isolated Chrome real-combat memory run completed without page errors; production rig pose-isolation check also run. Build R238C489, local only.

## R238C490 — identical Workshop body arrays (2026-11-29)

Workshop body geometry shares byte-identical numeric CPU payloads immediately after model loading and before equipment attachment. Index, ordinary attributes and morph attributes are eligible; interleaved/instanced attributes are excluded. Exact typed-array type, length and byte comparison uses the bounded weak interning pool introduced for animation arrays, with a separate pool. Geometry and BufferAttribute objects remain private, preserving independent GPU buffers, disposal, bounding boxes and extra shader attributes. Skeletons, bones, morph weights, mixers and actions remain independent. This reduces CPU payload memory, not GPU allocation or draw calls. Equipment, prepared Carl poses and shadow LOD payloads are outside this change.

Existing body consumers read the numeric data; appearance changes material state, animation changes bones/morph weights, corpse snow adds a private attribute. Any future in-place geometry edit must call makeBodyGeometryArraysPrivate(geometry) first or clone the geometry. The helper copies numeric arrays and marks attributes dirty. No per-frame hashing, traversal or new worker. Sharing reports are weakly held per body and available through the on-demand memory inventory.

Measured disabled/enabled isolated combat startups, saved as docs/body-memory-r490-before.json and docs/body-memory-r490-after.json: two Orc appearances have 1,507,610 bytes of identical body arrays. Unique geometry payload 8,619,640 -> 7,112,030 bytes (8.22 -> 6.78 MiB), saving 1.44 MiB. Animation/image/texture/skeleton payload totals unchanged. Archer body had no duplicate in this fixture. These are payload estimates, not whole-process memory or FPS claims.

Validation: focused real-Three test checks separate bone poses and morph weights with shared position arrays, separate BufferAttributes and geometry, independent disposal, independent added attributes, and detach-before-write. Full combat suite and production Workshop pose-isolation browser check run. Local build R238C490; not pushed.

## R238C491 — Workshop map usage and actual GPU sharing audit (2026-11-29)

User excludes Carl from optimization. Added on-demand snapshotWorkshopTextureUsage(renderer) to the live-memory module; it inspects only registered Workshop groups (those with clips), reports material map slots/dimensions/settings, source identity and actual renderer.properties texture handles. No material, texture, appearance or allocation policy was changed. No per-frame diagnostic work. Script scripts/profile-combat-texture-sharing.cjs captures the actual active renderer through a temporary Mesh.onBeforeRender hook in an isolated browser and restores the hook in finally. Saved evidence: docs/workshop-texture-audit-r491.json.

Observed 22 texture objects, 17 Sources, 17 uploaded GPU allocations. The two Orc appearances already share GPU handles for body color, packed roughness/metalness, and the shield color/normal/packed maps. Repeated roughnessMap/metalnessMap slots point to the same texture and allocation. Bundled Three caches allocations by Source plus wrap/filter/anisotropy/format/type/mipmap/alpha/flip/alignment/color-space state, reference-counting texture ownership. Consolidating cloned texture objects would not remove those already-shared allocations and could couple mutable settings.

Map sizes: Archer body color 1024 square, body packed material 64 square; quiver color/normal/packed material each 512 square; Orc body color 512 square and packed material 64 square; shield/axe maps 128 square; flail color maps 128 square. A 3x3 bow palette is negligible. Allocated-image RGBA plus approximate mip-chain estimate is 11.46 MiB for these Workshop textures only, NOT measured VRAM. No clearly unused map was identified from slots/material factors. Sampling/upload optimizations require further pixel or shader profiling; no visual-quality reduction or speculative removal applied.

Validation: isolated actual combat startup/render, no page errors, nonzero uploaded handle inspection, existing memory-accounting regression, runtime graph check and git diff --check. Local R238C491, not pushed.

## R238C492 — body/shadow submission audit and outline mask rejection (2026-11-29)

Body submission already batches non-overlapping units into shared composite targets, but each unit still renders its own rig with independent uniforms/camera. Projected shadows already submit mesh parts together per light; GPU draws still occur per part/material group. Removing those remaining submissions safely requires a larger renderer change that respects actor ordering and independent pose snapshots.

Hidden-outline shader now samples obstruction coverage first and discards only coverage <= 0 before center/12-neighbor silhouette reads. Previously those fragments performed all reads before producing zero opacity and being discarded. Fractional coverage, outline radius, color and opacity equations are unchanged. This reduces potential fragment texture work outside obstructions; no CPU/FPS or GPU-time improvement has been established.

A cross-unit stationary-silhouette cache was implemented and tested, then REMOVED after alternating isolated Chrome comparisons showed zero shared hits in the warmed fixture and no repeatable CPU improvement (disabled outline 0.633/0.517 ms; enabled 0.540/0.630 ms). Existing per-unit caches were already effective. No extra cache or retention policy remains from that experiment. Animated poses and gameplay remain unchanged. Local build only.

## R238C493 — universal navigation water-cost worker (2026-11-29)

This is the first shared navigation worker stage, NOT a migration of target selection or the complete path search. All units already use computeCombatWaterStepCost; it now consumes an immutable worker-prepared edge-depth field when ready. No species/controller filter. Manual/reachable movement, Quick Command, AI, rotating footprints and special movers retain their existing rule owners, including hazard knowledge, remembered target positions, occupancy, walls, debris and reaction checks. Height/enlarge thresholds and facing-specific footprint offsets are applied at query time, so those changes never require actor-state snapshots. The current behavior uses permanent channel water, not rain puddles; that rule is unchanged.

The worker uses the same bilinear channel sampler, exact nine-point edge sampling and polygon overlap priority/epsilon as the authoritative path. Depths are Float64. Conservative bounds around positive water texels reject provably dry edges; wet edges are not approximated. The owning thread copies the immutable stream field and space polygons only when the scene/water revision, space-array identity/length, grid extent or hex scale changes. Space geometry follows the existing whole-array replacement contract. A 16-hex margin accommodates footprints; out-of-field, fractional or non-neighbor queries use the original calculation. At most 65,536 grid cells are prepared; larger requests fall back.

Client holds one generation and one result. New context immediately discards old data and terminates superseded work. Ready handshake separates worker startup from processing timeout; unavailable/error/timeout paths continue synchronously using existing rules. Posting errors are caught. Renderer disposal terminates the worker and unregisters its telemetry. No new animation loop or awaited movement request; only worker preparation is asynchronous, so no delayed route can execute against changed occupancy. The shared telemetry name is Navigation water field. globalThis.adventurePartyNavigationWorker=false disables queries/prewarming for comparisons.

Validation: test-combat-navigation-water.mjs performs 2,178 exact comparisons across single/elongated/seven-cell footprints and all six edge directions, height thresholds, indoor/outdoor overlap and unsupported-query fallback. Client regression covers stale replies, context invalidation, failure and teardown. Browser check-combat-navigation-worker.cjs loads actual combat, compares 450 queries in alternating modes, compares complete player/ally/enemy paths, changes stream level, checks immediate fallback and the rebuilt result. Latest artifact docs/navigation-worker-r493.json: 120 ms worker compute, 131.7 ms job round trip, 508,896 result bytes, 3,808 edges sampled; 450 warmed query batch 1.0 ms original vs 0.2 ms worker-backed (earlier batches include warmup). No whole-frame FPS improvement claimed. Source sampling remains the fallback while preparation runs. Runtime graph includes generated navigation worker dependencies.


## R238C494 — shared asynchronous unit navigation

- `combat-navigation-search.mjs` owns candidate ordering, pose-aware and risk-weighted search queues, movement budgets and guarded path reconstruction. `combat-navigation-planning.js` adapts the existing game rules; `combat-navigation-planner-client.mjs` owns one planning worker per combat session, shared by every controller/unit type. The R493 water-field worker remains separate. No worker is created per unit.
- Quick Command target selection, ordinary melee pursuit, closest reachable pursuit and ranged firing-position planning now await the shared planner. The adapters preserve player versus mob policies, target visibility/memory, R222 perception-aware occupancy, route-first detours, full-footprint legality, facing, water costs, hazard/reaction costs and legacy tie ordering. Execution still validates each actual movement. Quick Command's rejected-move/no-progress exit is unchanged.
- Workers retain no live game objects. Existing main-thread functions answer rule queries in nearby batches (up to 128 positions, with a 4 ms scheduling target; an individual rule evaluation can overrun). Only explicitly position-only queries are prefetched. The closest weighted score adds accumulated route cost in the worker. Per-candidate reply caches reset at 8192 entries and are released on completion/cancellation. Arbitrary callback searches use demand evaluation instead of speculative calls.
- Session, turn, units, effects, water, architecture and debris changes invalidate replies. A changed battlefield can retry planning at most three times without replaying prior actions; changed turns and Quick Command cancellation abort. Session replacement/page exit disposes the planner. Worker startup/runtime failures use the same search engine with cooperative main-thread yields. Rule errors propagate to the existing error logging rather than silently leaving a turn pending.
- This is a partial CPU offload, not a claim that all movement logic is now worker-owned: collision/LOS/hazard rules, movement execution, the synchronous manual movement overlay and specialized tree/boulder/spell tactical scans remain on the main thread. Those have not been rewritten or given different movement rules.
- The first one-message-per-node prototype was rejected after measuring 1–3 second decisions. Batched planning measured approximately 80–150 ms in isolated headless Chrome for the tested choices (including startup), versus roughly 6–30 ms synchronous. The gain is shorter uninterrupted main-thread work, not lower total decision latency or a demonstrated FPS increase. Navigation plan time, main-thread rule time and maximum rule batch time are exposed in the existing performance overlay and worker telemetry. See `docs/navigation-planning-r494.json` for the latest measured sample; values vary with the generated scene.
- Validation: exact route comparisons against legacy algorithms; installed R222 policy comparisons for detours, remembered targets and generic future unit types; real worker batching/cancellation/disposal/failure tests; asynchronous Quick Command rejected-water-budget/occupancy/reaction tests; isolated browser target/path parity for player, enemy, NPC and ranged policies. Scripts: `test-combat-navigation-search.mjs`, `test-combat-navigation-planner-client.mjs`, `test-mob-ai-navigation.mjs`, `test-quick-command-movement.mjs`, `check-combat-navigation-planning.cjs`. Full combat regressions and runtime graph checks are required before handoff. Local only; no repository push or Proton backup performed for this pass.


## R238C495 — splash/ripple worker evaluation and contact reuse

- Audited production rain paths. `collectWaterContacts()` is the retired elliptical-fringe no-op; real boot/idle contacts remain in `CombatPuddleEffects.walk/plant`. The live Chrome sample measured contact handling around 0.10 ms/frame for 19 movers and rain/ripple simulation around 0.05 ms/frame. This is scene-specific evidence, not a Firefox profile or a worst-case bound.
- Added `combat-puddle-preparation.mjs`: unchanged ballistic/opacity/size equations and ring packing, with one water/visibility eligibility check per distinct face and origin during each synchronous preparation call. A 140-droplet impact at one origin now requires one check instead of 140. The cache is discarded immediately, so drying, terrain changes and visibility changes are rechecked on the next call. No changes to effect spawning, random draws, footsteps/audio, lifetimes, budgets, unit timing, waterline masks or shader artwork.
- Evaluated a real worker using the same pure preparer, transferable output buffers and exact buffer comparisons. The isolated 384-particle burst sample fell from approximately 0.033 ms direct preparation to 0.010 ms with shared checks. Worker input capture/posting/application instead cost approximately 0.23 ms on the main thread plus about 10 ms round-trip latency. Worker-side math was not the bottleneck. No production rain worker was enabled; prototype is confined to `scripts/fixtures/puddle-preparation-worker.mjs`, launched only by the benchmark and terminated in `finally`.
- Evidence: `docs/puddle-worker-r495.json`, reproduced with `scripts/check-combat-puddle-worker.cjs`; includes ordinary-rain packing timings, live contact/rain timings, 30 exact worker comparisons and 70 rain on/off frames. `test-combat-puddle-preparation.mjs` compares all output attributes against the pre-change formula over seeded rain, impact/mist, expiry, hidden time, snow, drying/visibility and scene reset; existing puddle behavior tests remain required. Full combat suite and runtime graph validation required before handoff. Local only; no push or archive for this pass.


## R238C497 - frame-owned preparation pilot

Scope: the production Workshop package `wood-elf-archer` only, living units with the existing prepared-pose-safe rig. `combat-frame-pose.mjs` coordinates body, projected-shadow, GPU-outline and alternate-outline consumers. The first consumer prepares a pose and saves a per-actor snapshot; subsequent consumers borrow that snapshot synchronously and restore the shared rig afterward. It no longer requires the shadow pass to run first, and includes held poses as well as animated poses. The existing one-frame pose cache still owns transform, visibility and morph snapshots; skeletons/clips/assets are not duplicated or merged.

A single time is captured on the first coordinator use in a performance-frame epoch. Reuse checks actor identity, epoch, frame handle, width, walking seconds and a value key of clip-selection inputs, equipment state, ammunition, facing/view rotation and ranged-aim values. In-place input edits invalidate, rather than silently reuse an earlier state. Changed attachments fail the existing hierarchy check and prepare again. Input changes within a frame may legitimately require a new preparation. Width-specific preparation preserves the existing arrow display scaling.

The outline path releases its temporary pose borrow BEFORE flushing pending body commands. It reacquires inside the actual mask-render callback, preserving painter order and avoiding nested borrowers overwriting each other. Held outline-image caching remains in place. The coordinator has no animation loop, promises, worker synchronization or global actor references; actor records use WeakMaps and snapshots reuse their numeric buffers.

Dead units, embedded-arrow modifications, tree interactions and carried tree/boulder attachments retain the existing path. Other Workshop packages are unchanged. `adventurePartyFramePosePilot=false` provides the legacy comparison path; disabling prepared-pose reuse also bypasses the pilot. This is a deliberate first production-unit test, not completion of a renderer-wide migration.

Validation: 289/289 combat regressions passed. Coordinator tests cover first-pass ordering, shared frame time, interleaved independent actors, thrown render callbacks, new frames, changed width/frame handle, in-place aim/equipment edits and attachment changes. Production browser comparison uses six archers at distinct fixed walking times: body and outline targets are pixel-identical and all shadow matrices/palettes match the legacy path. Production prepared-pose isolation checks also passed. See `scripts/check-combat-frame-pose.cjs` and `docs/unit-frame-pose-parity-r497.json` for reproducible details.

Performance claim: the pilot guarantees one preparation per unchanged actor/input combination within a frame regardless of pass order. The former shadow-first animated path already reused poses, so this is not a claim that all animated sampling counts or whole-game frame times improve. No overall FPS gain established. Runtime graph: `22c6fb494f683ccd8c85`. Local only; no push or expansion.


## R238C498 - standard production-rig expansion

Expanded the frame-pose coordinator from Wood Elf Archer to Wood Elf Mage and standard Orc Warrior loadouts. Eligibility still requires `preparedPoseSafe`; the existing flail exclusion, giant/tree-hauler exclusion, embedded-arrow exclusion, corpse exclusion and carried-object exclusions remain authoritative. Carl and runtime test fixtures are not enabled. Per-draw material deduplication remains archer-only; this change expands pose ownership, not other experiments.

Why specialized rigs remain excluded: flail corpse presentation can rewrite chain vertex/normal arrays; tree/boulder controllers can alter attachment and capture state beyond the current transform/visibility/morph snapshot. Enabling these without extending and testing that ownership would risk visual regressions. They continue their existing rendering/animation path. The expansion is complete for the standard production rigs, not a claim of universal coverage.

Staged production validation in isolated Chrome:
- Orc Warrior + Wood Elf Archer: nine shadow poses matched; thirteen body/outline targets, 131,968 pixels, zero channel differences. Nine eligible actors prepared once each, at distinct fixed walking times.
- Orc Warrior + Wood Elf Mage: nine shadow poses matched; nine body/outline targets, 91,904 pixels, zero channel differences. Nine eligible actors prepared once each, at distinct fixed walking times.
- Production independent-pose restoration: ten checks passed.
- Full combat suite: 289/289 passed, including casting progression/release/death-priority tests; separate universal navigation checks also passed.
- Runtime graph and whitespace checks passed: `57a5937ff6e3e07515f7`.

Reproduce with `scripts/check-combat-frame-pose-expansion.cjs`, adding `--mage` for the second roster. Reports: `unit-frame-pose-expansion-r498.json` and `unit-frame-pose-mage-r498.json`. Browser fixtures are isolated; the user's live session is untouched. These are correctness and preparation-count checks, not evidence of an overall FPS improvement. Local only; no push.


Body-alpha outline reuse experiment (R238C498): see BODY_SILHOUETTE_REUSE_EXPERIMENT.md. The single production-archer prototype reduced isolated submission work, but production MSAA changed outline coverage. Not enabled; retain the existing outline path and unit antialiasing.


## R238C499 - conservative outline early rejection

The renderer already rejected units with no overlapping occluder bounds, and WebGL already read/cached mask coverage to reject empty masks later. This pass does not claim to introduce those existing optimizations.

Added two earlier proofs of no contribution: reject a padded outline rectangle wholly outside `battlefieldViewportBounds()`, and mark a mask empty when no tree image, fallback decoration or wall polygon was drawn into it. Exact viewport boundary contact is retained; invalid bounds fail open. The rectangle uses rounded dimensions and existing padding. The empty-mask path avoids a readback; no new readback was introduced. Existing shader, radius, antialiasing, visibility rules, animation and pose reuse remain unchanged. A diagnostic comparison switch, `adventurePartySkipEmptyOutlines=false`, restores the old decisions and invalidates the covered cache appropriately.

The native GPU coverage shortcut is currently selected by renderDevice (the experimental backend), not ordinary WebGL. On WebGL the new no-draw proof can avoid an existing CPU mask read, while the viewport proof avoids mask construction/cache work. Do not describe this as a demonstrated reduction in final WebGL GPU passes.

Validation: 290/290 combat regressions plus the separate universal navigation checks passed. Focused tests cover cached empty masks, no-readback behavior, real coverage retained, padded edge crossings, exact boundaries, invalid coordinates and old/new switching. Actual GPU outline layers matched pixel-for-pixel at three camera positions in isolated Chrome (1620x900 each). When switching modes, observed mask builds were 14->12, 14->14, and 14->7 respectively. Final outline draws were 7->7 in all three scenes. This is verified preparation-work reduction in some views, not a measured whole-frame FPS improvement.

Reproduce: `scripts/check-combat-outline-safe-skips.cjs`; raw results in `docs/outline-safe-skips-r499.json`. Runtime graph `14a3a394ea7e63fe16fc`, syntax and whitespace checks verified. Local only.


2026-11-30 outline-cache audit: see OUTLINE_CACHE_SHADOW_AUDIT.md. Held silhouettes reused correctly across static, tint/opacity and small pan scenarios. One moving unit invalidates the accumulated directional shadow mask and resubmits all caster parts; static/dynamic shadow-mask separation is the next experiment, not implemented. Runtime remains R238C499.


### R238C500 � stationary directional shadow coverage

Unchanged immutable GPU captures now retain directional coverage while changing captures redraw into the combined MAX-blended mask. Independent unit animations and the single final shadow composite remain unchanged. Camera, receiver, light and caster membership changes invalidate coverage; empty frames release cache dependencies. Local-light/canvas/WebGPU custom-material paths keep their existing behavior. See [STATIONARY_SHADOW_CACHE.md](STATIONARY_SHADOW_CACHE.md) for bounds, comparison flag and measured scope.


### R238C501 � archer rigid-attachment silhouette pilot

Renderer-owned GPU matrix batching reduces submissions for stable rigid archer attachments; skinned and deforming geometry retain the existing path. Cache bounds, invalidation and tests: [OUTLINE_ATTACHMENT_PILOT_R501.md](OUTLINE_ATTACHMENT_PILOT_R501.md). Artist workflow remains unchanged; future unit acceptance is documented in [UNIT_RENDER_OPTIMIZATION_PIPELINE.md](UNIT_RENDER_OPTIMIZATION_PIPELINE.md). Only Wood Elf Archer is opted in.


### R238C502 � Orc Warrior outline attachment validation

Expanded the attachment silhouette allowlist to Orc Warrior after axe/flail production pixel comparisons and repeated full-outline CPU measurements. Existing fallback and memory limits remain unchanged. See [OUTLINE_ORC_PILOT_R502.md](OUTLINE_ORC_PILOT_R502.md). Other production types remain unmodified.


## Renderer/platform research — December 1, 2026

See [Renderer and platform proposal](RENDERER_PLATFORM_PROPOSAL.md) for the commercial-game / real-time exploration architecture, native Godot/Unity/Unreal comparison, ownership boundaries, production-slice plan and acceptance gates. This is a proposal, not an engine migration or runtime change. The current R238C502 game remains the reference; no native performance result is claimed.

## Local Godot migration G001 (2026-12-01)
The native production body import gate lives in [native/godot](../native/godot/README.md). It reuses published Workshop assets and root-travel preprocessing, validates independent actor animation state and sampled pose parity, and leaves the WebGL runtime unchanged. Equipment, battlefield and gameplay migration remain pending; this is not a performance replacement claim.
