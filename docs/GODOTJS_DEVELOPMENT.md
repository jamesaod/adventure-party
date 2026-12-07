# Main development: GodotJS (DEV-JS-19.1)

GodotJS is the default development path as of 2026-12-02. This is a local Windows
development promotion, not publication or cross-platform release qualification.
The older browser source, assets, Godot 4.7.2 engine and JS-EVAL-11 build remain.

## Start and build

- Double-click `Launch Adventure Party.cmd` at the repository root to prepare current
  sources and run the main development project with the patched GodotJS editor.
- `Launch Adventure Party External Helper.cmd` selects the retained external Node
  snow helper. No code edits or engine swap are needed.
- `node scripts/run-godot.mjs verify` verifies the exact pinned tool binaries/patch.
- `node scripts/run-godot.mjs prepare` rebuilds the development project from sources.
- `node scripts/run-godot.mjs editor` opens it in the GodotJS editor.
- `node scripts/run-godot.mjs test` (or `test-gpu`) runs the focused camera, original
  snow deposit/track, and combat timing gates. This is not the complete historical suite.
- `node scripts/run-godot.mjs script res://NAME.gd` runs an individual native fixture.
- `node scripts/run-godot.mjs assets` explicitly runs the existing full asset/fixture
  generation pipeline with the pinned engine; ordinary play does not rebuild assets.
- `node scripts/run-godot.mjs package` exports the standalone development build:
  `C:/Users/james/Tools/GodotJS-development/dist/AdventureParty.exe`.
  Keep its sibling PCK and fallback folder with it. `Launch External Helper.cmd`
  in that folder selects the bundled fallback. A shortcut should target this EXE.

The standalone executable is a snapshot; use the root launcher for current code,
and run `package` after edits to refresh a shortcut's executable.

## Source ownership

Edit `native/godot` for shared game/presentation sources and generated assets;
`scripts/godotjs-battlefield` owns the JS worker, bridge, integration patches,
fixtures and build scripts. The historical directory name is retained deliberately.
The original algorithms remain in `js/combat-snow-coats.mjs` and
`js/combat-snow-shelter.mjs`; do not replace them with visual approximations.

`C:/Users/james/Tools/GodotJS-development/battlefield` is generated output. Do not
make lasting edits there: preparation overwrites it from the source locations.
Project data uses `AdventureParty-GodotJS-Development` under AppData/Roaming;
the legacy and evaluation user-data directories remain separate and untouched.
No project or build data should be written to OneDrive.

## Pinned engine and reproducible inputs

`toolchain-lock.json` records binary SHA-256 and worker-patch SHA-256. The main
launcher/preparation/package commands reject mismatches. Local paths are centralized
in `development.mjs`; binaries remain under their established GodotJS-evaluation
installation directory to preserve the verified toolchain rather than relocating it.

Pinned source: Godot 4.6.1-stable, commit
14d19694e0c88a3f9e82d899a0400f27a24c176e; GodotJS 1.1.0.beta1-4.6.1;
V8 12.4.254.21; libwebsockets 4.3. These are the tested versions, not stock Godot 4.7.2.

To reconstruct the engine: use the pinned Godot source, copy the preserved GodotJS
release source into `modules/GodotJS`, apply `worker-finalizer.patch` from within
that module, and retain its dependency lockfiles/prebuilt dependency versions.
The current prepared source tree is `C:/Users/james/Tools/GodotJS-evaluation/build/godot`;
the unpatched GodotJS source remains in its sibling `source` directory.
Use Visual Studio 2022 Build Tools 17.14/MSVC 14.44.35207, Windows SDK 10.0.26100,
Python 3.13.17, SCons 4.11.1, pnpm 10.11.0 and Node 24.23.0. Run
`build-patched-engine.ps1 -Target editor` and `-Target template_release`.
Flags: platform=windows arch=x86_64 d3d12=no accesskit=no debug_symbols=no -j8.
Vulkan is retained; D3D12 and AccessKit are not enabled in this custom build.

These are reproducible source/build inputs, not a guarantee of bit-identical binaries
on a different machine. Rebuilds/upgrades require the acceptance gates before
explicitly replacing the binary hashes. Never update hashes automatically to bypass
verification. `node scripts/configure-godotjs.mjs` configures a prepared local
installation and preserves a non-JS config once; it refuses to overwrite an existing
legacy config. Additional machines/platforms need their own installation and testing.

## Rollback and preservation

The verified pre-promotion ZIP and SHA-256 manifest are at
`.local/rollback/pre-godotjs-default-20261202`. It contains 1,220 source/generated
files including the native project, integration/build scripts and previous config.
The original browser source/assets remain in the repository and existing Proton
full backup; this promotion does not delete or rewrite them.

- `Launch Snow V8 Test.cmd` still runs the prior Godot 4.7.2 external-helper route.
  It now explicitly reads `.local/godot-legacy.json`.
- `node scripts/run-godot.mjs legacy play` uses the preserved original build runner.
- `Launch GodotJS Battlefield Test.cmd` and the existing JS-EVAL-11 standalone
  executable remain the previous evaluation checkpoint.
- To restore old defaults, restore `scripts/run-godot.mjs` and `.local/godot.json`
  from the checkpoint. Keep the legacy config for the explicitly named old launcher.
  Do not restore an entire old asset tree over newer work without checking differences.

Mac/Linux, lower-spec GPU testing and release distribution remain separate work.


## Promotion validation

Default launcher verification and the focused development gates passed. The
packaged camera fixture passed, as did 12 embedded-JS scene transitions and four
external-helper transitions, with no active workers left. The old launcher was
also smoke-tested and still reports Godot 4.7.2. Assets were reused from the
verified current exports; the explicit full asset rebuild command was syntax
checked, not rerun for this promotion.

The fresh user-data profile exposed a camera easing timing issue: it accumulated
frame delta instead of using browser-style elapsed wall time. This was corrected
before the final development export. The camera fixture now awaits completion
with a bounded deadline rather than assuming startup will never stall a frame.
The previous JS-EVAL-11 executable remains unchanged as a checkpoint.


Final standalone sustained snowfall: 120 seconds, forced cold setup 3,490.581 ms;
median frame 10.207 ms, p95 10.864 ms, maximum 16.238 ms during sampling. Direct
control calls <=0.093 ms; two-frame mouse completion <=20.69 ms; queue <1 grain,
0.091125-second drain; exact CPU/GPU data and clean teardown. These measurements
are from this machine. Source parity, lifecycle and fallback acceptance passed.
A versioned local Proton checkpoint includes source/config deltas, the verified
pre-promotion rollback ZIP, the main standalone build, and pinned tool binaries.
Local copies are SHA-256 verified; remote cloud synchronization is not asserted.

## DEV-JS-13 blood follow-up

Blood emitters now follow posed bone positions during falling and settling. Arrow
bursts use the solved surface impact and incoming flight tangent, with a ten-degree
half-angle cone. Original burst counts, lifetimes and bounded storage remain.
The explicit directional spray is a requested change to the browser radial effect.
Validated combat_blood_test.gd (origin, cone, bone descent, translation, death,
visibility and expiry) and projectile_timing_test.gd (36 fixtures plus native shot).
Visual acceptance remains with the user.

## DEV-JS-14 snow contacts and target turns

Target turns follow the shortest arc over 0.08–0.45 seconds before attack windup.
Guard and simultaneous leaving attacks use the same presentation path; budgets
and release offsets are unchanged. Contact times use a monotonic clock across
animation changes, preserving the original browser pivot/sweep interpolation.

Skin-owned bone-local bounds are cached once per model/weapon support key. Their
posed projections and underside height drive the existing swept compaction
brushes during falling, prone poses and corpse translation. This is the requested
extension beyond the original foot-only/live and final-body-only native path.
The final full-depth silhouette stamp is no longer sent. Base snow remains;
existing union banks and refill are retained. These are articulated brush volumes,
not per-frame full-mesh triangle collision.

Puddle margins taper over 2 cm of terrain height above water using the spare
constraint channel, with no additional full-map texture. Stream limits remain.
Snow ambient light is multiplied by 0.5 at full snow coverage through material AO;
direct sun is unchanged, and environmental day/night illumination still applies.

Standing pivots retain the original foot brushes; full articulated bounds are only
projected for death/prone poses, avoiding additional per-frame work for idle units.
Validation: snow_contact_revision_test, snow_source_parity_test (16,384 exact
samples), projectile_timing_test and guard_test passed.

Two-minute editor and standalone snowfall/control tests passed with exact CPU/GPU
fields and clean teardown. Before the final standing-contact optimization, the
standalone median/p95 were 16.783/17.945 ms; direct controls peaked at 0.068 ms.
These are local-machine measurements, not a cross-hardware guarantee.

## DEV-JS-15 Workshop foundation

See NATIVE_MOB_WORKSHOP.md. Adds isolated editable source revisions, per-MOB
conversion and runtime GLB loading for the existing actor. No Workshop UI or
battlefield catalog replacement yet. Original browser assets remain unchanged.

## DEV-JS-16: native Workshop editor

Title-menu editor, original-rule background service and standalone asset distribution.
Versioned native drafts and ZIP export preserve browser sources. Supported generated
MOBs activate for new encounters; unsupported combat features fail explicitly.
See NATIVE_MOB_WORKSHOP.md for controls, tested paths and remaining parity limits.

## DEV-JS-17: Workshop appearance and hand/flail controls

Original body-tone equations, isolated equipment materials and underwater pass;
original non-accumulating hand corrections baked into animation keys; hand/flail
controls and catalog inventory picker. Native combat capability gates remain.

## DEV-JS-18: equipment fitting

Original reusable hand calibration and eligible off-hand presets; visual local axes
and live hand attachment nudges checked against source rebuilds. Off-hand previews
work; off-hand combat rules remain gated. Original saved fits and ZIP data retained.

## DEV-JS-19 Workshop restoration

Original six-stage Workshop workflow is now the main entry and local package.
See [validation and rollback](WORKSHOP_LAYOUT_RESTORATION.md). Browser sources,
assets and the external snow helper remain preserved.

## DEV-JS-19.1: cold editor export repair

Two separate causes were resolved without an engine-version upgrade:

1. esbuild emitted WorkshopLogic as an anonymous class expression. GodotJS editor
   discovery could not find its name and passed an empty ClassDoc to DocTools.
   `workshop_logic.js` is now an unbundled named Node adapter; original pure logic
   is bundled into `workshop_logic_bundle.js`. Its resource URL is explicit because
   this pinned module resolver mishandles a root-relative `./` resource import.
