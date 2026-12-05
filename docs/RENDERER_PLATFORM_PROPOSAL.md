# Adventure Party: rendering foundation and platform decision

Research and architecture proposal — December 1, 2026. Reference build: R238C502.

Status: proposal, not an implemented migration. No engine has yet been benchmarked with an equivalent Adventure Party scene. The existing game remains the reference implementation. This document extends RENDER_ARCHITECTURE_AUDIT_R502.md and includes the user's subsequent request to consider native engines.

## Decision recommended now

Evaluate a native **Godot production slice first**, with **Unity URP as the second candidate** and the current WebGL2 game as the measured reference. Do not commit to rebuilding our own renderer before this evaluation. If native migration fails on fidelity, workflow, platform reach or engineering cost, a shared world-space renderer using the existing Three.js stack remains a credible alternative.

This ranking is engineering judgment about this project's fit, not a claim that Godot is faster than Unity, Unreal or WebGL. Documentation cannot establish that. We need equivalent assets, effects, camera, resolution and workloads in exported builds.

The actual objective is a maintainable commercial game foundation supporting both turn-based combat and real-time exploration. It is not a lower draw-call number in an incomplete demonstration.

Working assumptions: desktop first; Windows initially tested, macOS/Linux retained as intended evaluation platforms; current orthographic/isometric appearance, hex rules, equipment and independent animation preserved. Browser play, console releases, multiplayer, minimum hardware and maximum normal encounter size are not settled product requirements. They remain explicit decision inputs rather than reasons to block this research. Do not advertise a hardware floor until it is tested.

## What the local evidence establishes

The previous audit measured repeated per-unit rendering and pose-state copying, not a general inability of WebGL2 to run this game. One moving fixture averaged 16 body-image batches containing 16 units, roughly 136 renderer calls, 347 GL draws and 20 framebuffer resolves per frame. Those counts are specific to that fixture. The sampling-only run also identified pose capture/swap and matrix work as significant CPU activity.

Current source confirms:

| Existing boundary | Evidence | Migration consequence |
| --- | --- | --- |
| Frame assembly and ordering | `js/combat-render-frame.js` runs actor presentation for shadows and sorted body drawing | Replace repeated callback preparation with explicit data ownership |
| Unit images and composites | `js/combat-webgl.mjs`, `flushUnits`, `unitScene`, `treeScene` | A shared depth-based world can avoid most live-unit image targets; one shared scene alone does not merge mesh draws |
| Borrowed appearance rigs | `js/combat-prepared-pose.mjs`, `js/combat-frame-pose.mjs` | Independent actor pose storage; immutable assets remain shared |
| Render callbacks with side effects | `js/combat-direct-units.mjs`, footfalls and bow-release position reporting | Move semantic events out before changing render frequency/culling |
| Projection | `js/adventure-party.js`, `worldPointForHex`, `screenPointForWorld`, `battlefieldProjectVector` | Calibrate projection, elevation, physical scale and picking, rather than importing at guessed scales |
| Actor handles/generation | `js/combat-presentation-owner.mjs` | Retain stale-result rejection and stable actor identity |
| Shared GPU ownership | `js/combat-shared-resource-owner.mjs` | Preserve explicit leases/disposal rather than relying on GC |
| Rendering scheduler | `js/combat-frame-scheduler.mjs` | Keep simulation clocks distinct from presentation |
| Production import | `docs/HUMANOID_RIG_PIPELINE.md`, `assets/workshop-units/` | Preserve semantic bones, clips, grips, attachment definitions and source provenance |

Vendored Three.js identifies as r180. Online documentation may describe newer releases; proposed APIs must be checked against the pinned implementation before use. Do not combine a framework upgrade with the first renderer experiment.

The old profiling fixtures differed in random scenery/equipment and ran in headless Chrome on a machine reporting 24 logical processors. They establish hotspots, not paired platform comparisons, Firefox performance or release readiness. GPU execution costs and total resident memory remain incompletely measured.

## Platform alternatives

