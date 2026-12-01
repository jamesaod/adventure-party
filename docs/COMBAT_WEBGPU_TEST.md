# Combat WebGPU migration

Status: **in progress; not a playable WebGPU port**. The previous standalone demonstration was rejected and its entry, styles, rules, and game loop have been removed. Do not treat its performance numbers as evidence about this migration.

## Required result

The identical Adventure Party combat system on WebGPU: same structure, scripts, architecture, content, rules, setup, UI, animations and effects. Existing WebGL combat remains available. No alternate simulation, simplified battlefield, mixed WebGL/WebGPU rendering, or silent fallback.

## Shared entry

The main-page **Combat WebGPU Test** button opens `combat-webgpu-test.html`, which redirects to the original `index.html?combatRenderer=webgpu&combatSetup=1`. This loads the original ordered game-script manifest and opens the existing Combat Conditions screen. `ensureCombatRenderer` selects the GPU module and awaits initialization before the existing frame scheduler/session proceeds. No turn, movement, targeting, AI, equipment or session implementation is duplicated.

Default entry remains WebGL. The WebGPU factory explicitly reports that the port is unfinished, before starting the battle. The setup also states this and offers the existing WebGL entry. This is intentional: automatically using WebGL, ignoring shader patches or dropping effects would give a false impression of parity.

## Native GPU work

The existing owners accept optional native material factories. Their default WebGL materials remain unchanged. No simulation, actor placement, sorting, cache, lighting rule, or snow update loop is forked.

- Raster upload and selection outlines retain original uniforms, alpha, sampling, and painter ordering.
- Ground cover retains original instanced geometry and instance records, wind, actor/corpse pressure, snow deformation, leaf landing, lighting and scorch. Leaf snow-height history and cover depth masks use the existing owners.
- Model/tree image resolve retains alpha unpremultiplication, foliage/wood outlines, snow fringe tint, and target-dependent ACES/sRGB conversion. This is the original image resolve stage, not a new mixed-backend compositor.
- Snow accumulation, fill/melt, grain deposit, footprint cuts/rims, body cuts, visible flakes and steam have native materials. WebGPU instanced quads share the existing particle arrays because native point primitives are one pixel; simulation stays in the original snow owner.
- Projected shadows retain existing GPU caster snapshots, bone palettes, homogeneous point-light projection, directional limits, lighting shares, receiver masks and soft edges. Stream receiver remapping is translated but not yet included in the pixel fixtures.
- Puddle splash and mist retain the original particle simulation and buffers, with native quad expansion and material.
- Shared texture helpers preserve render-target orientation, nearest edge clamping, live texture references, and original uniform-array uploads. Native final color conversion is disabled because the existing combat passes already resolve display color. Clear colors retain original screen/target behavior. These adapter hooks intentionally target the pinned Three.js r180 and need review on vendor upgrades.

These isolated production-pass ports do **not** establish full-game parity or performance improvements. Native device initialization has no automatic WebGL fallback. The full combat factory remains gated.

## Remaining production work

Finish tree-fire atlas/plume/ember shaders, native tree self-shadow/depth behavior, remaining equipment patches and live outline fallback, and the offscreen tree renderer. Complete real-asset model capture parity. Integrate those owners with the native device and original preparation/session path. Resolve the known foliage/spark/noise differences and validate real models, shadows, caches, lighting, snow, actions and camera movement together. Preserve current target ownership, frame scheduling and ordering.

Ground-cover stone/twig procedural noise still differs in RGB between backends (maximum byte differences 46/62 in current fixtures; silhouettes match). This is explicitly tracked, not accepted as full visual parity. Grass differs by at most four channel values in the tested fixtures. Full scene, all materials, wet shadow receivers, wall shadows, varied real skeletons, camera motion and effects still need integrated coverage before user QA.

## Validation