2. GodotJS `generate_resource_types()` entered V8 during post-import callbacks
   without Isolate::Scope or Context::Scope. The recorded two-line
   `editor-resource-scope.patch` adds those scopes, matching `generate_types()`.
   Cold import/export previously crashed at that callback. Automatic resource-type
   generation remains enabled. Unused generated `gen/godot/*` editor wrappers are
   excluded from the runtime export; original game assets are not excluded.

Editor rebuilt from the same Godot/GodotJS source versions with:
`python -m SCons platform=windows target=editor debug_symbols=no d3d12=no skip_js_runtime=yes -j12`.
Existing generated JS/dependencies and the worker-finalizer fix are retained.
Release templates are unchanged. Updated editor binary and patch SHA-256 hashes
are required by `verifyToolchain`; no verification bypass was introduced.

`node scripts/test-godotjs-cold-export.mjs` preserves the old generated cache and
runs two exports from empty caches, requiring class discovery and zero warnings,
errors or crashes. Verified passes: 14.089 s and 15.713 s on this machine.
Packaging now rejects diagnostics even when Godot exits zero and saves `export.log`.

Rollback editor binaries:
`C:/Users/james/Tools/GodotJS-development/checkpoints/editor-before-export-scope-fix-20261203`.
Prior package and toolchain lock:
`C:/Users/james/Tools/GodotJS-development/checkpoints/DEV-JS-19-before-export-fix-20261203`.

Final DEV-JS-19.1 gates passed: combat camera, 20,000 exact snow deposits,
16,384 exact track samples, melee/ranged timing, 87 Workshop timeline fixtures,
and standalone Workshop save/reopen/activate/battlefield/return/teardown.
Final export log contains no warnings, errors or crash diagnostics.

## DEV-JS-19.2 window and Workshop repair

Standalone launch defaults to fullscreen. F11 or Alt+Enter toggles fullscreen; -- --windowed starts windowed. Previous window geometry is restored; Escape retains gameplay/Workshop behavior. Native and standalone fullscreen/windowed tests passed. Equipment selection now refreshes attachments immediately without overwriting the old item fit under the new selection. Packaging refuses to overwrite a running distribution.

## DEV-JS-20: meadow battlefield

Meadow plant-clump geometry is now the outdoor default, with shared wind, snow and unit clearance, density controls and screen-size mesh LOD. See MEADOW_CLUMPS_DEV_JS_20.md for source provenance, adaptation details and validation. Original grass remains selectable. Local development only.


## DEV-JS-22 - local hex transition trial

Environment / Native Diagnostics: HEX TRANSITIONS TEST selects curved ribbons and toggles shared surface/coverage blending; FOCUS HEX TEST frames the test at axial (-13,6). Off keeps curved ribbons for comparison; choose Original separately to restore original grass. Default remains original grass and trial off. A cached 256-square RGBA weight texture spans 24 world units: grass/soil/litter weights plus region coverage. Uses production axial hex coordinates, radius-four assignments, compact radial blending at edges and three-way corners, and a small continuous spatial warp. World-space texture sampling avoids restarts at hex edges. Ribbon survival and height use the same map. GPU discard preserves stable roots and instant switching but does not eliminate vertex processing for removed ribbons. Existing grass/soil and forest_leaves_04 assets are reused. No gameplay map, seasonal, tree-placement or lighting changes. This is an initial material-transition prototype.

### DEV-JS-22.1 - bare soil and dense grass edges

At user request, both non-grass hex categories now use the existing dirt-path-v1 soil sampler at the existing world-space /3 scale, with the existing wet_soil rain/bank response. No leaf-litter substitution remains in this trial. Grass removal is a coherent spatial cutoff at bare weight .35, not randomized per-clump thinning; surviving ribbons retain full height and density. While the trial is enabled, the existing wear mask also clears grass from the established bare patches. Toggling off restores the previous ribbon rendering. Lighting and water collection algorithms are unchanged. Inspected the actual battlefield capture: clear interiors with dense irregular edges.

### DEV-JS-22.2 - usable time controls

Moved fixed-reference lighting toggle next to the existing 24-hour time slider. Slider uses 15-minute increments and automatically selects dynamic solar lighting. Added 06:00, noon, 18:00 and midnight preset buttons. Fixed-reference toggle restores the prior lighting without changing remembered time; TAA, AO and Filmic remain. No automatic clock progression. time_controls_test.gd validates real HUD signals, all presets, midnight sun off, reference restoration and quarter-hour slider labels.

## DEV-JS-23 - fresh GPU grass example

Optional Environment / Native Diagnostics / FRESH GPU GRASS EXAMPLE selects a new implementation and frames its bounded 24-by-24-world-unit battlefield patch. Default original grass remains available. New compute placement, compacted MultiMesh buffers and GPU-written indirect counts; new cubic Bezier blades (15/7 vertices), camera-driven geometry selection and vertex wind. No prior grass geometry, textures or placement code reused. Existing terrain height, bare/water masks, clearance and scene lighting are environmental inputs. Smooth overlapping growth fields replace the first revision's visible Voronoi cells. Freeze wind and green-to-dry controls are included.

CPU bakes terrain inputs once; placement recomputes on camera/settings changes on the main RenderingDevice render thread. 36 tiles, 9216 maximum candidates each, two geometry buffers: about 42.5 MB of instance storage. Not the talk's streaming ring-buffer architecture. No occlusion culling, blade shadow rendering, far terrain proxy, authored flower streaming, snow treatment or wind motion vectors yet. Pinned engine indirect-command-buffer disposal workaround explicitly frees command RID after the owning MultiMesh; engine binaries are unchanged.

Fresh graphical fixture passed indirect counts (292205 visible), offscreen zero count, coarse view and original-grass restoration without resource leak errors. Measured median 4.975 ms whole frame on RTX 3070 with AI and VSync disabled, limited patch only; this is not a full-battlefield performance claim. Existing camera, snow parity and combat test gates passed. Visual parity with Ghost of Tsushima is not claimed; material and blade readability still need iteration.


### DEV-JS-23.1 - longer overlapping dark green blades

Fresh example only: approximately doubled curve scale and tripled blade half-width, broader arch with drooping tips, darker forest-green palette and independent per-blade brightness. Reduced candidate retention to 32% to make room for larger overlapping leaves. Decoupled retention and facing randomness from blade height; widened direction variation to avoid combed growth fields. Expanded tile bounds for lateral blade reach and increased projected-height estimate for geometry LOD. Existing scene lighting unchanged. Targeted graphical generation/culling/LOD/restoration fixture used for validation. This remains a bounded prototype, without grass-cast shadows or complete distant coverage.

### DEV-JS-23.2 - physical 18-inch grass calibration

RenderScale.AUTHORED_TO_WORLD is 1.5/3.048, so 0.4572 m (18 inches) is 0.225 world units. Compute normalizes each blade's seven-segment Bezier apex to this target with 15% individual and 5% growth-field variation (roughly 15–21 inches). This corrects the oversized DEV23.1 blades; width is reduced to match. Candidate retention is now 100% rather than 32% for shorter-blade coverage. LOD uses calibrated 0.225 height. Fresh example button resets GrassHeight to 100%, so an earlier slider setting does not silently rescale the calibration. Wind remains horizontal curve deformation and does not change the apex height. Coarse geometry/morph may slightly reduce the apex.

Actual battlefield fixture passed generation (292205 visible), offscreen culling, coarse view and original restoration. RTX3070 median 10.567 ms (~95 FPS), versus previous 10.793 ms; bounded patch, AI/VSync disabled, whole-frame timing, not full-map performance. Existing lighting unchanged.


### DEV-JS-23.2 performance audit

Added opt-in backend CPU submission/GPU timestamp instrumentation and profile_lod_override (-1 default). Normal rendering unchanged. Repro graphical scripts: fresh_grass_profile.gd and fresh_grass_detail_profile.gd; outputs user:// JSON/screenshots. 3 alternating passes, 100 warm-up +300 frames/mode, RTX3070, 1440x922, AI/VSync off, frozen grass wind. Exact GPU buffers copied once to direct MultiMesh controls, excluded from timings. Cached GPU vs direct CPU-populated same blades: 5.103 vs5.206 ms whole frame, 4.546 vs4.630 ms GPU viewport: no persuasive major steady-state gain. GPU regeneration: .0733 ms GPU, .080 ms CPU submission; synthetic CPU reupload: .952 ms CPU submission, not original grass behavior. Detail run incremental GPU cost above hidden grass: 2.598 ms high, 2.048 ms low,1.699 ms half density. No CPU placement algorithm benchmark; no appearance-equivalent old/new grass claim. Discard TIME_PROCESS raw samples: stale coarse monitor. Initial in-place mesh replacement diagnostic invalidated indirect buffers and was discarded; successful rerun selects allocated LOD buffers. Full audit in chat outputs/grass-performance-audit.html.


### DEV-JS-23.3 - bounded battlefield zoom

Maximum orthographic ground footprint is 18 ten-foot hex spacings (27 world units) along either world map X/Z axis. Computes plane-projected camera axes, accounting for aspect, keep-aspect mode, pitch and yaw. Wheel, ranged framing/tweens and per-frame resize/rotation enforcement share the cap. Panning and minimum zoom remain. Ranged attacks wider than the cap cannot frame both endpoints simultaneously. Weapon ranges unchanged. Zoom-limit fixture checks 96 combinations by independent projected corner intersections; camera regression preserves in-cap rotated fitting and explicitly checks long-shot clamping.


## DEV-JS-24 - restored four-habitat cover and transitions

Opt-in Environment / Native Diagnostics / RESTORED FOUR-HABITAT COVER. Original default and fresh GPU example remain. Frames the bounded review area at the 18-hex view cap. Source is VegetationQualityLab's cached original grass clumps, broadleaves, flowers, ferns and reeds; 72 cached meshes copied unchanged with SHA256 provenance. Fallen-leaf geometry uses the exact lab helper. Plant fragment response retains lab tags, tint, veins, roughness and backlighting; wind adapted to battlefield world scale; clearance and snow tint retained. No new representation substituted. Ground shader ports the procedural lab soil/turf/litter functions and palette into the effective integration override, preserving existing water/puddle/snow composition. Scene lighting remains unchanged. Visual equivalence is for user review; whole lab scenery/layout is not imported.

A fixed 40x40-world-unit review region centered (-15,7.7942286) comfortably covers the capped view. It does not stream with the camera; panning beyond it leaves the restored population. Worker generates normalized RGBA autumn/meadow/wet/woodland weights; woodland follows actual tree sites, wet cover follows existing water, autumn is a seeded review region. Ground samples exactly the same bilinear map as plant selection. Species overlap statistically at boundaries, and tint blends continuously. Existing bare interiors remain clear. Cached batches are 4-world-unit cells; original high meshes are default, optional medium/low use preserved lab LODs. Simplified low-mesh shadows are default; full/off controls included. Each population is 234982 instances across the entire review region, not all visible at once. Placements are new ecological distributions, not the lab's exact four-plot seeds or the rejected old meadow worker.