| Candidate | Why it deserves consideration | Cost and uncertainty for us | Position |
| --- | --- | --- | --- |
| Godot native | Integrated scene, animation, rendering, export and profiling; glTF-friendly import; engine source available | JS gameplay/UI and bespoke shaders need porting; our effect quality and crowd scaling remain untested | First production-slice candidate |
| Unity with URP | Rendering/profiling tooling, C# workflow, asset pipeline and optimization mechanisms | Substantial gameplay/UI/shader port; package/render-feature compatibility and subscription eligibility | Second candidate; run same slice if Godot fails or comparison is close |
| Unreal | Integrated world streaming and detailed timing tooling; suitable for ambitious 3D worlds | Likely greater workflow and configuration burden for this project's current visual scope; JS/DOM work does not carry over directly | Reserve if larger-world/high-end needs justify it |
| Existing Three.js + new shared world renderer | Highest direct code reuse; browser remains viable; smaller rules/UI migration | We own scene streaming, renderer integration, tooling, platform quirks and resource budgets | Serious fallback, not ruled out |
| Bevy / custom native framework | Data-oriented Rust engine and extensible renderer, or complete low-level control | More engine/tool integration and code porting; does not address our desire to spend less effort maintaining infrastructure | Screened out of first pilot |
| Electron wrapper | Keeps current JS/HTML UI and provides desktop packaging | Still embeds Chromium; does not replace our renderer or remove its repeated work | Distribution option, not a rendering solution |

Godot offers Forward+, Mobile and Compatibility rendering methods. Its modern backends can use Vulkan, D3D12 or Metal; Compatibility targets a broader hardware range with OpenGL. Test Mobile and Forward+ for this scene, rather than selecting the most feature-rich mode automatically. Feature parity may differ between modes. [Godot renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)

Godot recommends glTF and supports GLB, including scene import. This makes our production assets useful inputs, not proof that custom materials, animation events or procedural flails automatically transfer. [Godot asset formats](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)

Unity's GPU Resident Drawer has specific pipeline, graphics API, component and material requirements. Do not infer that all our animated units will automatically become one instanced draw. SRP batching and geometry instancing are different optimizations; evaluate the exact selected release and features. [Unity GPU Resident Drawer](https://docs.unity.com/en-us/engine/6000.6/manual/analysis/graphics-performance-profiling/in-urp/reduce-draw-calls-urp/reduce-rendering-work-on-cpu/gpu-resident-drawer), [SRP Batcher](https://docs.unity3d.com/6000.0/Documentation/Manual/SRPBatcher.html)

Unity's maintained glTFast package can import glTF assets into native prefabs. Unreal provides timing analysis and world streaming; those are relevant capabilities, not benchmark results for Adventure Party. [Unity glTFast](https://github.com/Unity-Technologies/com.unity.cloud.gltfast/blob/main/Packages/com.unity.cloud.gltfast/Documentation~/ImportEditor.md), [Unreal Timing Insights](https://dev.epicgames.com/documentation/unreal-engine/timing-insights-in-unreal-engine), [World Partition](https://dev.epicgames.com/documentation/en-us/unreal-engine/world-partition-in-unreal-engine)

Bevy's Rust ECS and render graph are credible, but a code-oriented migration would require us to supply considerable project tooling. Electron explicitly embeds Chromium and Node.js. My recommendation against both as the first rendering pilot is project-specific. [Bevy](https://bevy.org/), [Electron](https://www.electronjs.org/docs/latest/)

### Commercial and distribution considerations

As checked December 1, 2026: Godot is MIT-licensed and permits proprietary commercial games, with license notices required. Unity uses tier eligibility; its published Personal financial threshold is $200,000 over the preceding twelve months, and its Runtime Fee was cancelled. Unreal's published standard game arrangement is royalty-based above $1 million lifetime gross product revenue, with exclusions and program conditions. Verify the applicable full terms at selection/release; engine terms do not grant rights to third-party assets or plugins. These facts affect cost, not rendering speed. [Godot license](https://godotengine.org/license/), [Unity eligibility](https://unity.com/pages/license-compliance), [Unity fee cancellation](https://unity.com/blog/terms-update-runtime-fee-cancellation), [Unreal licensing](https://www.unrealengine.com/license)

