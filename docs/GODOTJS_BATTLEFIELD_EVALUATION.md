# GodotJS battlefield integration — JS-EVAL-03

2026-12-02. The working Godot4.7.2 project and launcher are unchanged. The separate project is C:/Users/james/Tools/GodotJS-evaluation/battlefield, using GodotJS v1.1.0.beta1-4.6.1 and a separate AdventureParty-GodotJS-Battlefield-Test user-data directory. Source and asset files were copied, not hard-linked.

## Result and decision

The embedded worker runs the original browser snow accumulation module in the battlefield. Controls remain responsive and final CPU/GPU data matches. No clear overall frame-rate improvement over the Node helper was demonstrated. Do not switch production yet: the existing angular/outlined track appearance remains unresolved; a worker lifecycle diagnostic remains; the custom engine is an older version.

## Same-scene comparison

Both runs:120seconds at100% snowfall, full existing battlefield, actual snowflakes, camera unchanged, one animated actor moved along a curved path for the first30seconds, direct controls each second and actual mouse input to SnowAdd/WeatherSNOW every15seconds. Both use the same isolated4.6.1 engine and shaders. They are real-time scene runs, not identical recorded deposition traces; this is one run per mode, not a statistical benchmark.

| Measurement | Embedded GodotJS | Node helper |
|---|---:|---:|
| Median frame |12.331ms|12.351ms|
| p95 frame |13.163ms|13.494ms|
| p99 frame |14.259ms|14.145ms|
| Worst measured frame |15.539ms|18.602ms|
| Direct control maximum |0.115ms|0.112ms|
| Mouse add operation, including two awaited frames |25.888ms|26.493ms|
| Maximum queued grains |1,021,103|1,706,254|
| End-of-test backlog drain |0.123s|0.100s|
| Cached setup |2.225s|1.563s|
| Final CPU/GPU full-field equality |Pass|Pass|

Both accumulated a temporary backlog in the heavy early phase and caught up around70seconds. Do not describe either as having no backlog. The mirror into native CPU snow data cost roughly100–125ms for large batches, in addition to source accumulation; the native renderer still needs that state for contacts, bodies and constraints. GodotJS did not eliminate that processing cost.

First uncached GodotJS battlefield setup took39.195seconds. The sustained metrics start after readiness and therefore do not establish cold-start UI latency. Cached setup is much quicker. A sampled embedded-process working set was1.62GiB/private2.48GiB; not a peak or an A/B memory result.

## Fidelity checks

-20,000 original-source exact deposits: all three coat gates, retained compaction alpha, clear synchronization pass through the GodotJS bridge.
-Original footprint raster fixture:16,384samples, MAX overlap, curved sweeps and refill; maximum byte error0.
-Cached bank pass:4,096samples against the source eight-direction algorithm; maximum byte error1, including filtering, dirty halo and clear.
-Full battlefield integration: visible flakes, manual depth, water exclusion, foot contact stamping, settled corpse stamping, clear ordering, exact full-field CPU/GPU equality and teardown pass.
-Two combat exit/reopen cycles while work was active:55.82ms and65.06ms for exit plus two frames, no blocked native thread. GPU resources disposed.

These validate state and transport. They do not certify that tracks look like the browser. Captures still show angular ridges and a tinted interior. The snow geometry, shader, detail resolution, contact code and alpha retention were not simplified for performance.

## Engine adaptations

Original combat-snow-coats.mjs and dependencies are bundled into CommonJS without algorithm edits. A main-thread JS node dispatches messages to JSWorker. The native background snow thread waits on a mutex/semaphore mailbox; the scene thread does not wait for accumulation. Typed-array ArrayBuffers use bulk bindings. Native alpha remains foot/corpse compaction, distinct from the browser module's extra-height channel. Clear/recount revisions rebuild helper state as in the Node bridge. Exit closes the mailbox to release an in-flight wait; stale results are ignored.

A real shader error appeared: the track-bank pipeline required32bytes of push constants, but the native call supplied24. The isolated copy pads the block to32; no bank algorithm change. Source-parity test passes afterward. The working project was not patched.

GodotJS still logs 'worker is not explicitly terminated before garbage collected' despite explicit termination. Host session references are now removed after cancellation. No lingering test process was observed, but this diagnostic needs review before adoption; it is not proof of a persistent OS-process leak.

## Track shading finding