Worker owns data only. Main-thread installation has a time budget; batches stay hidden until ready to avoid rendering a progressively expensive population during setup. Proxy buffers reuse prepared CPU data rather than reading back existing MultiMeshes. Setup approximately 3.34 seconds in the final run. Restored button resets height/detail/shadows to documented defaults. Switching out restores original ground flag.

RTX3070, 1440x922, camera size17.2875 at18-hex cap, AI/VSync off, frozen plant wind: high/full shadows113.387ms (~8.8FPS); high/simplified78.548ms (~12.7); medium/simplified46.785ms (~21.4); low/simplified31.832ms (~31.4); high/no plant shadows68.175ms (~14.7). Final pass60 warmup120 samples; full-shadow baseline100/240. These short single-run diagnostics are not guaranteed gameplay rates. Ground remains enabled in grass-hidden baseline. Initial run with concurrent game and an interrupted run discarded. Normalized shared-mask/overlap checks, all habitat species, source hashes and restoration verified. User-facing report and screenshots in grass chat outputs.

### DEV-JS-24.1 - foliage colour harmony

User supplied natural fern and meadow references and requested parity between tree foliage and restored ground cover. Living meadow/woodland/wet-edge palette shifted from dark blue-green toward brighter yellow-green; ferns use a dedicated naturally varied green pair. Ground turf/moss updated consistently. Green-only leaf correction reduces canopy brightness modestly in native tree foliage shaders; bark and non-green autumn colours are excluded by material/colour gating. No light, exposure, geometry, placement, density or shadow changes. Source mesh hashes remain identical; palette intentionally differs from the lab reference. Actual battlefield high-detail close/wide captures inspected; 234982 population retained, shared transition checks and restore test passed. No new performance claim. Comparison images: grass chat outputs/foliage-colour-before.png and foliage-colour-close.png.

### DEV-JS-24.2 - clump/blade comparison and filled bare patches

Restored cover now has three selectable representations: original 11-blade clumps with seed heads, original lab single-blade meshes at five instances per clump root, and eleven instances per root. Individual roots are seeded within the original clump root footprint. Five reproduces the lab count ratio, not its exact placement algorithm; eleven matches green-blade count but lacks clump seed heads and does not guarantee equal coverage. Companion buffers are generated identically before grass conversion. Each change rebuilds on the helper thread; main installation remains budgeted. Height survives switches; the restored example button resets representation/height/detail/shadows. UI disables representation changes during preparation and reports setup time. Existing FPS button/F2 remain available. Default original grass unchanged.

Procedural wear red channel is zeroed at native field load and that same corrected map is used by ground shading. Restored planting therefore fills formerly excluded bare patches. GBA basin depth/slopes, terrain heights, water and rain pooling remain intact. This is a native presentation change; browser source and baked inputs are unchanged. Older pre-baked grass population modes are not regenerated. Restored population is now 271321, including 254633 grass clumps and 16688 companions/litter. Population remains the fixed review region.

Actual battlefield benchmark cover_comparison_profile.gd: RTX3070, Vulkan Forward+, 1440x922, 18-hex cap, high detail/simplified shadows, frozen grass wind, AI/VSync off. Three passes, mode order 0/1/2 then 2/1/0 then 0/1/2, each 60 warmup/120 measured frames. Median of pass medians: clumps 86.967 ms frame / 86.365 GPU / 1.870 CPU render (11.5 FPS); five blades 52.885 / 52.246 / 1.730 (18.9 FPS); eleven blades 96.289 / 95.669 / 1.872 (10.4 FPS). CPU render metric excludes non-render CPU work. Setup roughly 3.3 / 8.5 / 14.1 seconds, excluded from steady-state timings. Five reduces green-blade count 55%; eleven is slower despite omitting seed heads. No inherent individual-blade speed gain established. These are controlled high-detail review rates, not full gameplay performance guarantees. Screenshots and interactive comparison report in grass chat outputs/grass-performance-comparison.html.
Validation: cover_compare_test.gd passed bare-mask removal with byte-identical preserved GBA channels, fivefold blade count/constant companion count, retained height, example reset and original restoration. All four pinned development camera/snow/combat gates passed. DEV-JS-24.2 package exported without warnings/errors. Close and wide comparison captures inspected.

### DEV-JS-24.3 - reduced clumps preserving seed heads

Added representation options 3 (seven green blades) and 4 (five green blades), alongside full clumps and the previous individual-blade options. reduced_clump_mesh.gd derives indexed meshes directly from the original four clump variants at all three detail levels. Complete living blades are omitted; every original seed stalk/seed leaf remains. Vertex positions, normals, UVs and material tags are preserved. Original vertex buffers remain allocated; indexed draws process only referenced geometry. No shader-discard thinning. Original source assets and provenance remain unchanged.

Full/seven/five clump switches exchange cached meshes immediately, including simplified shadow meshes, without regenerating placement or changing instance buffers, companions, scale, palette, height controls, wind or scene lighting. Moving to/from individual blades still rebuilds. Full clumps remain the reference default. Bare patch removal from DEV24.2 retained.

reduced_clump_profile.gd: actual battlefield RTX3070, Forward+, 1440x922, 18-hex cap, high detail, simplified shadows, AI/VSync off and grass wind frozen. Three alternating passes, 60 warmup/120 samples each, median of pass medians. Full11: frame87.394ms, GPU86.734ms, CPU render1.849ms (11.4FPS); seven:68.087/67.466/1.809 (14.7FPS); five:57.901/57.248/1.743 (17.3FPS). GPU time reductions22.2%/34.0%; five gives roughly51% higher FPS than full. Same271321 instances,254633 grass clumps. Whole-region visible-mesh triangle inventory159.24M/118.50M/98.12M, not actual per-frame visible count. Whole-region shadow triangle inventory42.43M/34.28M/30.21M. CPU render metric is not total CPU work; controlled results are not guaranteed gameplay FPS.

Close screenshots retain the brown seed heads and irregular color texture; reduced clumps expose more ground and increase the relative prominence of seed heads. Final appearance acceptance remains user review. Interactive comparison and raw measurements: grass chat outputs/reduced-clump-comparison.html and clump-reduction-benchmark.json.
Targeted checks passed all 24 reduced meshes: expected green-blade triangle ratios and unchanged seed-head triangle counts; positions, UVs and tags exact. Normal decode/repack incurs maximum vector error 0.000128701 from Godot normal quantization (initial byte-exact assertion was overly strict; measured with a 0.001 tolerance). UI checks passed instant switching without node/population rebuild, height preservation, all LOD/shadow mesh bindings, individual-mode round trip, example reset and original restoration.
Final validation: all four pinned development camera/snow/combat gates passed; DEV-JS-24.3 exported without warnings/errors. Three close-view comparisons inspected; all six close/wide images and interactive report delivered.

### DEV-JS-24.4 - gradual canopy colour and softened patch noise

User accepted individual blades (5 per clump), low detail, simplified shadows and requested removal of leopard-like mottling in favor of darker tree surroundings fading out beneath the canopy. Reduced correlated density modulation .7 to .12, autumn height modulation .45 to .08, and moved palette variation to broad low-amplitude noise. Autumn review grass now uses a closer muted green pair. Narrowed per-instance brightness spread. Ground turf/soil coverage no longer thresholded into high-contrast spots; retained subtle grain, reduced straw/litter contrast. Existing tree-position-based woodland weights darken ground and plants by up to22%, fading toward canopy edges. This is baked habitat colour, complementary to actual dynamic shadows, not a new shadow pass or per-frame tree query. Existing canopy influence uses the established1.2–4.5 world-unit radius approximation, not exact leaf silhouettes. Geometry/detail/shadow options retained.

Visual fixture uses the user's five-individual-blade/low/simplified settings; normalized shared weights and restoration passed. New population1289451 vs1289853, effectively unchanged; placement rerolls deterministically due to softer density acceptance. No FPS claim while the user's packaged game runs concurrently. Captures: grass chat outputs/canopy-gradient-wide.png and canopy-gradient-close.png. Packaging pending game closure.
Final: camera, both snow parity suites and combat gates passed. User closed game; DEV-JS-24.4 packaged successfully without export warnings/errors.

### DEV-JS-24.5 - time-of-day noon continuity

Moving the slider previously disabled reference lighting (1.7 white sun, .36 fixed color ambient) and selected a different sky-light rig (~1.015 warm sun at summer noon); noon could never restore the initial appearance. Dynamic lighting now uses reference-calibrated direct and color ambient energy, white high sun, matching clear summer noon rotation(-52,-35), background and reflection source. Solar elevation is artistically calibrated to the reference angle; horizon/night transitions remain from original solar model. Time defaults to12 with matching HUD label. Summer clear noon equals reference; clouds and other seasons intentionally modify lighting. Fixed reference toggle still available. AA/AO unchanged. No foliage changes in this revision; the user's separate clarification about darker soil with sparser under-tree vegetation remains to implement.

Extended time_controls_test.gd validates small noon movement (<1% direct energy change), night/noon restoration of sun energy, rotation, white color and ambient, all presets and fixed mode restoration. Passed. Actual battlefield fixed and returned-noon captures visually inspected: outputs/noon-lighting-0.png and noon-lighting-2.png. Packaging awaits game closure.
DEV-JS-24.5 delivery: all camera/snow/combat regression gates passed. After user confirmed game closure, packaging completed successfully without export warnings/errors.


### DEV-JS-24.6 — original authored orc/elf AI

Restores source-derived target memory, equipment selection, elven medium-range bow tactics and target ranking, safe weighted pursuit, and panic/paid escape state. Preserves saved morale (orc 11, elf 13). No invented generic casualty morale trigger: the browser only implements the Kobold group trigger. Spell/caster and area-hazard behaviors remain the next migration step. See [NATIVE_AUTHORED_AI.md](NATIVE_AUTHORED_AI.md) for source precedence, engine adaptations and tests. Rendering remains the DEV-JS-24.5 configuration.

DEV-JS-24.6 verification: original-function route and saved-data comparisons, twelve seeded battles, runtime Quick Command cancellation/equipment checks, and all camera/snow/combat timing gates passed. Export completed without warnings/errors. The packaged executable passed `--authored-ai-test`. No local Workshop active overrides were present; saved drafts remain unchanged.


### DEV-JS-24.7 — retained snow history and occupied cuts