Native packaging also adds installer/update, saved-data paths, input/controller, display scaling, graphics-driver, crash-report and signing/notarization work. Cross-platform engine support does not mean this game has been tested on each platform. Keep store/cloud-save integration out of the renderer hot path. Do not purchase licenses, install large toolchains or accept new agreements as part of this research-only proposal.

## Architecture that applies whichever platform wins

```mermaid
flowchart LR
    I[Input and commands] --> S[Authoritative game state]
    S --> P[Presentation preparation and animation]
    A[Shared asset catalog] --> P
    P --> R[Render world: actor instances and spatial chunks]
    R --> V[Visibility, detail and pass lists]
    V --> G[Rendering backend]
    S --> J[Versioned background jobs]
    J --> S
    G --> D[Timing and resource diagnostics]
```

Simulation owns legal movement, targeting, damage, occupancy, doors, status and persistent environmental changes. Presentation owns current visual pose and interpolated placement. Rendering consumes those results; drawing twice must not emit two footfalls, release two arrows, or advance a flail twice. Skipping a draw must not prevent a gameplay event.

### 1. Independent actors; shared immutable assets

Each actor owns its animation time, blend state, skeleton/bone palette, root transform, attachment transforms, procedural bow/flail state, arrows and corpse state. Shared assets include immutable geometry, clip samples, textures and material definitions. Mutable material parameters need instance-specific storage; blindly sharing a material that is changed per actor would reproduce cross-unit contamination.