- `node scripts/run-combat-regressions.mjs`: 243/243 pass after the ground cover, snow, model resolve, and projected shadow changes.
- `node scripts/test-combat-render-backend.mjs`: default/explicit backend routing, candidate URL preservation, shared session entry and absence of the demo rules.
- `node scripts/check-combat-webgpu-passes.cjs`: isolated Chrome GPU pixel comparison of the **original** raster and outline owners using WebGL and native WebGPU material factories. Both sampled outputs matched exactly (maximum channel difference 0). Requires Playwright (`PLAYWRIGHT_MODULE` may name its installation), Chrome (`CHROME_PATH` optional), and the local game server (`COMBAT_BASE_URL`, default http://127.0.0.1:8276/).

Additional saved Chrome comparisons (same environment variables as above):

- check-combat-webgpu-ground-cover.cjs: eight fixtures; explicit silhouette and RGB tolerances, with stone/twig noise differences identified separately.
- check-combat-webgpu-cover-masks.cjs: landing across texture rows, melt, no regrowth lift, and painter depth; exact output.
- check-combat-webgpu-model-resolve.cjs: six target/screen/outline fixtures; exact target output, screen difference at most one byte.
- check-combat-webgpu-snow.cjs: original owner through fill, melt, depth change, seeded deposition, footprints and flakes; exact output.
- check-combat-webgpu-shadows.cjs: eight original-pass fixtures including skinned model, sunlight, point lights, sprite silhouette and snow tint; exact output.
- check-combat-webgpu-puddles.cjs: original splash/mist owner at varying zoom and pixel density; exact output.

The checks exercise native WebGPU on the available NVIDIA GPU; they do not establish cross-platform parity. Exact results refer only to the fixtures above. The existing preparation regression now normalizes CRLF before its source assertion so Windows line endings cannot cause a false failure.

Browser entry checks confirmed the original combat scripts and setup load through the WebGPU route, incomplete status is explicit, and original WebGL initialization still succeeds without page errors. Visual acceptance of the eventual complete port remains with the user. Local only; nothing published.

## Terrain and character migration checkpoint

Native terrain now derives from the original production shader sources, using the pinned build-time Three translator plus explicit compatibility corrections. Regenerate with `node scripts/generate-combat-webgpu-surfaces.mjs`; `--check` verifies reproducibility. The runtime does not load the translator. Both regular cached geometry and the original instanced source-texture/snow tessellation path have native materials. The shared cache optionally interleaves attributes to fit the standard eight-buffer limit; normal WebGL layout is unchanged. Fourteen current terrain fixtures (including surface shadows, contact shading, stream water, physical/spell/occluded lights and displaced instanced snow) match exactly. Spatially varied textures, wet shadow remapping and full-scene integration still need broader coverage.

Direct-unit Standard, Lambert, Phong and Basic materials retain original source objects and live uniform ownership through the native library conversion hook. Native patches cover saturation, authored hue/contrast/brightness, diffuse compression, roughness/metalness bounds, shield specular and snow/water burial. Twelve material fixtures including skeletal animation pass (maximum byte difference one). Corpse snow shells and the animated flaming-blade mask are now covered below; remaining equipment patches still require auditing. Native orthographic specular direction is explicitly corrected to match WebGL. Both renderer bundles now import `assets/vendor/three/three.core.min.js`; the two prior core files were SHA256-identical, but their separate module identities prevented original light constructors from matching native light registrations. The only native vendor-bundle modification is its two core import URLs.

Checks added: `scripts/check-combat-webgpu-surfaces.cjs`, `scripts/check-combat-webgpu-units.cjs`, and `scripts/test-combat-surface-interleaving.mjs`. The existing 243 combat regressions passed after surface hooks, and the new interleaving regression passed separately. Full combat entry is still gated while the remaining production materials and offscreen backends are unfinished. No playable-combat or speedup claim.

## Shared owner, trees, effects and diagnostics checkpoint (2026-11-24)

The original combat renderer now accepts an initialized renderDevice. Native operation uses the original frame owner, target pools, corpse/tree image caches, ordering and simulations. The default WebGL constructor remains. Native raster/outline factories, four-sample capability selection, half-float corpse targets, device-loss notification and per-frame draw-call reporting are connected. Native device limits replace WebGL capability queries. The native entry still deliberately refuses to start a battle until the remaining owners are ported; this checkpoint is not a playable release.

Native source-material conversion now includes foliage fill/snow/reflectivity, bark snow, original wind/impulse deformation, accepted tree display transform, corpse body whitening and raised snow shells, flaming-blade masks, and falling-leaf motion/fading. The WebGL hooks expose their original live uniforms; simulation and authored geometry remain shared. Branch snow shells preserve the original map and geometry, but cutout edges are still unresolved (see failing check below). Original burning-unit, smoke/steam and fireball shapes/blur/resolve now select native factories.

Native GPU timing preserves begin/measure/end/snapshot and the existing categories: one sampled frame per 15, at most two asynchronous readbacks, 30-sample history, and no synchronous GPU wait. The adapter optionally requests timestamp-query; unsupported devices report unsupported rather than CPU timing. Nested categories retain the outer category. Overflow drops an entire sample. Device loss/disposal clears query resources. Browser timestamp quantization may validly report zero for a short pass. These measurements verify instrumentation, not a speed improvement.

Current checks:

- Full combat suite: **245/245 passed**, including native timing lifecycle/capacity/unsupported-device/loss regression and surface interleaving.
- Surface generator --check: all five files reproducible.
- check-combat-webgpu-trees.cjs: seven material/wind fixtures, maximum byte difference one.
- check-combat-webgpu-corpses.cjs: original corpse owner and depth-first drawing, bare/thin/full/point-lit coats, maximum difference one.
- check-combat-webgpu-weapon-mask.cjs: original mask owner, body/shield depth occlusion, cutout and skinned blade; exact output.
- check-combat-webgpu-falling-leaves.cjs: original shader hook, instanced cards, wind and fade; exact output.
- check-combat-webgpu-effects.cjs: burning unit, smoke, steam and square fireball exact; tiny round spark edges remain different (current max 23, zoomed max 16). These rounded cases explicitly report their known derivative difference rather than claiming exact parity.
- check-combat-webgpu-fir-caps.cjs: thin/powder/deep/wind fixtures exact, but **cutout and four-sample antialias fixtures FAIL** (current maximum differences 187/149). The strict failure is retained. Fine-derivative and mip-filter experiments did not resolve it; production currently retains the original fwidth semantics.
- check-combat-webgpu-performance.cjs: real native timestamp queries, sampled categories and nested-call handling; finite nonnegative GPU durations, allowing browser quantization.
- check-combat-webgpu-owner.cjs: original frame owner on both backends, explicitly rejects WebGL context requests in the native path; flushed screen output, GPU-to-canvas backdrop and destination-dependent multiply blending match exactly, with correct two-draw diagnostics.
- Prior raster/outline, cover, mask, model resolve, snow, shadow, puddle, terrain, unit and tree checks rerun successfully after these hooks. Existing explicitly tracked ground-cover RGB tolerances remain; these are fixture results, not full-scene visual acceptance.

Offscreen model capture and tree projection/blur, wood masks and branch water are covered by the next checkpoint. Offscreen tree self-shadow ownership, custom depth patches and fire still require native equivalents. These are concrete remaining integration tasks. No user QA requested, no publishing, and no full-game parity or efficiency claim.

## Model capture and remaining tree passes checkpoint (2026-11-24)

The original generateCombatSpriteSet now awaits a backend-selected capture renderer. frameCanvases retains the original pose/yaw, banded lighting, source quantization, native-size downsampling, thin-detail preservation and posed-shadow capture. Only rendering and pixel acquisition select the backend. The native capture mode preserves Three's standard display conversion, unlike the battlefield's already-resolved display passes; both share the existing native device owner with no WebGL fallback. Native loss is reported through that owner without treating intentional device destruction as an error.

combat-capture-rgba.mjs strips pinned-r180 native 256-byte row padding and flips top-down data to the packed bottom-up RGBA expected by the original capture pipeline. The final native row is unpadded. The new regression covers aligned and unaligned widths, multiple heights, ownership and invalid layouts. The capture antialiasing source assertion now checks the actual shared factory for both backends instead of searching the former inline constructor.

Native offscreen toon lighting uses the original transformed view normal; pinned Three's native toon model used geometry-space normals. Gradient sampling is clamped to texel centres. In the 93x101 sphere capture fixture, toon raw/source/battlefield outputs match exactly. Standard shading still fails the strict capture comparison: raw max difference 4 (four channels beyond two), source and battlefield max 44 (six channels beyond two each) after quantization. The strict check remains failing; this is not accepted real-asset parity.

The original tree shadow and blur shader definitions moved unchanged into combat-tree-shadow-materials.mjs, used by the existing tree owner. Native conversion reuses tree wind uniforms and the same world-space projection, low-sun clamp, target and nine-tap blur. Static/wind/low-sun checks match exactly. The tree wood-mask clone now preserves original live userData references, matching its original onBeforeCompile closure; native masking runs after the original material output, retaining alpha/deformation. Seven current mask fixtures, including a second draw after wind-time changes, match exactly. Flattened branch water uses the original stream data, bed displacement, tint and exponential transparency; four dry/wet/display-space/out-of-bounds fixtures differ by at most one byte.

Validation: **246/246 combat regressions passed**. Added scripts: test-combat-capture-rgba.mjs; check-combat-webgpu-capture.cjs (known strict standard-shading failure); check-combat-webgpu-tree-passes.cjs; check-combat-webgpu-wood-mask.cjs; check-combat-webgpu-branch-water.cjs. Tree materials, falling leaves, owner output/backdrop copying and GPU timing were rerun after integration. Foliage cutout and rounded-spark differences remain as recorded earlier. The main WebGPU factory is still gated; full-session, real-asset parity, performance and user QA remain outstanding. Local only.


## Tree fire, self-shadows and original snapshot owner (2026-11-24)

Native materials now cover the original tree flame/ember pool, broadleaf fire atlas, branch smoke and crown embers. Existing owners retain their arrays, textures, timing, placement and updates; metadata selects the native material. The plume geometry aliases its existing target BufferAttribute as plumeTarget because target is reserved in WGSL. No duplicate buffer or new animation loop is introduced. The real atlas/owner fixture passes: six cases exact, atlas-loop interpolation maximum byte difference one.

The native tree-shadow adapter preserves the existing LightShadow cache objects, map size, normal bias, 17-tap PCF, custom filled-foliage depth, wind and ground clipping. The original direct tree callback prepares native self-shadows before landing warmup and body drawing. An explicit receiver node dependency ensures unchanged materials update when the owner switches cached shadow maps. A simple caster/receiver fixture matches WebGL exactly for A -> B -> A and explicit invalidation, with three depth renders for four frames. This is not yet proof of full real-tree shadow parity. Source disposal releases derived depth materials. The vendor bundle still has only the two shared-core import URL edits; investigated binding changes were reverted.

combat-tree-renderer.mjs selects the backend for the original createCombatFirTrees owner. Its WebGL defaults are preserved. Native mode retains the same snapshot canvases, cache keys, geometry, scene, projection/blur order, and disposal/loss ownership. Tree-specific output conversion occurs before foliage clamping and skips already converted snow/display colors, matching the original shader order. Seven canvas color fixtures pass within one byte. Native foliage now includes the original smoothstep/fwidth alpha-test calculation before hardware alpha-to-coverage.

The new real-asset check is deliberately FAILING. Both backends render the original fir assets, all six repeated snapshot lookups reuse their cached object, and no GPU errors occur. After the alpha smoothing correction, the three snapshots still have 39,214 / 30,837 / 48,147 channels differing by more than two (alpha: 17,176 / 13,530 / 17,195), with maximum difference 255. Foliage and snow coverage/shading need further diagnosis; these differences are not waived as acceptable. The comparison uses the original antialiased snapshot canvas, unlike isolated material targets.

Added checks: check-combat-webgpu-tree-fire.cjs, check-combat-webgpu-tree-self-shadow.cjs, check-combat-webgpu-tree-capture.cjs, and check-combat-webgpu-tree-assets.cjs (strict failure). All eight affected passing GPU checks were rerun: fire, self-shadow cache, canvas color, tree materials, tree passes, wood mask, branch water, and shared owner. The full combat regression suite passes 246/246.

Remaining: resolve actual tree coverage/snow and model-capture differences; validate real broadleaf/wind/fall self-shadows and equipment shader patches; replace the live-unit outline WebGL-only fallback; resolve tracked ground-noise/rounded-spark discrepancies; integrate and validate the complete original combat session; then compare the existing runtime statistics. The entry remains gated. No playable-combat, full visual-parity, or efficiency claim.


## Inspection enabled (2026-11-24)

At the user's request, the WebGPU startup gate is removed. createCombatRenderer now initializes the native device and passes it into the existing shared combat renderer. The setup status describes an unfinished test build instead of refusing startup. Native device failures still propagate; no WebGL fallback is enabled. Previously recorded parity failures remain unresolved.


## Visible startup shadow fix (2026-11-24)

Reproduced the reported undefined version exception in native RenderObject.getAttributes during the original projected-shadow pass. A cached native shadow shader could require skinIndex/skinWeight for a rigid caster without those attributes. Native records now distinguish rigid and skinned layouts, and rigid shaders do not request skinning attributes. WebGL keeps its existing shader path. The shadow fixture no longer fabricates skinning attributes for rigid models and passes. Full visible combat-test preparation with all default tree families now reaches STARTED. A reproducible check-combat-webgpu-startup.cjs is saved; initialization-only checks had missed this path. Slower preparation remains a separate, uninvestigated user observation.


## Native outline completion and performance investigation (2026-11-24)

The original synchronous live-outline consumer now receives an initialized native renderer sharing the battlefield GPUDevice. It uses the production combat-direct-units module URL (including outline-reuse2) so its frame registry is not duplicated. The normal GPU outline pass remains in the battlefield owner. Device-owned cleanup disposes the offscreen renderer. A two-size mask comparison is byte-exact and rejects all attempts to open a WebGL context in the native case. The equipment audit found the existing flaming-blade mask as the shader patch requiring native support; it is already ported and checked.

The full scene exposed native shader graph churn: treeScene left its model shadow state enabled while drawing shared unlit composites and cover-depth masks. Alternating trees and units changed native Three's dynamic shader key. Restore the outer shadow state before composition, preserving all model shadows and the original painter order. A repeated four-draw fixture previously built 7/11/15/19 graphs across successive frames; it now builds 4/4/4/4. Owner output, corpse shells and tree self-shadow checks pass. This corrects state ownership rather than reducing scene quality, actor count or detail.

Preparation profiling found about 5.9 seconds of native synchronous getImageData calls in hidden-unit outline coverage rejection (versus about 0.04 seconds in WebGL in that run). Native outline coverage is already evaluated by the shader, so native mode retains the exact mask but lets the shader discard empty coverage. The CPU rejection remains for WebGL. Native mode may submit more empty outline draws, exchanging that bounded work for eliminating the synchronous readback; pose-shape caches remain.

A second measured startup cost was repeated validation of the entire Workshop library for each individual roster actor. The roster is already validated synchronously before deployment. deployConfiguredCombatMobs now passes that local valid-type set to makeStudioTestMob. Every deployment still revalidates the roster; standalone creation still checks the library. No persistent validation cache, mutable-template assumptions or skipped initial validation are introduced. Focused tests cover unavailable types, subsequent disabling, standalone checks, formation spacing and autonomous battles.

Local Chrome/NVIDIA observations at a 1900x1050 viewport, using the original full combat scene and existing timing counters:

- Before these fixes, sampled CPU frame submission was roughly 86-106 ms in late frames; CPU profiling was dominated by shader graph building.
- After fixing shader state and readback, a 40-frame warm sample averaged 13.4 ms idle / 19.8 ms wind / 14.6 ms rain. After the roster change, a separate run averaged 11.3 / 18.0 / 11.9 ms respectively. Scene placement varies between runs; these are local diagnostic observations, not controlled cross-browser FPS guarantees.
- Preparation was 36.9 seconds native versus 27.8 seconds WebGL in the initial comparison. Native preparation became 32.8 seconds after readback avoidance, then 24.1 seconds after roster validation reuse. newGame dropped from 8.7 to 0.8 seconds. Phase timings can overlap asynchronous unit work and should not be interpreted as exclusive boulder/model costs.
- The remaining startup work includes loading/parsing large Workshop packages, rig/clip initialization, terrain/snow setup and first-use native pipelines. The largest package responses are approximately 97 MB, 69 MB, 53 MB and 33 MB; measured local transfers themselves were below one second each.

Full visible startup, idle/wind/rain, snow addition and rotation completed without page/GPU errors. Saved focused browser checks: check-combat-webgpu-live-outline.cjs and check-combat-webgpu-pipeline-reuse.cjs. Added regression: test-combat-roster-validation.mjs.

This checkpoint does not erase the existing strict pixel-comparison failures for foliage/snow cutouts, tiny Standard-capture quantization differences, procedural ground noise and rounded sparks. Exact full-game visual parity is not certified, and these failures must not be reported as passing. Native entry remains available for inspection; nothing published.