Manual depth previously multiplied a scalar by CURRENT canopy exposure in both CPU sampling and the shader. Removing a tree therefore revealed snow that had never been deposited there. Manual additions now update a persistent R32F GPU field under the exposure at edit time; CPU contacts use matching immutable exposure snapshots. The existing RGB grain coats and source deposit algorithm remain untouched. Clear resets both fields. The extra GPU field is 64 MiB at 4096²; exposure history retains 16 MiB per distinct canopy state edited until clear (consecutive edits in the same state share one snapshot). Main-thread controls schedule compute, without a per-texel loop. Tree shelter cache now recognizes tree identity, transform and visibility changes as well as seasons. Canopy recomputation remains asynchronous.

Browser corpse depressions resist refill independently of bounded footsteps. Native articulated contacts had instead shared the fading footstep history. Current occupied body shapes now reapply their height-aware cuts after refill, with cached pixels/weights; swept historical marks still fade normally. Stationary feet again follow the browser idle-stamp rule, avoiding repeated stamps that evict older tracks. Clear releases occupancy state. Native articulated geometry remains an adaptation of the browser final-pose triangle mechanism, not identical geometry.

Controlled captures confirmed CPU/GPU cuts existed despite nearly invisible tracks: the new reference daylight clipped snow highlights. Snow material alone now normalizes excess flat-ground direct-plus-ambient energy, retaining highlight headroom; dusk/night remain driven by scene lighting. Existing sun, ambient, AA, AO, foliage and tone-map settings are preserved. The original track-tint coefficients remain. This is a native lighting adaptation, not an exact post-tone-map browser shader port. Soft-shadow filtering/grain has not been separately changed or claimed eliminated.

Validation: snow_regression_test passes immutable shelter history, retained occupied cuts, GPU manual deposits and clear. Added to strict development gates. Source parity passes 20,000 original deposits and 16,384 exact footprint samples; camera and combat timing gates pass. Actual battlefield test produces roughly 1,800 nonzero GPU track texels with exact CPU alpha agreement; 53 occupied body contacts survive 20 seconds of active snowfall. Control test remains responsive (initial run 1.98 ms edit, median frame15.97 ms/p9518.02 ms). Worker approximately375 ms in the sustained corpse test; this is asynchronous, not frame time. Concurrent packaged game means these are diagnostic timings, not an isolated performance benchmark. Internal captures show restored track contrast and an exposed settled corpse. User visual acceptance remains pending. External helper fallback preserved.

Packaging pending: running AdventureParty.exe under development/dist must close before replacement; package guard leaves its resources untouched.


### DEV-JS-24.8 - authoritative sheltered accumulation

Supersedes the 24.7 manual field. Removed the separate R32F depth texture, exposure-history records and shader offset. Every native addition now updates the original RGB coat store. GodotJS calls the original coat encoder with explicit shelter enforcement: positive additions scale by exposure, fully intercepted cells receive zero. Subtraction is not blocked by shelter. The archived browser API retains its default control behavior; the optional shelter flag is enabled by native integration. Natural browser deposition is unchanged.

Manual input queues worker operations, without a main-thread texel loop. Consecutive edits under the same shelter are evaluated in order in one pass, including intermediate caps, then transferred once to the existing GPU texture. RGB remains accumulation and native alpha remains compaction. Local melt/water removal now operate on that same snow, with no secondary layer left behind. External Node/V8 fallback supports and tests the identical operation. Adapter: scripts/godotjs-battlefield/snow_native_adjust.mjs.

Canopy changes leave existing coats untouched and affect future deposits only. Manual events capture the tree layout at input time. Historical footstep refill respects exposure at the stamp location; fully sheltered marks do not refill from outdoor snowfall. Occupied body cuts remain protected. Rendering reads stored coats without a canopy opacity multiplier or manual overlay.

Validation: original coat, exposure-history and command tests; ordered-batch, limits, partial/full shelter, exclusion and alpha tests; GodotJS and external-helper 20,000-deposit source parity with added shelter/manual/removal assertions; exact footprint parity; native shared-melt and GPU snapshot checks; camera/combat gates. Control test: approximately0.36ms input handling,1.12s until three queued edits applied, median7.47ms/p958.10ms frames during active work. Update latency is asynchronous and distinct from input latency. No20-30second main-thread rewrite. One64MiB coat snapshot transfers per batch; extra64MiB persistent GPU texture and canopy-history allocations removed. Resolution/detail retained. No lighting or grass changes in24.8.

DEV-JS-24.8 delivery: clean export completed and packaged executable passed the 20-second sustained snowfall/control stress test, exact full CPU/GPU coat comparison and worker teardown. Real mouse controls passed. Input max0.731ms; frame median7.755ms,p958.304ms,p9922.517ms,max42.866ms. Repeated +/- depth edits every second built a5.82million-grain worker backlog, which drained in14.91seconds after input/snowfall stopped. This deliberate stress case remains a throughput limitation; it is not a blocked UI, nor an instant visual-update claim. Cold setup3.80seconds. Final live walk test retained1,849 GPU cut texels with CPU equality and53 occupied body contacts through20seconds of snowfall. Export log: C:/Users/james/Tools/GodotJS-development/dist/export.log. The 24.7 packaging-pending note is superseded by this delivery.


### DEV-JS-24.9 - bounded snow worker backlog

Preserves the 24.8 authoritative RGB coats and deposition-time shelter rule. No hidden manual layer, reduced resolution, altered grain rate or discarded earned snowfall. Original coat/brush/ramp math remains the implementation. Manual encoding now rebuilds coverage in the same scan; exact-input caches reuse ordered clamp calculations without quantizing heights. Float32 manual-state rounding and accumulation order are retained. A frozen pre-change golden test exercises fractional edits, mixed caps/exposure, exclusion, rebuilt Fenwick indexes and subsequent original grain deposits. Full 4096-square comparisons also match coats, missing bits, row indexes, counts and progress exactly.

Large embedded-worker deposit jobs now compose the native CPU mirror using JavaScript typed arrays. The request includes the current native RGBA snapshot; original worker RGB patches merge with that snapshot's foot/body alpha. The reply contains the updated CPU mirror and matching sparse GPU patch. Small jobs retain the existing sparse path. This replaces the GDScript per-changed-texel copy for jobs of at least65,536 grains. It trades additional CPU buffer transfer (64MiB each direction at4096-square, plus sparse patch) for lower interpreted-loop cost; it adds no persistent GPU field. Batches consume up to524,288 earned grains instead of131,072, bounded per job; fractional/unprocessed credit remains queued. External Node helper retains its existing transfer path and passed parity after the shared encoder change.

Measured isolated full-field depth encoding improved from690–1,070ms to265–311ms for the sampled edit sequences. Initial live testing showed encoder-only optimization was insufficient: the120-second edit stress still peaked above23million queued grains and failed the15-second drain limit. The final bulk-mirror/batch implementation passed120seconds of100% snowfall, moving contacts and repeated +/- controls: peak2.412million pending grains, caught up during continued input by about80seconds, final drain0.908seconds. Input handler max0.954ms, actual mouse test(two frames) max25.442ms; frame median7.325ms,p9510.092ms,p9931.588ms,max41.423ms. These are measurements on this machine, not a cross-hardware guarantee or instant visual-update claim. Transient backlog still occurs during the heavy edit phase. Full CPU/GPU RGBA equality and clean worker teardown passed.

Separate control test: three queued edits visibly applied in547ms (previous1,116ms), input handling0.372ms. Active-work frame median7.925ms,p9511.271ms. Diagnostics now distinguish encoder time, depth round-trip time and bulk mirror bytes; the near-zero GDScript mirror assignment time does not include the JS calculation/transfer. Development script launcher now forwards test user arguments, including sustained duration.

Validation: frozen original encoder golden; source coats/exposure-history/command tests; bulk mirror and sparse GPU equivalence with preserved alpha; embedded and external helper parity (including65,536-grain bulk branch); exact16,384-sample footprints; shelter removal/shared melt/occupied cuts/GPU snapshot regression; camera and combat timing gates. Runtime browser graph refreshed as localR238C503, publishedRelease unchanged. Native local revisionDEV-JS-24.9. Live corpse check and packaging recorded below when complete.

DEV-JS-24.9 delivery: live test retained1,848 GPU cut texels with CPU equality and53 occupied body contacts through20seconds of snowfall. Internal walk/corpse captures inspected; no new appearance change is claimed. Export completed without warnings/errors. Packaged20-second stress test passed full GPU/CPU equality and clean teardown: peak backlog1.105million versus24.8's5.820million (about81% lower); drain3.215s versus14.913s. Input max0.852ms; actual mouse/two-frame max10.876ms; frame median7.703ms,p958.364ms,p9934.687ms,max44.508ms. Bulk transfers can still produce occasional longer frames and burst edits remain asynchronous. Final phase measurements at20seconds: depth encoder576ms, depth round-trip637ms, deposit calculation/packing631ms, complete worker job1,375ms. Sustained120-second result above demonstrates recovery during continued snowfall, not guaranteed zero pending work on every frame. External fallback remains packaged and available. Local performance result saved under .local/snow-backlog/dev-js-24.9-packaged.json.


### DEV-JS-24.10 - blue snow shadows and stable filtering

Original browser projected-shadow resolve explicitly composites a blue snow shadow (vec3(.16,.34,.60), in combat-projected-shadows.mjs and combat-webgpu-shadows.mjs). Native ground previously lacked a snow-specific ambient response. Snow now overrides only its ambient irradiance using the active environment's linear color/energy, scaled by(.5,.65,.85). IRRADIANCE alpha follows actual snow cover; bare-ground lighting and standard direct/specular BRDF remain intact. All real casters, including trees and units, reveal the same cooler ambient snow when they block sunlight. This is an environment-driven Godot adaptation, not an identical browser post-composite. No emission or night-time brightness floor was added.

The original footprint RGB attenuation(.62,.77,.93) is strengthened by50% of its distance from white, to(.43,.655,.895), keeping the original .85 footprint weight. The display-space tint is converted to linear with the browser's2.2 convention before multiplying Godot ALBEDO; the previous literal linear multiplier understated visible contrast. This increases contrast; it does not mean final display brightness is exactly50% lower after tone mapping. Track geometry, alpha cuts, displacement and accumulation are unchanged.

A controlled tree/snow comparison isolated the broad granular penumbra to angular sun shadow filtering: original0.55degree low-quality PCSS, high-quality PCSS, and fixed PCF were captured. Production now uses angular distance0 with medium PCF (8 filter samples), retaining4096 shadow atlas, dynamic shadow range, TAA and SSAO. Shadows are deliberately more defined, with filtered edges; distance-growing penumbrae are no longer used. This directional filtering setting also affects shadows on bare ground. It avoids the high-quality PCSS alternative's extra24 blocker-search/16 filter samples. No claim of measured GPU speedup.

snow_shadow_test.gd checks production settings, blue ambient ordering, night attenuation below5% of noon, noon restoration, and retained TAA/AO. Captures at camera sizes2.5,7 and18 inspected: tree shadows remain visible and blue; close-up stippled edges removed in this fixture. The initial diagnostic used Godot's editor-only shader-global getter and failed; the final test correctly reads the daylight controller's cached value. This test correction does not affect runtime lighting.