Start with conventional independent skeleton instances. This is easier to validate than custom crowd skinning and may already remove expensive snapshot swapping. In Three.js, SkeletonUtils clones bones while reusing geometry/material references; materials still need an ownership audit. [SkeletonUtils](https://threejs.org/docs/pages/module-SkeletonUtils.html)

For many compatible characters, evaluate per-instance bone palette storage and instanced skinning after the correctness baseline. Different animation times remain per actor. Do not make units share a live animation clock, and do not claim ordinary mesh instancing supports our full skeletal/equipment behavior automatically. GPU animation baking has a memory/interpolation/flexibility cost and is not the first mandatory pipeline change. [NVIDIA animated crowd rendering](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-2-animated-crowd-rendering)

### 2. One consistent world coordinate and depth system

Keep authored hex topology and gameplay coordinates. Add a documented adapter from existing ground coordinates/elevation to engine world units. Match the existing camera's squash, yaw, zoom, anchor and vertical elevation mapping using reference landmarks. Match unit physical height and semantic attachment sockets. Test forward/inverse picking round trips at every supported orientation.

Use a persistent render world with stable actor instances. Opaque terrain, walls, bodies and appropriate vegetation use common depth. Compatibility billboards need an explicit depth strategy; a flat tree image cannot recreate arbitrary branch depth. Dynamic skinned bounds must remain conservative so offscreen hands, weapons, shadows and spells do not disappear. Visual culling never decides tactical visibility or attack legality.

### 3. Render passes with explicit inputs and outputs

Initial proposed structure, not a mandated pass count:

1. Update changed environment fields and the prepared actor poses once.
2. Prepare shadow coverage using the accepted projected-shadow behavior initially, where feasible.
3. Draw opaque and alpha-tested geometry into shared world color/depth.
4. Draw water and ordered transparent effects with explicit depth reads/writes and blending.
5. Draw necessary unit silhouettes/masks for ordinary edges and occluded-friendly outlines.
6. Apply visibility treatment, color conversion and final composition in the calibrated order; draw UI separately.

Do not force every object into one draw call. Batch compatible material/geometry groups within spatial regions. Excessively large batches defeat culling. Instancing reduces CPU submissions but does not eliminate triangles or overdraw. Three.js describes these different compatibility requirements for InstancedMesh and BatchedMesh. [InstancedMesh](https://threejs.org/docs/pages/InstancedMesh.html), [BatchedMesh](https://threejs.org/docs/pages/BatchedMesh.html)

Default to a modest forward rendering design for a custom browser pilot. Do not add deferred buffers, clustered lighting, a general render-graph framework or global illumination unless the tested workload needs them. For native pilots, use the engine's existing renderer rather than recreate it. Preserve current local-light and tactical illumination semantics.

### 4. Preserve the difficult visual features explicitly

| Feature | Required handling and failure to catch |
| --- | --- |
| Unit edges and friendly outlines | Separate normal edge treatment from x-ray outlines. Scene depth/normals cannot reconstruct a unit hidden behind a tree. Use an explicit eligible-unit mask/depth or another verified representation; never reveal tactically invisible enemies |
| MSAA and thin geometry | Bowstrings, twig cards and subpixel silhouettes need coverage tests; prior body-alpha reuse failed pixel parity. Do not assume an MRT mask or threshold recreates the existing non-MSAA mask |
| Foliage | Preserve alpha cutouts in color, depth and shadow paths; transparent card rectangles must not become opaque shadows. Alpha-to-coverage is a candidate, not an automatic visual match |
| Water and corpses | Preserve submerged body shading, surface intersection, waterline darkening, shore fade, settling and water/shadow ordering; do not paint all units after water |
| Snow | Same ground displacement, accumulation layers, shelter, footprints, melt, body coverage and shadow receiver height; use the same authoritative field |
| Lighting/color | Calibrate exposure, ambient/local light, saturation, premultiplication and tone mapping. Current per-image tone mapping is not necessarily equivalent to a new full-frame pipeline |
| Effects | Preserve flame-depth occlusion, embedded arrows, projectiles, particles and transparent sorting |

The same frame can require several passes for correctness; the goal is removing repeated per-unit setup/targets, not eliminating all passes. Three.js documents alpha testing/coverage and color-space responsibilities. Treat these as implementation guidance, not permission to change the art. [Material coverage](https://threejs.org/docs/pages/Material.html), [Color management](https://threejs.org/manual/pages/color-management.html)

### 5. Real-time exploration: separate clocks, spatial scope and streaming

Keep turn-based rules intact. For future real-time exploration, use a defined simulation step with bounded catch-up and interpolate presentation between simulation states. Decide pause/background/resume semantics deliberately; never replay an unbounded backlog after a stall. A fixed step alone does not guarantee deterministic results across runtimes. [Timestep analysis](https://gafferongames.com/post/fix_your_timestep/)

Partition render content into chunks with independent bounds, revisions and resource leases. Use a nearby prefetch ring, hysteresis and bounded admission/upload work when the player moves. Persist snow, footprints, doors, corpses and other authoritative state when a render chunk is unloaded. Rendering residency and simulation activity are different policies: unloading a mesh must not delete an enemy or reset a door.

Start with chunked visibility and loading, not a speculative enormous-world system. World Partition is evidence for separating persistent world state from spatial loading, not a requirement to reproduce Unreal's implementation. [Epic world streaming](https://dev.epicgames.com/documentation/en-us/unreal-engine/world-partition-in-unreal-engine)

Use screen-size-based detail and hysteresis for foliage, terrain and eventually units. Near-camera combat actors retain full animation quality. Distance-based animation throttling and crowd impostors change presentation and need separate acceptance. Godot's performance guidance covers culling, LOD and transparent overdraw; low draw counts alone are insufficient. [Godot 3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

### 6. Background work with bounded ownership

Retain proven navigation/environment workers. Identify pure data jobs: field preparation, chunk construction, asset decode and eventually animation math. Use stable IDs, scene generations, monotonically increasing revisions, cancellation, bounded queues and measured result-application cost. Coalesce replaceable presentation updates; never drop gameplay commands or persistent snow deposits.

For browser work, transferred ArrayBuffers move ownership; use a reusable buffer pool rather than allocate/clone entire actors each frame. SharedArrayBuffer is optional and requires deployment isolation support. OffscreenCanvas can move the renderer off the UI thread, but does not divide a WebGL context's draw submissions among CPU cores. It is a later responsiveness option after DOM dependencies are removed. [Transferable ownership](https://developer.mozilla.org/en-US/docs/Web/API/Web_Workers_API/Transferable_objects), [SharedArrayBuffer requirements](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/SharedArrayBuffer), [OffscreenCanvas](https://developer.mozilla.org/en-US/docs/Web/API/OffscreenCanvas)

Native engines also impose thread ownership rules. Godot's active scene tree is not generally thread-safe. Do not replace web-worker race hazards with unsynchronized native scene mutations. [Godot thread safety](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html)

### 7. Asset production and memory budgets

Preserve original masters, current import recipes and stable asset IDs. Generate target-specific runtime derivatives reproducibly. Extend import reports with geometry/material counts, skeleton and clip sizes, texture dimensions/formats/mips, attachment semantics, alpha modes, bounds and estimated GPU bytes. Keep procedural equipment definitions alongside model data; the GLB alone is not the whole unit.

Use shared geometry/texture residency with explicit references; actor-local mutable state; bounded render-target and corpse caches; deterministic release on scene teardown and chunk eviction. Log exclusive versus shared bytes, peak load/decode/upload residency and post-teardown residuals. Framework object counts are not total VRAM. A skeleton can be duplicated without duplicating all mesh/texture payload, but its CPU/GPU cost still needs measurement. Three.js requires explicit disposal of relevant GPU resources. [Resource disposal](https://threejs.org/manual/pages/how-to-dispose-of-objects.html)

Evaluate GPU-compressed textures as derivatives: KTX2/Basis can reduce GPU footprint as well as transfer size. PNG/JPEG file size is not resident texture size. Geometry download compression is likewise not automatically a draw-count or decoded-memory reduction. Consider vertex-cache/fetch optimization before visual simplification; test quantization and LOD in animated poses. [Khronos KTX2 extension](https://raw.githubusercontent.com/KhronosGroup/glTF/main/extensions/2.0/Khronos/KHR_texture_basisu/README.md), [meshoptimizer](https://github.com/zeux/meshoptimizer)

Prewarm only known shader/material variants for the next scene and pace uploads. Do not compile every possible equipment combination or create unlimited caches. Gracefully cancel failed loads and release partial allocations. A context/device recovery path must rebuild GPU state from retained asset/state ownership without duplicating actors.

## Native migration: what transfers and what does not

| Area | Reuse | Required work |
| --- | --- | --- |
| Model/texture/clip source | High | Validate scale, axes, bind pose, materials, skin weights, clip trims and sockets |
| Catalogs, item IDs, map content | Conceptually high | Versioned schema adapters and validation; current JS object definitions may need export |
| Combat rules and navigation | Behavior and tests reusable | JavaScript intertwined with globals cannot simply execute as GDScript/C#/C++; extract/port and compare outcomes |
| Equipment/bow/flail behavior | Definitions and expected behavior | Procedural code and per-actor state need implementation in target runtime |
| Shader effects | Equations/textures/reference images | Rewrite engine bindings and shader dialect; verify blending and pass order |
| DOM/CSS menus and Workshop | Layout, workflows and data | Native UI implementation or retain browser authoring tools with an export bridge |
| Diagnostics/tests | Scenarios, expected outcomes, log schema | New runtime instrumentation, packaged-game logging and automated replay harness |
| Save games | Stable IDs and schema intent | Explicit compatibility/version converters; no direct persistence of engine objects |

Do not migrate the Workshop editor first. It can continue producing a validated asset/scene manifest while a native runtime consumes it. This reduces the first experiment's scope and preserves the established creation workflow. A long-term two-runtime product still has maintenance cost; decide whether the browser remains an authoring tool, demo or shipping target after the pilot.

Embedding a JavaScript VM in a native engine or communicating with a separate JS process could retain some rule code, but adds packaging, serialization, threading and debugging obligations. It is not the default recommendation. A replay of existing state is useful for the rendering test, but must be clearly labeled: it does not prove that gameplay has been ported.

## Evaluation plan and measurable gates

### Gate 0 — reproducible reference package

Freeze a known R238C502 source/build manifest locally without overwriting pending changes. Export one deterministic scene and recorded animation/action/camera sequence. Include asset hashes, random seed or fully materialized generated geometry, weather fields, unit equipment, clock samples, visibility state and reference captures. Persist the reference before further optimization.

Record CPU, GPU when available, frame pacing, allocations, retained resource estimates, load/compile time, resolution/DPR, refresh rate, hardware, driver, browser/engine version and graphics mode. Separate cold start, warm steady play, rain/snow transition and streaming. Use asynchronous GPU timing where available and discard invalid samples; do not call finish or readPixels inside timed gameplay loops. [WebGL best practices](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices)

### Gate 1 — the smallest honest native slice

Build one Godot native test scene from that manifest. Begin with the production Wood Elf Archer and axe/shield Orc, then add the flail Orc as a mandatory state-ownership test. Use original textures and authored clips at different times per actor. Include representative terrain, a stream, tree/wall occlusion, normal edges, friendly outlines and shadows. Validate camera/picking, weapon scale, grips, bow draw/release and independent death before stress scaling.

Initial animation playback can be scripted/replayed. Label it a renderer test, not a rebuilt combat system. For feasibility, some effects can be added sequentially, but comparisons must identify every omission. No candidate passes the replacement gate while required snow/water/outlines are omitted.

Measure Godot Mobile and Forward+ in exported builds. Pick one supported release and pin it; record its import and shader settings. Do not compare an editor viewport with an optimized browser release or change visual quality silently.

### Gate 2 — equivalent workload and scaling

| Test | Required coverage |
| --- | --- |
| Original roster | Identical camera, visible geometry, equipment and effects; idle, walking, attack, death |
| 24 / 48 / 96 moving actors | Repeat current production types with independent clocks; report visible versus total units and appearance count |
| Appearance diversity | Use all available real production types and distinct equipment; repeated variants are NOT dozens of new unit types |
| Vegetation | Fixed specimen placements, wind, winter twig masks, dense grass, max zoom out and close camera |
| Water/weather | Crossing water, corpses, rain activation, puddles/ripples, snow accumulation/melt and transitions |
| Camera | Panning, all six orientations, continuous interpolation if supported, zoom and moving actors |
| Exploration | Repeated chunk-boundary crossings, rapid direction reversal, doors, visibility changes and unload/reload |
| Lifetime | 20 load/unload cycles and a 30-minute traversal/weather soak; failure/cancellation recovery |

Run 1080p as a provisional primary target; additionally test 720p and 1440p to distinguish resolution sensitivity. Compare same-camera seeded replays, warm both paths, alternate test order and repeat at least five times. Report median/p95/p99 frame intervals and CPU/GPU work separately; include 1% lows and counts of >33/>50/>100 ms frames. Capture pixels outside timing intervals. Disable nonessential profiling overlays for final throughput and record their overhead separately.

### Provisional budgets, not advertised specifications

For a future selected minimum machine at 1080p, propose a 60 Hz target with steady-play p95 frame interval <=16.7 ms, p99 <=25 ms and no unexplained >50 ms hitch in a ten-minute warm traversal. CPU and GPU overlap; do not add their budgets as if strictly serial. Initial engineering envelopes: main-thread critical work <=8 ms p95 and GPU work <=10 ms p95, leaving headroom for operating-system and presentation variance. These are goals to validate, not current achievements.

Set explicit memory limits after measuring the reference on that minimum machine. Until then, require no monotonic retained-resource growth across cycles, stable actor-local memory growth, bounded caches and documented load peaks. A zero-growth rule must exclude intentional bounded cache filling. Choose a plateau tolerance before testing (suggest max 5% or 8 MiB estimated owned GPU resources after warmup, whichever is larger), and separately measure process/heap memory where supported. Do not turn an estimate into a claim of exact VRAM usage.

For committing to migration, propose at least 25% improvement in p95 CPU rendering/presentation cost in the stressed equivalent workload, improved or non-regressed whole-frame pacing and no hidden GPU/memory regression. More important, the agreed shipping roster must fit the frame budget. Repeated tiny improvements alone do not justify a full engine port. These thresholds are project decision rules, not sourced industry standards.

### Correctness gates

- Identical authoritative movement/LOS/attack/reaction outcomes when gameplay is ported; replay state/event hashes and sequences against the JS reference.
- Units keep independent walk, attack, death, equipment and effect timing. Two identical actors must be able to do unrelated actions simultaneously.
- No culling-dependent footfalls, attacks, projectile release or persistent deposits; repeat at 30/60/120 Hz presentation and with simulated stalls.
- Calibration landmarks within 0.5 display pixels at reference resolution, with gameplay picking exact; scale/bind/sockets checked in source units.
- Within the same backend use exact pixel comparisons where appropriate. Across engines, classify differences in silhouettes, depth, lighting and coverage; do not weaken a single image threshold until it hides defects. User visual approval remains necessary before replacing the accepted look.
- Test ordinary and occluded outlines, winter card shadows, strings, waterline, overlapping corpses and the known crossing-water/rotation sequence.
- Worker/job shutdown, scene reload, missing assets, context/device loss and stale results fail safely and leave useful logs.

### Gate 3 — decide before expanding

If Godot passes fidelity, performance, memory and workflow gates, estimate the full gameplay/UI/effect port from demonstrated work and choose it deliberately. If it fails on a specific engine limitation or the result is marginal, run the same bounded slice in Unity URP. Do not build three full engines in parallel.

If native migration offers insufficient benefit for its cost, build the equivalent shared-world Three.js prototype behind the same presentation contract. Existing shader/rules/UI reuse may outweigh native advantages. Unreal is reconsidered if concrete world/lighting/tooling requirements justify it, not because it can show a more impressive unrelated demo.

After selection, migrate one vertical feature group at a time: actor presentation, terrain/depth/visibility, shadows/outlines, environmental fields, effects, then real-time traversal and gameplay integration. Preserve a selectable legacy reference until parity tests and accepted visual QA pass. Avoid a shipping hybrid with old per-unit offscreen bodies permanently layered over the replacement world: that preserves the suspected bottleneck and duplicate resource ownership.

## What is deliberately deferred

No WebGPU conversion, new physics-driven combat rules, automatic reduced animation quality, blanket polygon reduction, shader aesthetic redesign, mandatory asset rebaking, whole-project ECS rewrite, global illumination or custom low-level graphics engine. Each could be evaluated later for a specific demonstrated need. The renderer replacement must first reproduce the actual game.

## Immediate implementation handoff

The next implementation task is Gate 0 plus Gate 1's calibrated import/actor scene, starting with the current production archer and axe Orc. Before downloading a native engine, record the chosen supported version and required runtime/export tooling. Preserve the existing repository/backup/versioning process. No whole-game port, production switch, publication or licensing commitment has happened in this research pass.

The most consequential unresolved product choice is whether browser delivery is required. It changes the preferred deployment path, but does not invalidate the ownership, batching, scene-boundary and test work above. The other unresolved release inputs are minimum hardware, normal/stress population, required native platforms and fidelity tolerances. They should be settled using the slice's evidence rather than guessed now.

Research coverage includes CPU submission, animation ownership, instancing, depth/alpha/color, workers, native threading, streaming, asset compression, resource lifetimes, timing, commercial terms and engine migration. It is a broad primary-source review, not a claim that every engine, paper or platform has been tested. No vendor benchmark has been treated as evidence of our game's achievable FPS.