Both browser and native shaders explicitly darken the footprint interior with the same blue-gray multiplicative factor. Displacement/slope lighting is a separate contribution. The browser applies the factor to the lit/clamped surface; Godot multiplies ALBEDO earlier. Order alone is NOT a proven cause: multiplication commutes in a simple diffuse model. Color space, tone mapping, clamping, normals, height projection and mesh sampling still need a controlled comparison. The bright ridge/hard border must not be accepted as browser visual parity simply because accumulation bytes match. No new cosmetic replacement was applied during this integration.

## Reproduce and launch

Prepare: node scripts/godotjs-battlefield/prepare.mjs. This copies the current native project into the separate tools folder, applies only documented integration changes and builds the original JS module. Requires the downloaded GodotJS editor and esbuild from JS-EVAL-02.

Launch: Launch GodotJS Battlefield Test.cmd at the repository root. It opens the separate project, whose diagnostics label is JS-EVAL-03 / GODOTJS. The normal game launcher is untouched.

Tests: use the GodotJS executable with --path <isolated project> --script res://snow_js_sustained_test.gd (or snow_js_parity_test.gd, snow_js_integration_test.gd, snow_js_cancel_test.gd). For the same-engine Node comparison, set ADVENTURE_SNOW_NODE to the installed Node executable and append -- --snow-node-comparison. The normal working Node helper/source is reused; no JavaScript algorithm rewrite.

Raw logs, source hashes, integration scripts and machine-readable performance results are in scripts/godotjs-battlefield. No commit, push, production export or default-engine switch was performed.


## JS-EVAL-04: track sunlight correction (2 December 2026)

The isolated project now defaults to the browser daylight slope treatment. Original combat-webgl.mjs computes the snow normal only inside dynamicLighting; combat-light-shader.mjs uses it for local lamps/spells, not sunlight. The native ground shader had applied that normal to its directional sun and sky, creating a strong dark edge and bright lip. Both source and native terrain have no displaced-terrain self-shadow pass here. Self-shadowing was investigated and ruled out.

A/B keeps the same live displacement, cached bank, compaction alpha, tint, camera, and snow depth, and toggles only that extra normal response. The hard outlined rim disappears when it is disabled. The source bounded slope multiplier, compaction tint, five-tap depth sampling, bank equation, eight subdivisions and worker are unchanged. The separate override outdoor_ground.gdshader is copied by prepare.mjs; track_normal_test defaults to zero and permits reproducing the previous error in diagnostics. Native outdoor currently has no OmniLight3D/SpotLight3D. When local lights are migrated, the source slope-normal response belongs to those emitters separately; do not turn it back on globally for sunlight.

Validation: original brush fixture 16,384 samples, maximum byte error zero. Source bank test 4,096 texels, maximum error one UNORM byte. Synchronized full-scene appearance fixture passed manual depth, walk contact, settled-body stamping, CPU/GPU full-field equality and teardown. Visual inspection confirms removal of the rim; it does NOT certify complete browser visual parity. At extreme close zoom, fixed-mesh faceting remains, and maximum-depth corpse framing is still overbright. No geometry smoothing or arbitrary height scaling was applied to hide either issue.

Same-run median frame ms (old / corrected): zoom 3.5: 6.937 / 6.929; zoom 10: 6.923 / 6.954; zoom 40: 16.496 / 16.532. P95 respectively 8.275 / 8.563, 8.317 / 9.023, 18.329 / 17.935. Short 60-frame samples with another game window open: useful as a regression check, not a hardware benchmark or claimed speedup.

The first appearance fixture captured pending worker state and failed its corpse assertion. Fixed the test by draining outstanding work while suppressing fresh periodic submission, with a timeout. The corrected run passed on embedded GodotJS. Its copied log retains the older broad integration PASS label; the fixture now prints an accurately scoped TRACK_APPEARANCE_PASS label. It does not test falling flakes or sustained snowfall. No accumulation implementation changed in this pass.

Launch the separate GodotJS battlefield again to load JS-EVAL-04. Production remains unchanged. Earlier sustained snowfall/control results are retained above; this shader-only change did not rerun that two-minute workload.


## JS-EVAL-05: source displacement projection (2 December 2026)