DEV-JS-24.10 validation and delivery: all strict camera/snow/source-parity/shelter/combat gates passed. Final linear-tint live check retained1,852 GPU track texels with exact CPU alpha agreement and53 occupied contacts through snowfall; walking capture inspected for increased blue contrast. Daylight controls passed again in isolation (the earlier overlapping diagnostic run encountered only a debugger-port collision). Packaged successfully without export warnings/errors. No snowfall, accumulation, shelter, displacement, worker scheduling or track geometry changes in this revision. User appearance acceptance remains pending.


## DEV-JS-24.11 — local walking corners

Walking retains the original browser cubic construction, arc-length sampling,
turn rate, gait and tactical step commits. Previously a water segment or rejected
corner could flatten the entire route (also present in the original browser
preparation). Clearance reduction is now local: safe dry turns remain off-center
while restricted sections retain conservative routing. Runtime curve rejection
starts from the actor's actual presentation position, and the following segment
is reanchored to prevent a return jump to the hex center.

Validation: original curve/arc fixtures and walk/audio gate; mixed wet/dry corner
fixture; live elf and orc five-step routes with off-center dry corners, continuous
position/heading and unchanged tactical endpoint; movement commit and standard
camera/snow/timing regression gates. The movement fixture now supplies the combat
intelligence data required by the existing authored-AI observer.


## DEV-JS-24.12 — setup pause, outlines and persistent cuts

The Enter Combat Test UI now launches environment setup. Weather, snow and camera
remain active; manual combat and AI wait for SPACE START COMBAT. The same control
then becomes SPACE DONE. Internal fixture launches retain immediate start unless
explicitly requesting setup via launch_encounter(true).

Visible actors no longer receive the dark silhouette dilation pass. Registered
wall/tree occlusion retains faction outlines; grass/snow and corpses remain excluded.
Shadow atlas/filter settings remain 4096/medium PCF; no silent quality-cost increase.

The original browser and native track histories capped brush samples at 4096.
Native refill rebuilt alpha from that capped history, deleting old cuts even with
no new snow. Cuts now retain fractional depth per touched texel independently of
the bounded diagnostic log. Refilling subtracts deposited depth at each texel's
shelter exposure, with occupied body/foot cuts reapplied as before. This is an
intentional persistence/refill change, not exact historical refill parity: feathered
edges fill according to their own remaining depth rather than replaying a fading
brush. Original brush raster, MAX union, displacement banks and retained RGB snow
coats are unchanged. Clear resets persistent depth as well as the rendered map.
Sparse storage scales with disturbed map texels, not elapsed time or brush count.

Validation: 4200-stamp persistence/shelter/refill test, environment setup/start test,
source deposit and brush fixtures, snow shelter/body/GPU regression, camera and
combat timing gates. User visual review remains necessary for moving-edge halos.


## DEV-JS-24.13 — GPU-SNOW-01 authority trial (not promoted)

Normal launch and the external helper remain CPU/V8-authoritative. Use
`Launch Adventure Party GPU Snow Trial.cmd` or `node scripts/run-godot.mjs gpu-trial`
for the separate GPU path. Packaged builds include `Launch GPU Snow Trial.cmd`.
The trial flag is `--snow-gpu-authority-trial` after the engine argument separator.
No saved setting changes the default backend.

In the trial, the worker initializes static terrain inputs, then stays idle.
Snow coats, fractional cuts, missing-coverage indexes, canopy exposure, water
melt and depth edits live on the rendering device. The displayed displacement
shader consumes those textures directly; there is no runtime CPU coat mirror or
full-map readback. Readbacks in tests are explicit validation only. The original
CPU fallback is preserved and passes its normal gates.

Source fidelity: 20,000 identical input deposits compare byte-for-byte, including
coat gates, brush doses and ordered last-gap rank selection. A parallel fast path
is allowed only when a conservative bound proves no event can enter last-gap
selection or cross a coat boundary. Additive doses then commute exactly. The
ordered path remains at boundaries. Depth edits use the source inverse ramp;
brush raster comparisons allow one byte of floating-point error. Canopy creation
uses the original 1024 field and bilinear sampling (max one byte error in fixture),
independent of the 4096 accumulation grid. Canopy removal does not change history.

Engine adaptations/limits: live random events are generated with a GPU RNG, so
live seeded grain placement is not identical to the browser RNG. Contact sweeps
interpolate clearance on the GPU path rather than querying CPU snow history for
previous-foot contact. Runtime refill uses a fixed-point progress reduction and
mean brush mass after saturation, not the complete historical measured-grain
calibration. GPU statistics currently retain initial coverage counts on the HUD;
only pending grains, enqueue time and deposit count are live. This is an explicit
experiment, not a claim of complete behavioral or save/load qualification. The
trial also allocates extra full-resolution GPU buffers and retains startup CPU
terrain data; memory has not yet been optimized.

Tests: `snow_gpu_authority_trial_test.gd` (deposits, depth, oriented brushes,
4200-stamp persistence, source canopy sampling, canopy removal and water melt),
`snow_gpu_authority_battlefield_test.gd` (real movement and 30-second snowfall A/B),
and `snow_gpu_authority_lifecycle_test.gd` (falling body and two scene entries).
Standalone benchmarks use CPU submit/wait timings, not GPU timestamp queries.
Results are in `scripts/godotjs-battlefield/results/gpu-authority-01.json`.

Decision: do not switch the default. The real battlefield tail workload produced
14.0 ms median / 77.4 ms p95 frames and 7.16 million pending deposits, versus
7.7 / 8.9 ms and less than one pending deposit on CPU/V8. The GPU fast path is
promising in isolation, but ordered coverage-tail work dominates this scene.
Control enqueue time was about 0.3 ms on both; that does not prove visual update
latency. A new tail strategy must preserve the coat rules and be tested before
promoting GPU authority. No rendering fidelity settings were lowered.


## DEV-JS-24.14 — uniform baseline snow trial (not promoted)

Launch `Launch Adventure Party Snow Baseline Trial.cmd`, or
`node scripts/run-godot.mjs baseline-trial`. The packaged alternative is
`Launch Snow Baseline Trial.cmd`; its flag is `--snow-baseline-trial`.
Normal launch retains CPU/V8 and the external helper remains available.

This explicitly requested accumulation experiment replaces individual grain
placement with 0.1 inch per 10 seconds at 100% snowfall. Intensity scales the
rate; pause stops accumulation. Depth is interpolated continuously rather than
jumping each ten seconds. Ground coverage adds five percentage points per
0.1 inch, reaching 100% at two inches; physical depth remains separate.

A global potential accumulation value and persistent per-texel local history
replace the ordered deposition loop. Local history stores depth, cut, baseline
reference, and exposure. Unedited open ground uses the global value directly.
Fixed 64-pixel world tiles select work; brush halos include adjacent bank tiles.
Canopy/water changes commit prior history before adopting the new exposure.
Removing canopy or receding water never reveals a hidden global snow deposit.
Continued snowfall can fill exposed shelter even after open ground reaches the
existing 18-inch displacement ceiling. Manual +/- depth, clear, local melt,
animated foot/body sweeps, and the original eight-direction bank formula remain.
The original deposit/coats path is untouched when the flag is absent.

Prototype limits: this is sparse UPDATE work, not sparse physical allocation.
The local RGBA32F texture currently reserves 256 MiB at 4096 square, in addition
to retained trial/bootstrap buffers. A packed tile atlas is deferred. Topology
changes and manual depth edits still scan the field; ordinary accumulation does
not. The rendering shader resolves local state at sample time with four decoded
texel samples for continuous filtering. Bank tiles update at 10 Hz; contact events
between updates are retained and swept, not dropped. No runtime full-map snow
readbacks are used. Diagnostic snapshots resolve a temporary RGBA8 view only for
tests. Save/load of this new representation is not qualified for promotion.

Tests: snow_baseline_test.gd covers exact rate, shelter removal/addition history,
4200-edit persistence, refill, saturation, water recession, melt and clear.
snow_baseline_lifecycle_test.gd covers falling-body cuts and two scene entries;
the actor is moved onto snow before death (the initial spawn was snow-excluded).
snow_baseline_visual_test.gd captures curved walking/body disturbances at close
and wider zooms. Inspected captures show continuous trails and body disturbance,
without apparent tile seams; final aesthetic acceptance remains with James.
snow_baseline_battlefield_test.gd measures 30 seconds of snowfall and a presented
depth edit, not only command enqueue time. Standard development gates also run.

Serial reruns after James reported background GPU work: CPU/V8 median 7.40 ms,
p95 9.53 ms; ordered GPU median 14.98 ms, p95 78.98 ms, 7.31 million queued grains;
baseline median 13.95 ms, p95 14.95 ms, no deposition backlog. Baseline depth edit
was presented in 46.46 ms. These are local application timings, not isolated GPU
timestamp benchmarks. Results: scripts/godotjs-battlefield/results/snow-baseline-01.json.
Decision: keep the trial available for review; do not switch the default. It
removes the ordered accumulation backlog but is slower overall than CPU/V8 and
has not yet delivered sparse-memory savings.


## DEV-JS-24.15 — World Snow Gauge and snowfall controls

The baseline trial overlays a mouse-transparent World Snow Gauge at the lower
right of the battlefield viewport. It reports committed open-ground depth in
inches, an 18-inch depth bar, and the intensity-scaled rate (or PAUSED). It is not
a map average: local shelter/track history still applies. Preparing and clear
states are explicit. Normal CPU/V8 scenes do not display a fictitious baseline.

Snow slider range is now 0–300%; rain, cloud and wind ranges remain unchanged.
At 300%, baseline snowfall is 0.3 inches per 10 seconds. Visual snow's base rate
is tripled to 10,500 flakes/second, scaling to 31,500 at 300%. Particle capacity
is 98,304 to accommodate the existing maximum lifetime at that rate. The GPU
spawn batch cap is 2,048 per frame. The CPU/native intensity clamp and particle
capacity/rate are also updated; accumulation is not multiplied by the visual
particle multiplier. The original accumulation kernel and baseline remain
separate paths, with CPU/V8 the normal-launch default.

snow_gauge_test.gd exercises the actual HUD slider at 300% for ten seconds,
checks accumulation and spawned-particle counts, pause/clear, viewport bounds,
and click-through behavior. A rendered gauge screenshot is inspected locally.

Validation: live 300% HUD test measured 0.30072 inches and 315,758 spawned flakes
in approximately ten seconds; pause, clear and overlay bounds passed. Existing
snow regression passed. Main packaged game was running, so DEV-JS-24.15 is
exported separately to C:/Users/james/Tools/GodotJS-development/dist-24.15.
The running dist package is intentionally unchanged. Package tool now accepts
--output-dir under the development tools directory and retains its running-game
guard for the actual output directory.


