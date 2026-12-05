# DEV-JS-20 — meadow plant clumps on the battlefield

The outdoor battlefield now defaults to Meadow plant clumps (construction 6).
This integrates VegetationHybridLab method A into the actual GodotJS development
project. Original grass and the five previous construction experiments remain.
This is a local integration; no remote publishing or browser-source changes.

## Source and adaptations

`native/godot/meadow_assets` contains 36 unchanged cached meshes: four variants of
grass clumps, broad ground leaves and flowers at three geometry-detail levels.
`provenance.json` records their SHA-256 and the source lab. This uses geometry,
not the baked-cluster cards or layered-turf alternatives. The source botanical
UV tags, meadow palette, leaf ribs, veins, petals and seed heads are retained.

The battlefield's eligible grass root buffer is authoritative, including the
original root elevations. The shared authored-to-world scale calibrates plant
size to the game. Deterministic seeded filtering produces patches and companion
species; it does not change terrain, blocked hexes, navigation or tree placement.
This adapts distribution to the battlefield rather than copying the small lab's
rectangular plot layout. Lighting remains the game's environment.

The material uses the existing GPU weather wind, unit-clearance mask and snow
press/coat functions. This is an explicit adaptation from the lab's independent
wind clock. No new CPU animation loop, physics simulation or wind worker.
Grass cast shadows stay off, matching the battlefield's existing policy.

Eight-world-unit chunks provide culling. Screen-size LOD switches mesh detail
without thinning the selected population. Density changes use a nested, sorted
population reserved at setup; they update visible instance counts without
regenerating meshes or moving plants. Height remains a shared shader uniform.

## Controls

Native Diagnostics: Grass -> 6 Meadow plant clumps (default); Original remains.
MEADOW: 0–200% coverage, applying only to the new meadow mode.
HEIGHT: existing 25–200% height control. Wind: existing environment control.
Controls are session settings. Other grass modes are unchanged.

## Validation

Pinned GodotJS toolchain verification passed without changing hashes or versions.
`meadow_clumps_test.gd` passed: default selection, assets, equal restoration,
density without rebuilding, height, screen-size LOD, finite transforms/bounds,
clearance binding, retained trees/blocked map and scene teardown.

The full encounter test recorded 136,934 selected plants in 1,190 batches,
1,148 ms setup, median 19.043 ms and p95 20.397 ms on the local RTX 3070.
This is one full-scene measurement, not an isolated renderer speed comparison.
User visual acceptance is pending.

Established development gates passed: combat camera; 20,000 source-exact snow
deposits; 16,384 source-exact snow/track samples; melee/ranged timing and rules.
Packaging uses the existing main development command and rejects export errors.
`-- --meadow-test --windowed` runs the packaged meadow fixture.

Use the normal Launch Adventure Party.cmd for current source, or the refreshed
GodotJS-development/dist/AdventureParty.exe for the standalone snapshot.
Keep the package's PCK, fallback and Workshop folders with its executable.

## DEV-JS-20.1: physical composition diagnosis

User rejected the visual translation; mechanical integration is not visual acceptance.
All 36 copied mesh files match their source SHA-256. A four-variant clump render
with original and battlefield shaders, matched transform/camera/light and neutral
wind/snow/clearance produced pixel-identical 1280x720 images. The isolated lowest
LOD renders visibly replace curved blades with angular segments while preserving
much seed-head geometry. This verifies a physical detail mismatch, not complete
field-level causation.

Reference geometry is now the default at every zoom. Disable MEADOW: reference
geometry in Native Diagnostics to compare the old adaptive LOD. Variant, yaw and
size are independently seeded again; size uses the source 0.65�1.25 grass and
0.65�1.15 companion ranges instead of the existing coverage field. Terrain placement,
world-scale conversion, density and gameplay weather/contacts remain as before.

The high-detail full battlefield fixture measured median 59.375 ms / about 17 FPS
and p95 64.026 ms, 136934 plants. This is a costly visual diagnostic baseline,
not a performance improvement. Full-scene visual parity remains UNACCEPTED;
identical isolated renders do not establish field composition or lighting parity.

## DEV-JS-20.2: explicit detail and lighting comparison