Direct mesh audit reconstructs the browser floor fragments through its actual updateSurfaceBuffers at eight subdivisions. All 56 native binary chunks match the resulting indices and 767,880 horizontal vertex positions (1,092,096 triangles); maximum position error 0.00000190735 native units, from Float32 conversion. No extra LOD or subdivision change was introduced. Reproduce with node scripts/audit-snow-mesh-parity.mjs; it also checks the actual SCENE_STYLE projection ratio.

The browser vertex shader lifts snow by SCENE_STYLE.tacticalWallPixels / SCENE_STYLE.wallMetres = 35 / 3.5 = 10 source pixels per depth unit. Native had used model scale 1.5 / 3.048. That projects to 1.53184 times the source relief at the normal camera angle, or 1.48474 times in the previous 45-degree close-up fixture. The retained shader correction derives world lift as (35/3.5)*(1.5/64)/length(view_up.xy). This preserves source screen elevation relative to hex spacing, independently of zoom and yaw. It does not change accumulation, cut/rim data, brush sizes, grass load, actor scale, or gameplay coordinates. The camera remains orthographic and unrolled; exactly overhead viewing is not a supported browser-equivalent projection (the denominator is guarded).

snow_projection_test.gd checks the original screen-height equation against actual Godot Camera3D projection for 108 depth/zoom/pitch/yaw cases. Worst error 0.00033992 pixel, within a 0.001-pixel Float32 tolerance. The initially tighter 0.0002-pixel tolerance failed on floating-point screen subtraction; no implementation was changed to pass it.

The appearance fixture freezes the completed GPU snow field and asserts it is unchanged across projection A/B captures. It asserts completed walking stamps exist. Its movement now uses walk_presentation sample/arc/parameter and combat_timing plus production tangent-facing logic. The previous diagnostic moved sideways at an unrelated speed, exaggerating the ribbon-shaped test trail. This is a test repair, not a production movement change. An intermediate capture missed queued contacts; the final fixture explicitly submits and drains them before capture, preventing an empty field from passing.

Final embedded-GodotJS run passes curved walking stamps, three zoom captures, unchanged frozen field, corpse stamping, CPU/GPU equality and teardown. Internal image inspection shows reduced exaggerated relief and separate walking impressions. This establishes mesh and height-projection fidelity, not a pixel-identical comparison of the entire browser scene. Original eight-subdivision geometric limits remain; no blur, raymarch replacement, density increase or camera-local mesh patch was added. Maximum-depth lighting/white clipping remains outside this correction.

Short same-run median frame ms old/corrected: zoom 3.5 6.950/7.038; zoom 10 10.499/10.472; zoom 40 24.448/24.513. P95: 12.004/11.349, 13.661/12.638, 29.098/27.670. No meaningful regression observed; these are 60-frame samples with another game window open, not a standalone hardware benchmark. No worker/texture transport or sustained-snowfall algorithm changed.

The separate launcher now opens JS-EVAL-05. Restart that test window to load the new shader. Production/default engine remains unchanged. Original browser sources were read, not edited.

## JS-EVAL-06: lifecycle and Windows package evaluation (2 December 2026)

The production launcher and external-helper implementation remain unchanged. This is still a separate evaluation, not an approved engine switch.

The host now closes its bridge, queues a cooperative release behind any pending JavaScript work, waits for the release acknowledgement, then terminates the worker once. Twelve editor scene transitions completed with started/stopped balanced and no retained host sessions. This eliminates the empty JSWorker interruption errors seen when terminating an executing callback. It does not prove arbitrary application shutdown is clean: forced application exit still terminates active work.

The remaining editor message "worker is not explicitly terminated before garbage collected" is an upstream diagnostic defect: Worker::terminate requests finish but retains the registry entry until global Worker::finish; the finalizer incorrectly treats registry membership as proof of missing termination. worker-finalizer.patch tests the finish-request flag instead and retains the warning for genuinely abandoned workers. git apply --check passes against the preserved 1.1.0.beta1-4.6.1 source. THIS PATCH HAS NOT BEEN COMPILED OR RUNTIME-VERIFIED. No C++ compiler/Windows SDK was found locally. The release template not printing a debug warning is not evidence of a fix. Rebuilt editor/template validation remains an adoption gate.

Windows release packaging uses the official GodotJS 4.6.1 V8 template. package.mjs reproduces preparation, worker bundling, export, and the bundled external Node fallback. The separate dist directory includes the executable/PCK and Node 24.23.0 plus license. Node ZIP was checked against the official SHASUMS256.txt. This diagnostic package is about 812 MB of PCK data and includes test resources; it is not a size-optimized distribution. Other operating systems have not been tested.