## DEV-JS-24.16 — independent snow surface detail and darker disturbances

Grass-hidden validation corrected the earlier diagnosis: the visible straw-like
pattern was primarily the ground grass albedo leaking through incomplete snow
coverage, not merely flattened grass meshes. The GodotJS ground-shader override
also omitted the baseline trial's 5-percentage-point / 0.1-inch opacity rule.
That rule is now present in the actual integration shader as well as native
source: full ground coverage at two inches. Existing non-baseline coat rules,
lighting and the integration shader's track-normal diagnostic are preserved.

A dedicated snow_grain_texture binding reuses the accepted texture's fine
luminance pattern (existing grass-short-v1 asset, no new third-party asset).
Subtracting a blurred mip removes broad vegetation color patches. The neutral
microdetail is bounded to +/-10% linear albedo before its naturally low source
contrast, snow-coverage weight and screen-footprint fade. This is independent of
grass meshes/density and ground profile; it changes no snow mass, cuts or banks.
Mipmap/anisotropic sampling and derivative fading suppress distant aliasing.
Fully disturbed pixels receive an additional 0.5 linear-albedo multiplier,
blended by disturbance strength. This preserves blue chromaticity and does not
change tree/actor cast-shadow settings or draw an outline.

snow_detail_visual_test.gd tests 0, 0.5, 2, 6 and 12 inches at camera sizes 3.5,
8 and 20 with grass hidden, plus walking/body impressions. Texture on/off A/B
changed 39,415 of 46,800 ground pixels with mean displayed channel difference
0.003817 (about one byte), confirming an independent, subtle effect. Captures
were inspected at close and distant scales. No new grass geometry or snow
simulation mechanism was introduced. DEV-JS-24.16 is packaged separately in
C:/Users/james/Tools/GodotJS-development/dist-24.16 for non-disruptive review.


## DEV-JS-24.17 — snowfall appearance comparison

Environment controls offer Original, Gentle, Steady (default), and Wind-driven.
Shader-only seeded size, opacity, elliptical rotation/tumble and smooth drift
retain the original landing points, clock, pause and lit material. Gentle thins
visible flakes; it does not reduce simulation or change accumulation. Wind-driven
uses existing weather wind with additional coherent gust motion. No new textures,
3D noise volume, particle simulation backend or accumulation changes.

Rendered preset tests at camera sizes 3.5/12/25 and 300% snowfall passed controls,
pause, clear and baseline rate (0.3115 inches including post-clear interval).
Median whole-frame times: Original 13.6/23.6/28.9 ms, Steady 11.9/21.2/24.3 ms;
these short sequential samples are not isolated GPU benchmarks. Captures confirm
flakes over water. Day/night lighting test now disables fixed reference noon and
locks its camera; measured RGB sums 2.624/0.090. It also uses orderly JS shutdown.
Review packaged separately in dist-24.17; prior executable remains available.


## DEV-JS-24.18 — camera-fitted 4096 directional shadows

Pinned renderer inspection corrected the earlier max-distance diagnosis: Godot
ignores directional shadow_max_distance for orthographic cameras. Cascades use
the camera near/far planes. shadow_camera_fit.gd fits these to a conservative
world-height slab (terrain minimum from source data, authored mesh maximum,
minimum eight-unit upper bound and margins), projecting every viewport corner.
Planes round outward and only update on changes. Zoom clamp runs before fitting.
The 4096 atlas, four default cascades, medium PCF, TAA and zero angular distance
remain unchanged. Fade starts at 1.0 to avoid fading visible receiver edges.
Godot's sunward caster extrusion is untouched: offscreen geometry is not culled
by the fitting helper. New content exceeding the initial scene height envelope
requires refreshing prepare; current authored battlefield meshes are measured.

Camera regression passed. Rendered synthetic offscreen-caster tests at sizes
2/4/7 retain the shadow (lit/shaded luminance .455/.208). Battlefield receiver
coverage passed six rotated/panned positions and zoom requests 2/7/18/30; the
last two clamp to current gameplay maximum 17.2875. Near/far changed from
.05/100 to 26/51 close, 24/54 medium, 18/59 wide. Captures inspected: branch
stair steps markedly reduced close up, visible coverage retained wide.
Two sequential timing runs were variable: first medians original/fitted
11.91/11.73 ms close, 13.46/13.23 medium, 25.41/25.59 wide. Repeat wide samples
varied 24–27 ms; no isolated shadow GPU timing or reliable speedup claim.
Packaged separately in dist-24.18; previous build retained for comparison.


## DEV-JS-24.19 — track lighting/refinement and separate pushing validation

Removed fixed blue footprint albedo multiplication and extra 50% darkening in
both native and actual GodotJS ground shaders. Tracks now use world-scaled
height gradients (including the actual visual displacement scale) for normals;
the same directional sunlight and snow sky irradiance shade tracks and cast
shadows. This supersedes the earlier fixed extra-darkening request to satisfy
matching light across time of day. Different wall orientations remain naturally
different in brightness. Ground cast-shadow configuration is unchanged.

Cut and bank samples receive the same five-tap render bevel; stored cuts,
compacted snow, shelter data and accumulation are untouched. Fixed ground
subdivision is 16 rather than 8 (four times ground triangles). No moving detail
patch, local LOD boundary or stroke cap. Generator defaults to 16; original
8 resources remain for comparison. Small close-up facets remain; no claim
of continuous/fully smooth geometry.

Separate mechanism audit: original js/combat-snow-footprints.mjs computes banks
from the union of swept cuts, not a mass-conserving directional transport solver.
That mechanism already exists in the baseline trial and was preserved. New
snow_push_test verifies front bank 86 texels, each side 312, no idle buildup,
and no airborne imprint through the actual owner sweep and baseline GPU code.
No new snow-transport simulation is presented as an original-code migration.

Live curved walking/body and depth/zoom captures passed. Dedicated microtexture
remains subtle with grass hidden. Captures at 06/12/18/00 inspected for lighting;
sunset track walls now follow the blue character shadow and warm lit edges.
Paired same-scene mesh medians 8->16: close 6.94->6.93 ms, medium 6.93->7.60 ms,
wide 10.34->12.33 ms. Whole-frame local timings, not isolated GPU timestamps.
Baseline regression passed rate, 4200-track retention, shelter history, refill,
water, saturation, melt and clear. Package separately in dist-24.19 for review.


## DEV-JS-24.20 — further close-up faceting refinement

Fixed authored terrain subdivision increases from 16 to 24, preserving original
clipped floor topology and old 8/16 assets. Source generator accepts/defaults 24;
56 generated d24 chunks are baked and retained in native source. This is not
a camera-following patch or an LOD region. Ground triangles increase 2.25x
relative to 16. Visibility culling of fixed chunks remains in place.

The rendered cut/bank field now uses positive cubic B-spline reconstruction
(four bilinear fetches) instead of a five-tap cross. It is bounded by samples,
with no negative-lobe overshoot, and is used by both surface lift and gradient
lighting. Authoritative history, original union banks, their strength, contact
sweeps, environment lighting and 4096 camera-fitted cast shadows are unchanged.

Same-scene 16/24 comparison at zoom 2/3.5/8/17: median frame times were
6.95/6.95, 6.95/6.95, 7.47/8.57, 12.54/15.07 ms. These are whole-frame local
timings, not isolated GPU timestamps. Paired captures show fewer large angular
steps; small facets remain at maximum zoom. This is an incremental improvement,
not a claim that the close-up artifact is eliminated. Daylight capture sweep
retains current-light shading. snow_push_test passed leading/lateral banks,
idle stability and airborne exclusion. snow_baseline_test passed accumulation,
4200-track retention, shelter history, refill, water, saturation, melt and clear.
Separate comparison package: dist-24.20; previous dist-24.19 remains available.


## DEV-JS-24.21 — bounded wandering and independent gait phases

Walk presentation adds correlated Gaussian lateral offsets (innovation sigma
0.055 hex spacing, correlation 0.75, clamped +/-0.14 spacing), with original
Catmull-Rom curves and collision-safe corner reduction. Seed derives from unit
ID and route start; no combat RNG consumption. Start/final centers, tactical
path, cost and step commits stay unchanged. Wet/restricted checkpoints retain
original centers. Existing .23-hex swept disk rejects blocked cells/edges/units
and restricted water; offsets shrink with corner strength, then centerline
fallback remains. This uses existing tactical collision geometry, not a new
per-triangle physics collision system. Arc traversal still controls visual speed.

Actor setup's existing independent phase now seeds the first move clock as
a fraction of the assigned animation duration/speed. Subsequent moves retain
walk_clock; attack timing and Workshop previews are unchanged.

Tests: walk_corner_test; walk_variation_test (64 distinct deterministic routes,
endpoint preservation, bounded samples, obstacles/edges); live elf/orc movement
(position/heading continuity, exact tactical destinations); gait test (four
distinct phases, pause/action transition continuity). Same straight-route snow
review runs both elf and orc through actual movement/contact code.
Changes are presentation-side only and add no per-frame snow computation.
Separate review package dist-24.21; earlier builds retained.

The straight-route snow test exposed a preexisting segment-boundary heading
burst (two tween updates in one rendered frame, measured .264 radians).
Movement callbacks now share a per-frame turn budget. Both straight snow
and mixed wet/dry live elf/orc tests pass after this correction.

## DEV-JS-24.22 — fresh bare-tree snow cap trial

Opt-in --snow-baseline-trial --bare-tree-snow-trial. Select Winter: first tree
is focused automatically. Existing woody mesh is untouched. New cap mesh
selects upward-facing normals, subdivides twice with tangent-plane rounding,
and displaces with a smooth support profile. Shared tree wind and current
snow irradiance/normalization preserve environmental response. 32,432 cap
triangles on the tested specimen. Separate dist-24.22 launcher included.

This is a single-tree shape trial, not a completed forest snow simulation.
Depth follows baseline inches; cap height saturates at .09 world units.
No branch-specific shelter history, shedding, or radius-dependent capacity
yet. Original ground tracks, canopy accumulation history, source assets and
external helper remain unchanged. No legacy branch-snow code reused.

Validation: bare_tree_snow_test at 0/3/6/12 inches, dawn/noon/night captures,
clear depth assertion, Summer teardown and Winter recreation; PASS.
Latest 120-frame comparison medians off/on 14.505/14.596 ms; p95
14.945/15.282 ms on local RTX 3070. This single-tree sample is not a forest
performance claim. Export passed. User visual acceptance pending.

## DEV-JS-24.23 — upper-face forest snow and latched F2