The previous checkbox selected reference-high versus automatic, which can resolve to the same high mesh at close zoom. Replaced it with full curves, forced simplified and automatic choices that apply immediately and persist through construction changes. A separate COMPARE: meadow lab lighting switch applies the source ambient color/energy, sun direction/energy/color and filmic tone mapping to the whole battlefield, then restores current game daylight on disable. It does not alter plant positions, palette, camera, gameplay, renderer, ground materials or grass-shadow policy. SSAO is not reproduced on Mobile. This isolates lighting; it is not a claim of complete reference parity.

The production-HUD signal fixture verified forced detail changes, unchanged plant node identity, filmic reference environment, exact sun energy and restoration of the original environment. Full battlefield fixture and teardown passed. Visual acceptance remains pending.


## DEV-JS-20.3 — lab rendering defaults (2026-12-03)

User explicitly authorized changing the engine rendering defaults to reproduce the lab. Forward+ now replaces Mobile, with TAA and no MSAA on the actual combat SubViewport. Lab fixed sun/ambient/Filmic lighting starts enabled; disabling Meadow reference lighting restores dynamic time/season/cloud illumination. AO remains enabled in both environments (radius .65, intensity 1.5, power 1.3). Sun uses lab 4096 atlas, 80 distance, .25 normal bias, .03 bias, .55 angular distance and blur 1.

Meadow grass and flowers use low-mesh shadow-only proxies; broad ground leaves do not cast. Proxy population tracks density without regeneration. Plant custom colors now use the lab linear conversion and brightness variation. Original lab meadow color/normal textures are tiled at calibrated plot scale, preserving stream, wear, puddles and snow composition. Camera starts at lab pitch/yaw and calibrated meadow framing; combat renders at least 1440 wide and 900 high, preserving aspect and input-coordinate counter-scaling.

Validation: pinned engine verification via standard prepare/package; four regression gates passed (camera, exact snow deposits, source snow parity, combat timing); meadow controls/density/geometry regression passed; GPU environment assertions passed at 1440x922 with 796 shadow batches. Native fixture meadow_environment_test.gd checks defaults and dynamic-night restoration. Import newly added PNGs through the editor before script checks on a clean prepared checkout; packaging performs import/export. Export succeeded without errors or warnings.

Visual status: rendering configuration is matched; complete population/composition parity is NOT claimed. Battlefield placement masks and clump overlap still differ from the source lab. TAA motion ghosting and full weather visual acceptance remain user QA. Engine version stays pinned; no gameplay/snow algorithm changes.

## DEV-JS-20.4 — exact meadow checkpoint

The prior field remains visually unaccepted. To isolate transfer from engine rendering, work/export_exact_patch.gd in the grass chat loads the approved VegetationHybridLab at Balanced, selects method A / mixed meadow, freezes wind, and exports all 7,533 plants with their live MultiMesh buffers, chosen LOD meshes, shadow proxies, actual materials, ground, camera and environment. Resource copies embed shader code and decoded texture pixels so no external lab paths or cross-version import UIDs remain. The portable runtime derivative is meadow_assets/exact_reference.scn (216 nodes).

The same exported patch was captured with Godot 4.5.1 and inside Adventure Party's actual combat SubViewport under pinned GodotJS 4.6.1, both 1440x900. Non-background RGB MAE is 2.995/255; 95th percentile absolute channel difference 11. Game image is slightly softer. This is close correspondence, NOT pixel equivalence or battlefield acceptance. No density or generation fix is implied.

Packaged --exact-meadow-reference loads the real encounter then disables its processing, hides normal battlefield content/UI, and displays the exact patch through the combat viewport. Wind toggle uses the preserved lab shader; default frozen for comparison. Close reference exits safely through EvaluationShutdown. --exact-meadow-test captures user://exact-meadow-game.png and automatically exits after 90 frames. Normal startup still loads the current battlefield.

## DEV-JS-20.5 — CPU worker experiment

Meadow placement, deterministic species/scale/color selection, sorting, bounds and GPU-ready float buffers now run on a dedicated Thread. This is another CPU core scheduled by the OS, not a second physical computer or the snow worker. The helper owns only local data and does not access the scene tree, live materials or RenderingServer. Main-thread installation uses whole MultiMesh buffers with a 2 ms per-frame scheduling target (one batch may overrun), creates the same shadow proxies, and disables processing once ready. Teardown joins the worker; no abandoned thread can access freed scene objects. Thread-start failure falls back to synchronous data preparation.

--meadow-main-thread selects synchronous preparation for comparison; both paths use the same generator and staged uploads. meadow_worker_benchmark.gd runs fixed-view, AI-disabled, VSync-disabled 200% coverage with 120 warm-up and 240 measured frames, then hashes all instance buffers. Read launch-blocking separately from total progressive setup time; neither implies steady-state FPS savings. Worker OS scheduling is not pinned to a particular physical core.