Release templates did not execute the --script test entry as expected; that attempt only opened the application. Tests now use an explicit package main scene and -- --evaluation-transitions, with real conditional failure checks rather than release-disabled assertions. Normal startup loads app.tscn.

Packaged embedded test: 12 transitions, including leaving during initialization and active snowfall, all workers started/stopped balanced, setup object count consistently 1698. First cold run had a 27.387-second scene exit while initialization completed; subsequent exits were 40.736–76.641 ms. Cooperative worker drain ran separately and took up to 1.385 seconds. Cold-start cancellation is NOT solved. Static-memory monitor returned zero in release and is not useful leak evidence.

Packaged fallback: initial tests found a teardown pipe race. Early main-thread close is now exclusive to the JS bridge; external pipe closure remains owned by its worker thread after completion. Framed reads also collect partial buffers and validate metadata. Corrected four-transition run passed without logged errors, including initialization exits (863.908–959.192 ms) and active-snowfall exits (62.716–76.155 ms); setup object count stayed 1694. These are short lifecycle tests, not new sustained-snowfall benchmarks or cross-machine performance claims. Prior sustained/parity results remain recorded above.

Remaining gates: compile and validate native finalizer patch; address cold initialization cancellation; exercise busy application quit; recheck sustained snowfall on the final candidate before switching. No claim of complete visual parity, deployment, commit, or push is made.

Reproducible JS-EVAL-06 package retest: another 12 embedded transitions passed (exit 48.466–82.254 ms, worker drain up to 1.344 seconds), with all 12 sessions stopped and object count 1698. No remaining external snow-helper process was found after fallback teardown.

## JS-EVAL-07: native build and cancellable initialization (2 December 2026)

Installed Microsoft Visual Studio 2022 Build Tools 17.14 (MSVC 14.44.35207), Windows SDK 10.0.26100, Python 3.13.17, and SCons 4.11.1. Tools and engine sources are local, outside OneDrive. Godot source is pinned to 4.6.1-stable / 14d19694e0c88a3f9e82d899a0400f27a24c176e; the preserved GodotJS 1.1.0.beta1-4.6.1 source is copied into its modules/GodotJS directory and the finalizer patch applied there. V8 12.4.254.21 and libwebsockets 4.3 are the module's pinned prebuilt dependencies. Original downloaded editor and production fallback are preserved. build-patched-engine.ps1 reproduces the local build. Evaluation uses Vulkan; these custom builds disable D3D12 and AccessKit, and are not equivalent to a fully featured official distribution.

The editor build completed successfully. Targeted lifecycle fixtures prove that explicit termination no longer produces the misleading finalizer warning, while an intentionally abandoned worker still does. Two initial fixture errors (a name colliding with Node.ready and the wrong worker-parent export) were corrected before accepting the test; failed logs are retained under .local. The negative control uses GODOTJS_ABANDON=1 explicitly.

The cold exit stall was a main-thread join waiting for uncancellable GDScript field initialization, not JavaScript deposition. A shared mutex-protected cancellation token is checked between terrain rows and 4096-element blocks of the eligible/recount loops, and between shelter rows. The worker discards cancelled jobs before publishing or caching them. Completed numerical operations, original brush/deposition code, field size, and track data are unchanged. Six deliberately uncached exits on the patched engine passed at 51.921–85.281 ms; six earlier tests under compilation load were 85.335–141.028 ms. This fixes scene-exit latency, not the total cost of a completed cold initialization.

The evaluation-only shutdown autoload disables automatic immediate window quit, frees the scene, waits for cooperative worker release, and then quits, with a bounded failure timeout. Both cold initialization and active-job close tests passed with started=stopped=1 and active=0, without worker errors. A separate process kill or crash is not covered. Source parity still passes 20,000 exact deposits and 16,384 track samples; the parity fixture now drains its worker before quitting.

Do not treat the first sustained attempts as passes: one run under compilation load missed a drain deadline; two longer runs stopped on an intermittent synthetic mouse-click assertion. The fixture now logs the clicked control geometry and captures a failure image, uses explicit failure checks compatible with release builds, and has a timeout. Final unloaded and packaged results are recorded below when available.