F2 toggles the existing timing overlay; release/auto-repeat do not undo it.
Bare-tree trial now covers all 40 Winter trees, with shared cached cap meshes.
Removed tangent-plane vertex projection and horizontal snow expansion.
Geometry-derived clockwise face normals select upper wood (world normal Y>.15),
so authored shading normals cannot admit lower faces. Smooth normals only shape
the vertical lift. Every generated base face passes the upper-facing assertion.

Capacity is estimated from local surface curvature (edge/normal change), then
limited to 18% of diameter with up to 35% allowance near the trunk axis. This
is a geometric estimate, not authored branch-radius/junction metadata. Maximum
lift .045 world units; accumulation scales at .35 of world baseline until that
local limit. Thin branches taper naturally. Existing tree/ground geometry and
snow storage unchanged; branch shelter/shedding still future work.

Tests: 40-tree coverage and upper-face geometry, 0/3/6/12 inch rendering,
clear and seasonal recreation, dawn/noon/night, F2 press/release/repeat/toggle;
PASS. Synthetic cylinders diameter .01/.05/.2/.5 return cap maxima
.00243/.01215/.045/.045 world units: monotonic with saturation, PASS.
Whole-forest enabled/disabled rendering, 120 frames each, alternating twice:
off median24.071/23.643 ms; on23.781/23.947 ms. Difference is within run
variability; no claim of a measurable speedup. Close-up screenshot reviewed.
Separate dist-24.23 export passed; prior builds retained. User visual QA pending.

## DEV-JS-24.24 — east-bank deployment and moonlight

Outdoor hostile deployment anchor moves from axial (2,0) to (8,0); hostile
candidates must have world X>=6. Both teams reject sampled stream depth >.001
at center and four footprint offsets of .45. Occupancy, blockers, map bounds
and 10-hex opposing separation remain. Other maps retain original deployment.

Existing ambient twilight starts with solar elevation -6 degrees and remains
symmetric before dawn/after dusk. Fixed-reference lighting intentionally
overrides time; existing time controls turn it off. Moon directional light
is exactly antipodal to the current sun transform. Energy .055 maximum,
cloud attenuation to15%, fades in below horizon through twilight; cool color
b9caff, same shadow settings, modest .012 ambient contribution. Reference
noon disables moon. Snow headroom includes moon irradiance. No lunar phase,
orbital timing or visible moon disk implemented.

Tests: 291 movement cases and original three deployment fixtures pass; outdoor
2/12/24 units per team dry/east/unique deployment pass. All three seasons at
seven times verify opposite light vectors, midnight moon and no noon moon.
Predawn/postdusk ambient and cloud moon attenuation pass. Live reference-mode
restoration and teardown pass; daytime/twilight/midnight screenshots captured
and midnight inspected. Separate local package dist-24.24.

## DEV-JS-24.25 — tree snow available in ordinary launches

Removed bare-tree trial argument requirement: all Winter trees create caps.
Branch depth now works outside the baseline GPU trial: a separate branch
reservoir receives manual depth/clear commands and .1 inch per10 seconds at
100% snowfall (paused stops earning). This branch reservoir is presentation
state and does not alter ground storage or canopy shelter history. Baseline
GPU mode continues to read its authoritative baseline gauge. Local ground
melt does not erase branch snow. Branch-specific weather melt/shedding remain
unimplemented.

Upper geometric face Y now accompanies capacity in UV.y, so smooth vertex
normals cannot discard eligible upper wood. Upward geometry selection and
diameter limits remain. Actual rendered snow stays subtle on small twigs.

Tests in BOTH ordinary launch (no snow/tree flags) and baseline-only launch:
all40 trees, per-cap depths0/3/6/12 inches, clear, natural snowfall, pause,
Summer/Winter lifetime, upper-only faces and F2 latch pass. Separate package
dist-24.25; no performance conclusion from this run (GPU load variable).

## DEV-JS-24.26 — preserve snow on planar upper branch faces

Confirmed running user build24.25 with both snow flags. Curvature inference
was discarding faces with no finite radius:3030 of7828 eligible upward faces
across five meshes. This directly explained missing snow on large planar wood.
Fallback uses triangle altitude as conservative local width; capacity has a
width-derived lower bound. Does not loosen upper-face orientation requirement.
Tests assert every eligible face produces16 subdivided triangles; planar
PlaneMesh regression formerly omitted now passes. Cylinder diameter capacity
monotonic/saturating test still passes.40-tree/depth/snowfall/pause/clear/season
test passed and close-up inspected. Rendering shape remains subject to user
review; local width is approximate, not authored branch metadata.
Separate package dist-24.26 retains previous builds.

## DEV-JS-24.27 — heavy snowfall presentation

Heavy (default appearance) and Blizzard choices added alongside four existing
styles. New single MultiMesh16384 GPU-animated quads in a camera-centered,
world-anchored wrapping volume. Edge fade, variable speeds/flutter, wind drift,
9% low powder quads; screen-size floor preserves distant flakes. No per-frame
CPU particle uploads. Existing landing flakes and accumulation unchanged.
Environment fog supplies atmospheric visibility loss, with sun/moon-scaled
light energy; switches off with flakes, zero intensity or older styles.
Environment changes clear prior fog; teardown clears owned fog. Pause freezes
the added particle clock. This is full-resolution bounded-particle rendering,
not NVIDIA's reduced-resolution particle pass. Canopy collision/shelter for
these extra atmospheric sprites is not yet represented; opaque depth testing
remains. Ground snow/shelter/track authority unchanged.

Tests heavy_snow_test: steady/heavy/blizzard, close3/wide17, pause, flakesoff,
zero intensity, midnight and teardown PASS. Screenshots inspected. Timings
varied substantially with simultaneous GPU work; initial comparison ~25.6ms
steady vs29.5ms heavy, later transient95-103ms then29ms. Not a reliable isolated
benchmark. Fixed16384-quads budget retained, older modes available. Separate
package dist-24.27 exported, previous versions retained.

## DEV-JS-24.28 — rejected snow presentation removed from runtime

User rejected heavy/blizzard effects and unconvincing branch caps. Restored
four snowfall appearance choices, Steady default. Heavy layer no longer
instantiated or updated; no added storm fog. Bare caps no longer created.
Experiment sources and prior packages retained for history only. Ground snow
accumulation, tracks, shelter storage, moonlight, east-bank deployment and
F2 latch unchanged. Snow rollback test verifies four options/default, no
caps/fog, visible earlier flakes, baseline accumulation and teardown: PASS.
Separate dist-24.28 package; tree-snow work deferred.

## DEV-JS-24.29 / 24.30 — isolated branch research comparisons

24.29's rounded capsule prototype was rejected as tube-like and not promoted.
24.30 adds the opt-in --snow-methods comparison and a dedicated launcher. Four
independent implementations and exact simplifications are recorded in
[FOUR_BRANCH_SNOW_METHODS.md](FOUR_BRANCH_SNOW_METHODS.md). NVIDIA exposure shader,
Fearing redistribution snapshots, Hinks/Museth local volumetric package snapshots,
and Reynolds persistent GPU surface map. Common continuous branch/fork fixture;
normal game and ground snow remain unchanged. Source geometry/material assets are
preserved. Visual acceptance and forest deployment remain pending.

## DEV-JS-24.31 — selectable object snow integration (validation in progress)

One Object snow selector in Environment Setup, not separate launchers. Method 2
is the Fearing surface redistribution and method 3 the Hinks/Museth local
volumetric package reconstruction. Both currently cover the five imported bare
maple variants, repeated across the battlefield. Summer/fall foliage and pines,
rocks and arbitrary newly imported objects do not yet have calibrated assets.

Equivalence is INCIDENT snowfall depth in physical inches: 0.1 inch per 10
seconds at 100%, 0.3 inch at 300%. +/-3 inches, pause and clear are shared inputs.
Each tree owns its dose history; changing methods never resets that history or
writes to ground snow/tracks. Different methods retain different volumes, so
switching is not an equal-retained-mass comparison. The earlier proposal to force
identical retained volume was dropped after measured capacity differences on
narrow branches. No artificial multiplier makes one method match the other.

Bakes use actual source bark triangles, preserving the tree skeleton and scale.
The signed mesh volume exposed inward winding/normals on these exports; only
the snow builder corrects orientation, leaving original assets untouched. Sites
retain independent vertical branch layers. Method 2 conserves deposition plus
shed volume. Method 3 has static wood and persistent dynamic fields, normal-based
stability, sliding, tangent-circle retreat and local parabolic/linear packages;
added volume is measured from the implicit field. It is not a filtered version
of method 2. Its package radius follows local support thickness.

Scope/limits: offline snapshots at 1/3/6/12/18 inches, volume-curve interpolation
between snapshots, bounded to 18 inches; switching snapshot topology may still
be visible at very close zoom. Method 3 has bounded package trials and does not
implement the paper's complete residual transport or thermal/wind simulation.
Its unretained balance includes rejected/budget-limited deposition and must not
be interpreted as a measured physical shedding rate. Static self-shelter is
baked; dynamic inter-object shelter/reorientation is not solved by these assets.
Branches share the existing tree wind deformation and snow lighting globals.
Ground authority, fine tracks and terrain shelter accumulation are unchanged.

Runtime loads compressed ArrayMesh resources cached per variant/method/stage;
voxelization and mesh conversion occur in the build, not in the game loop.

Rebuild: node scripts/build-object-snow.mjs, prepare, then run
object_snow_bake.gd headlessly with the absolute source generated/object-snow
folder as the user argument. Re-prepare afterward to copy the resources.
Validation results and package path will be appended after the gates finish.

Validation completed for DEV-JS-24.31:
- 50 compressed mesh resources built for all five variants and both methods.
- Native integration: all 40 trees, repeated selection, unchanged dose history,
  clear, seasonal rebind, 300% active snowfall (0.3002 inches in ~10 seconds),
  close/normal views and day/night lighting passed. Worker teardown active=0.
- Ground regressions: 4,200 stamps preserve old tracks; shelter removal does not
  reveal hidden snow; sheltered cuts/refill and melt/snapshot checks passed.
- RTX3070, 1280x720 test window: close-view medians 7.16-7.35ms. Wide zoom80
  baseline42.16ms, Fearing43.35ms, Hinks43.98ms (local observations, not a claim
  about other machines). First depth load43.63ms, first method switch37.21ms.
- Internal images inspected: method2 is visible at ordinary gameplay zoom;
  method3 is much more restrained on these thin bare branches. Fine close-up
  grid/scalloping remains visible. Pine/rock suitability is not yet validated.
- Separate dist-24.31 export passed without warnings/errors. Prior packages,
  original browser sources and helper fallback preserved. User visual approval
  remains pending; this is a selectable review integration, not a claim that
  the full papers' physics or all future object types are finished.