Visual geometry, density maximum, lighting and weather are unchanged. Original generated buffer SHA256 before bulk-upload optimization: 4cfbe8ec3d8cd15d7cc6f3fd283ddb9970ddab9ffb9b8f5c3dad838dffc59ee0 at 274,483 visible plants (200%). Native tests now wait for setup_complete before population assertions. Four required camera/snow/combat gates passed.
Final fixed-view 200% A/B: main median 29.757 ms (33.606 FPS), p95 30.957 ms, launch block 2347.961 ms, total progressive setup 13917 ms. Worker median 29.849 ms (33.502 FPS), p95 31.016 ms, launch block 1175.860 ms, setup 12550 ms. Both hashes exactly match the pre-bulk buffer hash above. No meaningful sustained FPS gain; longer progressive installation is a deliberate responsiveness tradeoff, not a loading-speed claim. Meadow controls/restoration test passed. Actual user camera reported 23 FPS; benchmark view is different.

## DEV-JS-20.6 - four battlefield comparison modes

Environment / Native Diagnostics now exposes A current geometric meadow at 200%, B baked normal-mapped understory plus tallest grass/flowers/broadleaves, C the same understory plus smaller grass represented by normal-mapped cards, and D a shallow 12-step parallax variant of C. Selecting a mode resets coverage to 200%; camera, lighting and source population remain fixed. A is the startup default. FPS text includes the active letter. Geometry/card switches reuse prepared buffers, without reseeding or regenerating the meadow. All modes retain the dedicated placement worker. B omits smaller grass/shadow proxies; C/D retain the baseline low-mesh shadow proxies. Flowers and broadleaves remain geometric. Ground normals do not create silhouette, independent wind or geometric shadows; clumps/cards retain shared wind and snow/clearance deformation.

Integration correction: prepare copies scripts/godotjs-battlefield/outdoor_ground.gdshader over the native shader. Consequently the DEV-JS-20.3 ground-material statement above did not describe the effective packaged ground. This release implements B/C/D in that effective shader while deliberately retaining the existing A ground response. Battlefield snow projection and snow algorithm overrides are preserved. The mode fixture now verifies effective shader code as well as parameter values, so setting an unused shader parameter cannot falsely pass.

New assets are runtime bakes of the existing procedural mixed-meadow lab, with per-file provenance/hashes in meadow_assets/comparison_assets.json. Ground bakes store unlit color, normals and height; cards use the existing lab coverage/brightness/tag and object-normal atlases. The ground is a repeated patch and can expose repetition or flatness; D can expose parallax stepping. These are comparison candidates, not a claim of visual parity or final production materials.

Fixed-view RTX 3070, 1440x922 battlefield viewport, VSync off, AI paused, 100 warm-up / 150 sample frames per mode: A 29.499 ms / 33.90 FPS, B 11.097 ms / 90.11 FPS, C 15.451 ms / 64.72 FPS, D 15.835 ms / 63.15 FPS, restored A 29.644 ms / 33.73 FPS. p95: 30.505, 11.869, 16.112, 16.342 and 31.203 ms. These are short controlled samples, not guaranteed gameplay rates. Population A/C/D 274483, B 74970. Reported triangle totals include all batches before visibility culling, not actual per-frame GPU triangles. Earlier runs with concurrent regression work or mode interference were discarded.

Validation: actual HUD selection signals, unchanged camera and meadow identity, counts, effective ground shader and restoration passed; camera, snow deposit/source parity and combat timing gates passed. Screenshots inspected for each method. Packaged smoke test exercises all four modes and restores A. Normal maps/cards remain experimental and require user visual selection.

## DEV-JS-21 - vegetation rollback at user request

Removed the meadow integration, imported assets, placement worker, exact-reference runtime and A/B/C/D comparison experiments. Restored original grass and the six pre-import construction choices, ground shader behavior and original camera framing. User explicitly retained reference lighting, shadow settings, Filmic tone mapping, SSAO, Forward+, TAA and the associated viewport quality settings. The reference lighting toggle remains available. Weather, snow, combat, Workshop and independent lab projects are preserved. Recovery files are outside the project in the grass chat work/meadow-rollback-recovery folder; no ZIP was created. Generated stale meadow resources were also removed before packaging.