Final validation on the patched binaries:
- Editor: 12 repeated scene transitions passed with balanced sessions and no worker warnings. Scene-object count remained 1794; this is not a comprehensive native heap leak audit.
- Release package: six forced-cold cancellation cycles passed, 63.795–72.302 ms exits. Twelve mixed initialization/snowfall transitions passed, 41.160–88.797 ms exits; cooperative JS retirement completed separately within 1.361 seconds. Scene-object count remained 1699.
- Two-minute release snowfall: PASS, CPU/GPU snow fields byte-exact, no helper errors, final backlog drained in 0.129 seconds. Frame median 10.772 ms, p95 11.373, p99 12.360, maximum 13.829. Direct control max 0.251 ms; synthetic mouse two-frame max 21.444 ms. Cached setup 2228.522 ms. Earlier intermittent click failures were not reproduced in this final package run; no product-side click fix is claimed. This is one machine/run, not a controlled GodotJS-vs-Node speed comparison.
- Packaged external fallback: four transitions passed, exit 63.952–1413.676 ms (initial helper setup can still delay its own exit), no remaining snow helper process after completion. Packaged close during cold initialization and active jobs also passed with balanced embedded-worker sessions.
- Completed uncached editor initialization: 40,349.441 ms, frame median 10.570 ms and maximum 62.846 ms, CPU/GPU exact. Initialization itself remains expensive GDScript work. This pass removes the multi-second main-thread join on cancellation; it does not claim to make a complete cold field initialize quickly. Cache bypass was verified. This distinction is an explicit remaining performance limitation.

The separate Launch GodotJS Battlefield Test.cmd now uses the rebuilt editor via launch.ps1. The standalone evaluation is C:/Users/james/Tools/GodotJS-evaluation/dist/GodotJS-Evaluation.exe; its sibling Launch External Helper.cmd selects the bundled Node fallback. Normal production Launch Snow V8 Test.cmd and production files were not changed. No automatic production switch, commit, push, or deployment. Retain the external helper while deciding adoption. New code and tests preserve the original deposition algorithm and track detail; no replacement accumulation mechanic was introduced.

## JS-EVAL-08: measured cold-initialization optimization (2 December 2026)

The 40-second cost was predominantly interpreted initialization work, not asset reads or GPU upload. Instrumented uncached baseline (same editor/battlefield): input reads 174.670 ms; allocations/ramp 70.652 ms; terrain/limit raster preparation 11,478.458 ms; canopy shelter plus an unnecessary initial recount 6078.899 ms (892.350 ms of that recount); water eligibility plus the main recount 18,797.145 ms (17,157.689 ms recount); constraints 1987.362 ms; cache write 670.211 ms; JS bridge initialization 1447.914 ms. Kernel execute total 38,413.088 ms; complete ready time 40,769.886 ms. Nested timings overlap and must not be summed twice.

Direct original-code comparison: js/combat-snow-coats.mjs recount uses row-local counters, typed arrays and a linear Fenwick build. The native port performed nested packed-array mutations, per-texel function calls and invariant Dictionary lookups in its hottest loops. scripts/benchmark-browser-snow-recount.mjs invokes the original module's actual reindexing on the retained 4096-wide field: 268.754 ms for that stage on this machine. That is not a complete browser startup benchmark and should not be compared with the entire 40-second setup.

Changes remain separate evaluation overlays in optimize-cold.mjs / snow_recount.inc, applied reproducibly by prepare.mjs: cache typed terrain inputs once, use local packed bitsets and row counts then assign them once, inline the same coverage expression with an exact zero-value fast path, hoist invariant canopy coordinates/phase/core out of pixel loops, and avoid recounting before eligibility is initialized. Dynamic water/shelter recounts remain supported. Cancellation checkpoints remain. No field-resolution reduction, grain/brush change, track smoothing, or alternate accumulation algorithm.

Results: editor cold setup fell from 40,769.886 to 19,497.332 ms (about 52% reduction). An intermediate 20,519.651 ms profile measured terrain 5809.051 ms, shelter 2689.046 ms, recount 6043.132 ms; the subsequent zero-value fast path reduced the total further. Standalone release cold setup measured 14,729.304 ms; it is a different build configuration, so do not present that as the same-build percentage improvement. Cached release setup measured 2031.076 ms.