Packaged ordinary-entry smoke (no baseline flag): two battle entry/exit cycles,
all40 snow meshes and both selections passed; workers started2/stopped2/active0.

## DEV-JS-24.32 — restore the accepted default and capture December 4 work

User-designated baseline: C:/Users/james/Tools/GodotJS-development/dist-24.28.
A direct PCK directory/hash audit against24.31 found no removed entries. Movement,
baseline compute/owner, disturbance/track bank, foot/body brushes, ground shaders
and engine executable were identical. Changed baseline entries were combat_hud,
outdoor_view, snow_system, package_entry, project.binary, uid cache and revision
metadata. New object-snow/prototype resources were additions.

The delivery mistake was launch configuration: accepted baseline snow and its
World Snow Gauge still required --snow-baseline-trial, used in visual tests but
not supplied by the delivered ordinary executable. This is now centralized in
snow_backend.gd: uniform baseline is the ordinary default. Explicit historical
GPU, legacy and external-helper comparisons remain available. Timing policy and
gauge use the same selection rule. No changes to movement, track algorithms,
ground shaders or accepted baseline compute implementation.

Retains today's selectable tree-snow integration and its documented limits.
Prior dist24.28/29/30/31 are untouched. No remote push; user verification required
before publishing. Full local checkpoint includes source snapshot, Git history,
audit evidence and checksums. Proton cloud-sync completion is not asserted.
24.32 verification: ordinary/no-baseline-flag integration passed all40 trees,
method switching, accumulated dose, clear, seasonal reload and active snowfall.
Movement variation and mixed wet/dry corner tests passed. Live elf and orc snow
walks passed distinct gait phases, no heading/position snaps, off-center travel
and correct tactical endpoints; track capture inspected. Packaged no-baseline-
flag test explicitly asserts baseline owner, WorldSnowGauge and +3-inch world
level; two scene transitions passed, worker count returned to zero. Export clean.
User verification and repo push remain pending.

User accepted DEV-JS-24.32 on December 4 and explicitly designated it the main candidate. Candidate integration includes the exact 653-file pending set verified by SHA256 against the archived checkpoint. No baseline files were deleted. The native candidate is the primary development build; the browser site remains a preserved migration reference.


## DEV-JS-24.33 — tree-snow refinement review (December 4)

Separate local review build; DEV-JS-24.32 remains the accepted main candidate.
No change to original tree geometry, ground snow authority/shaders, shelter
history, actor movement, or tracks. Both object-snow methods remain selectable.

Fearing: welded contour relaxation removes the regular staircase at open mesh
edges; interior smoothing and reconstructed normals soften the sampled surface.
Each relaxed vertex is reprojected onto actual supporting wood. The deposition
and redistribution calculation remains unchanged and retains its input/retained/
shed conservation check. Presentation smoothing is not a new physical solver,
and its rendered volume is not guaranteed identical to the solver integral.

Hinks/Museth: vertical intersection intervals determine static-field sign at
sharp edges/forks; refined ray intersection finds the actual dynamic snow
surface. Deterministic sub-cell landing locations avoid repeatedly depositing
at identical grid sites. Current-field normals and adaptive support-circle
radius/retreat improve package acceptance on narrow supports. This remains a
bounded package method, not the complete wind/residual-transport paper solver.
Same incident inches as before; no artificial retained-mass multiplier.

Both: exact local wood anchors reject unsupported/far-below-branch anchors.
Growth collapses all the way to that support instead of clamping collapse to
0.2 model units. Near-zero residual surfaces are discarded. Indexed ArrayMesh
resources share identical vertices without changing the reconstructed triangles.
Offline 1/3/6/12/18-inch snapshots remain; discrete topology changes at stage
boundaries are still a limitation. Fine twigs may retain little visible snow.
Pine/rock calibration is still future work, not claimed validated by this pass.

Validation: dedicated contour/support and sustained volumetric-deposition tests
pass. Ground baseline regression passes rate, shelter history, 4,200 old-track
retention, local refill, water history and clearing. Movement variation passes.
All 40 trees pass switching without dose reset, season rebind, clear and 300%
active snowfall (0.3001 inches in ten seconds). Close-view medians 7.19–7.40 ms.
Final wide-view, package and visual-review results follow below.

Final DEV-JS-24.33 validation:
- All five variants rebuilt at original .0125 world-unit sampling; 50 indexed
  resources. A .00625 experiment increased mesh cost sharply and was not shipped.
- First specimen method3 heavy retained solver volume increased from .001387 to
  approximately .0044 world-unit cubed; growth continues between later doses.
  This is solver-retained volume, not a claim about exact reconstructed volume.
- RTX3070, 1280x720: zoom30 hidden/Fearing/Hinks medians39.13/39.54/40.42ms;
  zoom80 medians41.09/42.70/42.84ms. Close view7.19–7.40ms. Hardware-local results.
- First depth load26.13ms; first method switch27.11ms. Internal captures inspected
  at .01/1/3/12 inches and gameplay/close/extreme-close zoom. Large early stretched
  clusters are absent in inspected views; small volumetric scallops remain.
- Separate dist-24.33 export clean. Packaged ordinary-default smoke passes two
  scene transitions, both methods, +3-inch baseline and WorldSnowGauge;
  workers started2/stopped2/active0.
- PCK comparison to accepted24.32: no removed resources; all39 selected ground
  snow/movement resources byte-identical. Outside object-snow assets, differences
  are the object shader/bake script and build metadata/HUD revision/UID cache.
- Logs and package audit: .local/tree-snow-refinement. User visual acceptance
  pending. No remote publication or change to accepted dist-24.32.


## DEV-JS-24.34 — mixed fir/maple forest

Restores all five authored fir variants at ten existing forest sites, with both selectable alpha-aware snow methods and winter evergreen shelter. Ground snow, tracks, movement and accepted maple snow resources preserved. Separate review package; see [fir integration and checks](FIR_SNOW_DEV_JS_24_34.md).


## DEV-JS-24.35 — tree snow growth and hover help

Corrects restricted snow support/reconstruction and continued accumulation for both selectable methods on firs and bare maples. Removes native hover helper text while preserving control labels and Workshop workflow. Separate review build; ground/movement/shelter code preserved. See [implementation adaptations and validation](TREE_SNOW_GROWTH_DEV_JS_24_35.md).

## DEV-JS-24.41 — fir placement deferred

Removed the ten fir sites from the active battlefield, leaving 30 existing maples in their original positions and variants. Placement data is filtered before collision and canopy consumers; original source sites and all fir assets remain intact. Retained trees carry their original source indices so seasonal models and object-snow shapes stay matched. The object snow regression passed with 30 non-evergreen trees, method switching, accumulation history and active snowfall. Separate test package: dist-24.41.

## DEV-JS-24.47 — standalone MOB Graph Editor

Separate title-screen link and Launch MOB Graph Editor.cmd, with its own graph
canvas, node inspector and preview dock. The rejected integrated graph has been
removed; the original Workshop remains unchanged. See docs/NATIVE_MOB_WORKSHOP.md.
Local package: C:/Users/james/Tools/GodotJS-development/dist-24.47/AdventureParty.exe.
Accepted combat, snow and movement code is unchanged; this is not publication.

## DEV-JS-24.48 — standalone equipment and sequence tools

The graph editor adds live equipment handles/numeric fitting, original hand and
quiver adapters, reusable calibration, and the original trim/bow-sequence timeline
and composer. Source connections remain visible on the graph. See
NATIVE_MOB_WORKSHOP.md for controls, scope and isolated regression entry points.
Review package: C:/Users/james/Tools/GodotJS-development/dist-24.48/AdventureParty.exe.
No combat, snow, movement or original Workshop UI changes; no remote publication.

## DEV-JS-24.49 — standalone inventory and loadouts

Adds dedicated graph inspectors for always-carried inventory, armor/ammunition,
notes, optional weighted loadouts, original hand validation and non-mutating
sample rolls. Browser loadout functions run in embedded V8. See
NATIVE_MOB_WORKSHOP.md for scope and isolated orc/elf regression checks.
Review executable: C:/Users/james/Tools/GodotJS-development/dist-24.49/AdventureParty.exe.
Original Workshop and accepted battlefield systems remain unchanged.


DEV-JS-24.50 (2026-12-05): Identity-only inline graph editing. Review with
C:/Users/james/Tools/GodotJS-development/dist-24.50/Launch MOB Graph Editor.cmd.
Source graph regressions and packaged Identity orc/elf round trips passed.
Previous builds and paused broader stats work preserved; see NATIVE_MOB_WORKSHOP.md.

DEV-JS-24.51 (2026-12-05): compact Identity and Model & appearance controls
consolidated in the root; internal step/module-order fields hidden. Root and model
replacement tests passed in the packaged executable. Review via
C:/Users/james/Tools/GodotJS-development/dist-24.51/Launch MOB Graph Editor.cmd.

DEV-JS-24.52 (2026-12-05): Characteristics & classes edits directly in the
compact node. Packaged orc/elf editing and save/reopen tests passed. Review via
C:/Users/james/Tools/GodotJS-development/dist-24.52/Launch MOB Graph Editor.cmd.

DEV-JS-24.53 (2026-12-05): live root height/tone preview plus a calibrated
feet/inches ruler. Full model/up-axis rebuild remains separate. Review via
C:/Users/james/Tools/GodotJS-development/dist-24.53/Launch MOB Graph Editor.cmd.
Earlier packages preserved. See NATIVE_MOB_WORKSHOP.md for timing measurements.

DEV-JS-24.54 (2026-12-05): AI Behavior node now contains all existing creature
data as compact inline controls. Review via
C:/Users/james/Tools/GodotJS-development/dist-24.54/Launch MOB Graph Editor.cmd.

## Combat AA and gauge change (2026-12-06)
User-selected replacement for the earlier TAA/gauge baseline: combat now uses 4x MSAA initially with TAA off. The MSAA button beside combat view controls toggles 2x/4x live and retains the choice across encounters within the process. Root-project TAA is also disabled. Independent outline silhouette MSAA remains 4x. The World Snow Gauge UI and its HUD update hook are removed; snow simulation and weather controls remain. --combat-msaa-test validates both modes, label, no TAA, session preference and gauge absence.

The combat MSAA toggle now cycles 2x → 4x → 8x → 2x. Default remains 4x; session preference and disabled TAA are preserved.

Tree placement (6 December 2026): uniform 12% probability across eligible interior hexes, with a three-hex boundary setback. Stream/root clearance and deployment clearings remain. Fixed seed keeps encounters reproducible. Focused tree_distribution_test.gd passes with 226 trees; four quadrants contain 66/50/75/35 trees. Distribution follows available dry area, not a border density gradient.
