# R238C502 rendering architecture audit — 2026-12-01

Investigation only. No runtime changes, new build revision, push, or visual changes.

## Scope and method

Read production frame ordering, direct-unit callbacks, prepared-pose snapshots, Workshop eligibility, WebGL target/composite handling, material bindings and hidden-outline masks. Ran isolated headless Chrome against port 8276: 80 idle frames, 80 moving frames, 400 moving frames with API instrumentation and CPU sampling, and 400 moving frames with CPU sampling but no added API wrappers. Moving fixtures advance production Workshop units independently in place; this is rendering workload, not a navigation/combat correctness test. Existing game diagnostics remain enabled.

Default browser viewport, grass startup, existing saved environment. Generated scenery/equipment can differ between launches; these are NOT paired performance comparisons. The test machine reports 24 logical processors. Times are NOT predictions for the user's Firefox session. CPU sampling covers warmup as well as measured frames. No GPU execution-time conclusion is drawn from CPU call durations. Existing nested diagnostic categories overlap.

## Findings

1. Shared mutable rigs trade memory savings for per-pass CPU copying. combat-prepared-pose.mjs captures 44 Float64 values per hierarchy node (352 bytes/node, plus morphs), validates the hierarchy, swaps saved transforms into the shared rig, then swaps them out again. This is not duplicate animation evaluation, but it is substantial repeated work. In the sampling-only profile, capture's node callback accumulated about 175 ms self time and swap about 130 ms; matrix update/multiply/quaternion conversion functions were also leading samples. These are whole-profile sampled self times, not recoverable frame-time promises. A renderer-owned per-actor compact pose/palette, with immutable geometry/clips shared, is the main candidate.

2. Reuse eligibility is incomplete by design. combat-workshop-unit.mjs uses preparedPoseSafe: !treeHauler && !flail. Flails must not simply be opted in: independent chain/equipment state must be captured or independently owned first. Counters in the long moving run show 22 Workshop pose evaluations and 15 frame preparations, despite pose reuse elsewhere.

3. Existing body-image batching is ineffective in this fixture. Across the 400-frame instrumented run there were 16 body target batches per frame and 16 members: one unit per batch. Painter ordering, overlap and intervening draws force flushes. Each callback still invokes its own scene render; combining targets alone does not combine model submissions. Measured total: about 136 renderer.render calls, 347 GL draws and 20 framebuffer blits per frame. Last-frame counters: 35 composites and 96 model-shadow draws. These are workload counts, not time allocations or universal limits.

4. Models Total is mainly body callback/submission work here: 2.2305 ms/frame total, with 1.9013 ms inside unitSubmission. The six archer callbacks total 0.7127 ms; their renderer.render calls account for 0.3852 ms. This suggests worthwhile setup/state work outside the renderer, not just triangle submission. Instrumented calls add overhead. Other measured overlapping categories: Workshop pose sampling 1.649 ms, actor dispatch 1.620 ms, hidden outlines 1.687 ms, shadowDraw 0.784 ms, composite 0.222 ms. Do not sum them.

5. Actor dispatch invokes presentation functions for the shadow pass and again in sorted body order. The body callback configures camera/lights, visits materials, traverses for arrows, handles footfalls and water/snow bindings. Some of these are pass-specific; some can be captured once in an explicit per-unit presentation record. Gameplay side effects must remain exactly once and keep current ordering.

6. Ground cover is a distinct potential GPU limit. One run reports 189,966 instances / 3,845,920 triangles in three draws. This is already efficient batching; another worker would not reduce submitted triangles or fragment overdraw. Need GPU measurements and a same-scene distance/detail experiment before claiming the cost or changing appearance. Floor geometry reports 85,440 triangles, much less than cover in this fixture.

7. Caches are working. The moving test reused 18 shadow transform traversals, read zero shadow vertices on CPU, reused tree images and retained eight body render targets (~10.15 MiB estimated by pool). That does not measure total VRAM or prove absence of leaks. More distinct appearances primarily increase unique asset residency; more visible moving actors increase pose/submission work even when assets are shared.

8. Do not blame removed bottlenecks. Bow material warming is once per root/renderer. Native hidden-outline masks bypass synchronous getImageData coverage checks; fallback path still contains that call. The recent outline attachment batching is active (45 saved attachment draws in the long fixture). Small wins are real, but do not change the broader rendering structure.

## Recommended order

1. Pilot cheaper prepared-pose ownership on one production appearance. Separate stable topology, mutable per-actor pose, and equipment state. Avoid capturing unrelated static nodes and repeated topology reconstruction, using explicit invalidation. Measure CPU and retained memory, not merely animation sampling. Keep current fallback.
2. Prepare one immutable presentation packet per actor/frame, consumed by shadows/body/outlines. Keep animation time and mutable palettes per actor. Verify bows, flails, deaths, water and snow and exactly-once gameplay events.
3. Prototype material-compatible body attachment batching, then broader body submission batching. Preserve painter order, alpha/tone mapping and occlusion. Existing outline batches use one plain material; body batches need original materials/UVs, lighting and transparency, so are not a copy-paste enablement.
4. Independently measure ground-cover GPU load and distance detail. No automatic quality reduction.
5. For larger crowds, evaluate per-instance bone palettes and skinned instancing. This needs custom rendering and equipment integration; ordinary InstancedMesh alone does not preserve independent skeleton animation automatically. WebGL2 can support the approach; WebGPU migration is unnecessary for this investigation.

Workers remain suitable for pure navigation/environment preparation and potentially pose evaluation after data ownership is clean. They do not remove render submission, target resolves, fragment work or synchronous rig mutation on the rendering thread.

## Primary research

- MDN WebGL best practices: batch draws, avoid blocking calls, manage framebuffer/texture work: https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices
- Emscripten WebGL optimization: minimize API calls/state churn and measure the real bottleneck: https://emscripten.org/docs/optimizing/Optimizing-WebGL.html
- Three.js InstancedMesh (same geometry/material) and BatchedMesh (compatible material, differing geometry): https://threejs.org/docs/pages/InstancedMesh.html and https://threejs.org/docs/pages/BatchedMesh.html
- NVIDIA GPU Gems 3, Animated Crowd Rendering: independent animation via GPU bone palettes/textures and instancing: https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-2-animated-crowd-rendering
- Epic Animation Budget Allocator: significance-based animation work budgets; useful comparison, but throttling/interpolation changes presentation and is not enabled here: https://dev.epicgames.com/documentation/en-us/unreal-engine/animation-budget-allocator-in-unreal-engine

Larger games can be faster because they amortize work across batches, cull earlier and budget animation/geometry/pixel work. Installed asset count is not the count of full-cost visible animated objects. Our current hybrid per-unit rendering architecture pays repeated preparation/submission costs. It is a credible scaling concern, not evidence that the entire game requires rewriting.

## Evidence

Raw instrumented report: render-audit-moving-r502.json. Reproduction harness: ../scripts/profile-combat-render-audit-r502.cjs (run from repo; writes audit JSON in current directory). Sampling-only data and .cpuprofile files retained in the local staging workspace. No runtime regression suite rerun: game sources were not edited. Browser runs completed; these tests do not reproduce the user's rain scene or establish 60 FPS on their hardware.