Parity: a preserved, compressed pre-optimization field snapshot matches all 25 initialization fields exactly at 4096², including terrain heights, depth limits, exposure, constraints, bitsets, Fenwick rows and eligible spans. CPU/GPU field equality also passes. Mixed/empty/water-change regression cases across 32,33,64,65,128 widths pass against the original native kernel. The first odd-width test exposed a difference in bit positioning; the optimization was corrected to preserve the native global-bit convention (production 4096 is word-aligned). Original JavaScript deposition parity passes 20,000 deposits. Reference snapshot: C:/Users/james/Tools/GodotJS-evaluation/cold-reference-07.bin; the test explicitly bypasses cache.

Packaged two-minute snowfall PASS: CPU/GPU exact, control maximum 0.119 ms, synthetic two-frame mouse maximum 21.709 ms, median frame 10.825 ms / p95 11.510 / p99 12.281 / max 20.063, final backlog drained in 0.127 seconds. Source formulas and field data remain unchanged. These are single-machine regression measurements, not a new controlled comparison of embedded V8 and external Node.

Additional original/browser resource difference found: combat-snow-shelter.mjs builds a separate 1024² mask and samples it bilinearly into the coat exposure field; the native port directly evaluates canopy geometry over its 4096² field. The 16x difference is in shelter raster area, not in the retained 4096² snow/track field. This pass deliberately retains the existing native mask values to keep exact-field validation; source shelter-resolution/sampling parity remains a separate follow-up. Browser water/exposure changes are revision driven; no claim is made that all resource/update differences have now been eliminated.

Cold setup is improved, not instantaneous: remaining terrain, canopy and index loops still execute in GDScript. The external helper, original browser source, original native implementation, and normal production launcher remain intact. The separate evaluation launcher/package carry JS-EVAL-08. No production switch, commit, push or deployment.

Final cancellation/fallback checks: six packaged forced-cold cancellations passed at 80.042–109.122 ms; four packaged external-helper transitions passed with balanced teardown. The original curved-sweep/overlap/refill track fixture passed all 16,384 samples with maximum byte error zero.


## JS-EVAL-09 � worker-owned cold initialization (2026-12-02)

The isolated evaluation now builds terrain/water eligibility, shoreline limits,
canopy exposure, packed constraints, eligible spans, and initial coverage indices
inside the embedded JavaScript worker. The original `combat-snow-coats.mjs` builds
the index and remains the deposition implementation. Its initialized state is
retained, avoiding a second initialization before the first deposit. GDScript
receives packed arrays; small brush metadata/ramp setup and GPU upload remain
native. The external Node comparison path retains the verified native initializer.
Production launchers and the original browser sources are unchanged.

The adapter preserves the existing 4096 field and native units/float32 terrain
math. Canopy lobes follow `combat-snow-shelter.mjs`, with the existing native
4096 raster and Vector2 length rounding retained. This is not a claim that the
browser's separate 1024 bilinearly sampled canopy resource has been migrated.
Foot/corpse displacement and track shading are not changed in this pass.

Initialization messages use full-precision JSON for small numeric metadata and
binary buffers for raster inputs/results. Default JSON precision produced one
1-byte exposure difference out of 16,777,216 texels; full precision removed it.
All 25 saved full-map fields then matched the pre-optimization reference exactly.
The initializer/source hash is included in the cache key. Failed preparation
cancels the native job instead of publishing a partial field. Large response
buffers are not retained in diagnostic stats.

Initial same-editor cold comparison: 4,123.073 ms, versus 19,497.332 ms in 08 and
40,769.886 ms before cold optimizations. Median frame 10.639 ms; worst startup
frame 163.198 ms. This still has a bulk-transfer/upload hitch; it is not a claim
of completely hitch-free startup.

The first editor sustained test stopped at a synthetic mouse assertion. The
fixture supplied viewport-local control coordinates to `push_input` with its
screen-coordinate default. Both runner forms now explicitly specify local
coordinates. Acceptance results are recorded below after retesting; the failed
run is retained, not counted as a pass.

Final validation (logs alongside evaluation scripts):
- All 25 cold fields exactly equal the retained reference, including canopy and constraints.
- Original source parity: 20,000 deposits and all coat gates; 16,384 track samples, max byte error 0.
- Final packaged 120-second cold snowfall: setup 3,964.967 ms, median frame 10.572 ms,
  p95 11.202 ms, p99 11.939 ms, maximum 12.956 ms during sustained sampling.
  Direct control calls at most 0.090 ms; synthetic click completion over two frames
  at most 21.399 ms. Peak temporary queue 4,793.69 grains, drained in 0.115467 seconds;
  final CPU/GPU fields exactly equal. No helper errors or shutdown warnings.
- Twelve packaged JS transitions: balanced 12 starts / 12 stops, zero active workers.
- Six forced-cold cancellations: 61.922�82.848 ms; all workers drained.
- Four packaged external-helper transitions passed. Separate forced-cold fallback
  with ADVENTURE_SNOW_NODE configured also matched all 25 fields, 19,410.448 ms.
  An initial editor fallback check omitted that environment variable; it is not
  counted as a successful helper run. The cold parity fixture now rejects helper errors.

Use `C:/Users/james/Tools/GodotJS-evaluation/dist/GodotJS-Evaluation.exe`
for the separate release evaluation (JS-EVAL-09). Its `Launch External Helper.cmd`
uses the retained bundled Node fallback. Production has not switched. Performance
is measured on this machine, not validated across lower-spec hardware. User visual
QA remains separate from these exact-data and runtime tests.


## JS-EVAL-10 � browser-resolution canopy (2026-12-02)

The embedded-JS evaluation now builds the original 1024 x 1024 canopy and samples
it with the original browser bilinear function. `build-shelter-source.mjs` extracts
`configureSnowShelter` and `snowExposureAt` directly from the preserved browser
module, supplying lightweight uniform/texture holders instead of importing Three
render objects into the worker. The browser file itself is unchanged. Native tree
records default to irregular canopies, as they did before; explicit flags remain
supported. Samples are rounded to native byte exposure at the adapter boundary.

Cold initialization and later tree/canopy changes use this same path. Unchanged
tree lists skip rebuilding. Original accumulation fields and track resolution
remain 4096 x 4096. Snow/deformation code is unchanged. Cache signatures include
the canopy source and adapter, preventing reuse of the previous direct-raster mask.

Memory qualification: the source canopy is 1 MiB, but the existing native exposure
mirror is still 16 MiB at 4096 resolution, and the original accumulation module
still has its per-texel float exposure. This change reduces canopy rasterization
work and restores browser sampling; it does NOT claim a net 15 MiB memory saving.
Removing those mirrors requires changing their consumers separately. The external
helper remains the previous verified fallback, including its old canopy raster.

Validation: 50,380,800 sampled bytes match the actual browser module over full-size
and small fields, overlapping trees, empty canopy, and edge-of-map trees. The
Godot worker add/remove/edge tests match the same fixtures and retain compaction.
All 19 canopy-independent cold fields match the saved pre-optimization reference;
the six canopy-dependent fields are intentionally no longer compared with the old
4096 direct raster. Original regressions pass: 20,000 deposits and 16,384 track
samples (zero track byte error). Same-editor cold setup 4,136.893 ms; no speedup
claim versus 09. Release sustained-test results follow below.

Final packaged JS-EVAL-10: 120-second sustained snowfall passed; cold setup
3,748.429 ms, median frame 12.056 ms, p95 12.747 ms, maximum 14.659 ms during
sampling. Control calls <=0.087 ms; synthetic clicks <=25.791 ms across two frames.
Temporary queue drained in 0.134852 seconds; CPU/GPU snow data exactly equal;
clean teardown. Measurements are for this machine. User visual review is separate.


## JS-EVAL-11 � combat camera

Restored source-derived combat framing and live ranged toggle. See native/godot/COMBAT_CAMERA.md for rules, projection adaptations and validation. Packaged release camera test passed; snow and external-helper paths retained.


## DEV-JS-12 � promoted to main development (2026-12-02)

The user approved promotion. `scripts/run-godot.mjs`, `.local/godot.json`, and
`Launch Adventure Party.cmd` now select the pinned patched GodotJS build. Main
output is Tools/GodotJS-development, with its own user-data directory. Evaluation
11 and Godot 4.7.2 remain available; the external helper remains selectable.
See GODOTJS_DEVELOPMENT.md for commands, source ownership, source/toolchain pins,
checks, and rollback. This supersedes earlier statements that GodotJS is only a
side evaluation; it does not claim publication or Mac/Linux release validation.
