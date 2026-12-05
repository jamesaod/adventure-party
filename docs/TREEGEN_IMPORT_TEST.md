# Tree Generator battlefield import test — G059

Five Norway maple variants from coan's Tree Generator 1.1, seeds 5, 12, 23, 37, 51. This is a summer-only visual import test, not a replacement of the production seasonal catalog. Forty existing battlefield sites cycle through the five assets. Gameplay tree positions/navigation are unchanged. Existing production assets remain intact; disable `treegen_forest.gd.ENABLED` to restore them on a new encounter.

Source: owner-supplied treegenerator_1.1.blend.zip. Blender 5.1.1 loads the Blender 3.6.11 project with a repaired node-link warning. Repeatable exporter: tools/tree-production/treegen/export.py. Run against the original extracted tree.blend. Authoring-save script reconstructs the five editable generators from manifest.json. Original package and packed editable sources are archived privately; do not publish the purchased generator.

Scale: source declares METRIC with scale_length=1. Render conversion is the existing AUTHORED_TO_WORLD=1.5/3.048, preserving the game's ten-foot hex calibration. No independent visual size multiplier. Coordinates and placements remain hex-based. Lowest separate woody component vertices were measured, excluding the ground-connected trunk; branch-start is raised in .025 increments until all woody branches clear 3.048 source units. No whole-tree scaling to pass. Editable versions and final runtime dimensions are recorded in treegen_test/manifest.json.

| Seed | Branch start | Triangles | Lowest woody branch (source units) |
|---|---:|---:|---:|
| 5 | .200 | 8650 | 3.583 |
| 12 | .225 | 11690 | 3.742 |
| 23 | .375 | 3844 | 4.074 |
| 37 | .200 | 9016 | 3.391 |
| 51 | .225 | 8700 | 3.513 |

Geometry instances are realized offline. Named corner UVMap is converted to a conventional UV layer. Original leaf/bark shader color and tangent normals are baked through Blender at 1024 square, along with the original leaf alpha ramp. Four shared runtime texture files (bark color/normal, leaf RGBA/normal); explicit mipmaps and anisotropic sampling. Alpha-cutout .5 and two-sided leaves, shadows and tree occlusion masks use the existing native material system. Blender's translucent BSDF is not exported; Godot daylight/material response differs. Summer color is baked, not a live season shader. Wind, seasonal variants, harvestable clubs and environmental integration remain outside this import test.

Validation: Godot import passed; GPU outdoor gate passed (40 new trees, five unique variants, all 81 water probes, original movement blocking, setup and teardown); original production seasonal gate passed nine switches. Visual render inspected at forest and five-tree review scale. User appearance approval remains pending.

RTX 3070 Mobile renderer, fixed camera, uncapped staged run: full scene median 16.185 ms, p95 16.933 ms; water+grass median 14.902 ms. Difference 1.283 ms is a staged whole-frame comparison, not isolated GPU timing. Full scene 283 draws, 349034064 video bytes, setup 3030 ms. Do not generalize to other cameras/hardware or concurrent workload.

## G060 leaf material correction

Controlled renders isolated normal-map removal, shadow removal, and native material substitution. Disabling normal maps did not remove the black patches. Native StandardMaterial3D two-sided shading removed the artifact in the actual battlefield while retaining leaf/bark self-shadows. TreeGen leaf materials now bypass the legacy custom foliage shader; other trees retain their existing path. Native tangent/back-face handling, original albedo and normal textures, alpha scissor with MSAA alpha coverage and anisotropic mipmaps are preserved. Specular strength is 0.3, matching the original Blender Leaf Principled shader, instead of the glTF import default 0.5. No global daylight brightening or emissive fill.

Verified all five variants use the correct native leaf material and original textures. Sunrise (05:30) and midday (11:00) renders inspected. Warm sunrise coloration remains intentional. Battlefield/navigation/teardown GPU gate passed; measured full scene median 15.657 ms, p95 16.539 ms (not a controlled speedup claim). Regression added to run-godot.mjs. User visual approval remains pending.

## G061 fuller foliage and stable zoom shadows

- Increased native generator leaf probability .20 -> .30 after inspecting seed 5 first; branch placement, seed, physical scale and measured woody clearance are preserved. Counts now: seed 5=11062, 12=15086, 23=4900, 37=11512, 51=11040 triangles. Four shared runtime 1024 atlases retained. Source leaf orientation and bark maps remain unchanged.
- Added Godot native texture-tinted backlighting at .3 to approximate thin-leaf transmission. This is a real-time approximation of the source translucent BSDF, not a literal Cycles shader translation. No emission or global lighting changes. See https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html#class-basematerial3d-property-backlight-enabled
- Rendered the exact seed-5 geometry in Blender and Godot with matched orthographic camera and sun direction. Source sky illumination uses the Blender world; Godot uses its procedural sky, so this is not a photometric renderer equivalence test. Shape agrees, remaining illumination response differs. Source render: .local/treegen-audit/source-detail-comparison.png; native: leaf-fixed-11.0.png. User appearance approval pending.
- ROOT CAUSE of disappearing canopy shadows: automatic glTF mesh LOD generation. Controlled full-mesh test restored the missing shadow footprint. Disable meshes/generate_lods on all five imports and in the exporter. Keep directional shadow splits, camera, bias, grass and sun settings unchanged. Do not replace with solid proxy shadows. Future hand-authored LODs must preserve canopy silhouette and shadow coverage.
- Before the fix, default-mesh shadow strength at zoom 8 was ~259 versus ~414 with the complete SAME mesh. After the detail change/fix, full-footprint strength ranges 453.3–457.9 across zoom 8/12/20/37/50; common visible center ranges 86.69–87.15 across all seven zooms including 2/4. Tests verify imports for every seed, pixel coverage for seed 5, original alpha maps and native material settings. This preserves canopy coverage; finite-resolution shadow edge sampling still changes slightly with zoom.
- Final Vulkan outdoor test: 40 trees, 721372 grass roots, full-scene median 18.684 ms (~53.5 FPS), p95 19.195 ms. Water+grass median 16.909 ms; tree-stage difference 1.775 ms. 283 draw calls, 347963056 reported video bytes, setup 3099 ms. Fixed camera/RTX3070 run, not isolated GPU timing and not a controlled performance gain comparison. 60 FPS target not met in this sample.
- Source archive: five-norway-maples-detailed.blend and G061 exporter/manifest copies saved with verified hashes under Current Source Assets/treegen. Original purchased source and prior authored trees preserved. Cloud sync not independently verified.

## G062 autumn and winter

The existing SEASON dropdown now selects all five TreeGen variants for Summer/Fall/Winter and retains its seasonal daylight behavior. Autumn uses the generator Leaf shader baked at season .8, on the accepted summer canopy (peak-fall presentation, without the generator's seed-dependent late-fall leaf shedding). Winter removes leaf primitives entirely. All seasonal assets reference the exact summer geometry buffers; wood, ground datum, UVs, scale and branch clearance cannot drift. Bark and normal maps are shared; only the autumn RGBA atlas is additional runtime artwork. Automatic LOD remains disabled for all fifteen imports.

Repeat exports: run export.py against the original tree.blend with TREEGEN_SEASON=Fall and then Winter; unset the variable afterward. Run node tools/tree-production/treegen/make-seasons.mjs and node tools/tree-production/treegen/season-manifests.mjs to construct the retained-canopy and bare-wood runtime variants, then Godot import. The intermediate native .8 generator output sheds leaves; make-seasons is intentionally the final runtime authoring step.

Summer/Fall triangle counts: 11062,15086,4900,11512,11040. Winter: 3586,5126,1624,4216,4020. These are foliage seasons, not snow accumulation or falling-leaf animation. The accepted summer look is unchanged.

Validation: actual UI dropdown exercised for six switches across 40 trees; foliage counts 40/40/0, original transforms and navigation unchanged, seasonal lighting selected, teardown passed. GPU screenshots inspected for autumn and winter. Shared-buffer geometry contract and automatic LOD flags verified for every seed. User visual approval pending.

## DEV-JS-24.42 — seven-preset forest evaluation

The combat forest now contains 640 trees: Maple 99 (five accepted variants), Oak 84, Elm 99, Aspen 81, Birch 72, Pine 110 and Spruce 95. These are the purchased coan Tree Generator presets, not the deferred fir assets. Original source sites, assets, browser implementation and earlier executables are retained.

Placement uses graph distance from the actual playable hex boundary. Both outer rows are completely occupied (396 cells), including stream crossings at the border for this deliberately fully occupied stress test. Interior densities step down from 32% to 12% to 1.2%, excluding water and protecting deployment areas. Only two trees occupy the central 271 cells (hex radius <10). Seed 724205 is fixed so camera/performance comparisons use repeatable placement. Occupied cells enter the existing navigation blocking list.

Additional presets preserve source geometry, UVs, native dimensions and alpha cutouts; bark, leaf/needle color, normal and alpha come from offline 1024-square source-shader bakes. Autumn uses source leaf color at season .8 with identical canopy geometry; winter removes deciduous leaf primitives. Pine/Spruce remain evergreen. Automatic import LOD is disabled to preserve foliage/shadow coverage. Existing maple geometry/materials/calibrated snow are unchanged. The additional presets do not yet have calibrated Fearing/Hinks-Museth snow meshes: they retain canopy shelter behavior but never borrow a maple/fir snow mesh. No ground-snow or movement algorithm changed.

Exporter: tools/tree-production/treegen/export-pack.py, executed against the unchanged original tree.blend. Runtime provenance/geometry counts are in native/godot/treegen_pack/manifest.json. First imports must be completed before packaging; preserve generated .import UIDs on repeat exports. Texture UID consistency is checked through packaged seasonal loading, not just an editor preview.

Validation: forest_evaluation_runner.gd independently reconstructs the two boundary rings, checks every occupied cell, all seven species, sparse center, deployment clearance, all seasonal resources and rendered count. It measures 180 uncapped frame intervals after warmup at combat, border and whole-map views, with trees off/on. Screenshots are saved after timing to avoid PNG-write stalls. Measurements are whole-frame intervals (CPU + GPU + scheduling), not isolated GPU timings, and are specific to this RTX 3070 session. UI remains the normal combat UI, paused for environment setup.

Final packaged run (RTX 3070): combat median 33.083 ms / p95 34.631 ms, border 26.840 / 28.071 ms, whole map 55.409 / 57.915 ms; trees-off medians 30.822 / 22.212 / 40.382 ms respectively. Draw calls with trees: 683 / 852 / 2065. Warm setup 4157 ms. This is a stress-test evaluation, not a performance target pass. Final export and executable logs contain no warnings/errors. Packaged forest/three-season checks passed; two encounter transitions balanced workers 2 started / 2 stopped / 0 active. Debug source maple snow test retained 297 inch-tree dose (99 maples x 3 inches), switched both methods, and passed active snowfall. GPU baseline test passed shelter history, 4200-track retention, local refill, water history and clear.

Executable: C:/Users/james/Tools/GodotJS-development/dist-24.42/AdventureParty.exe. Logs: .local/forest-packaged-final-24-42.log, .local/snow-packaged-24-42.log, .local/object-snow-source-24-42.log, .local/snow-baseline-24-42.log. User visual evaluation pending. No repository push.

## DEV-JS-24.43 — dry forest tapering to a clearing

Water exclusion now applies to every row. Each tree requires a dry center and a 0.5-world-unit trunk/root clearance ring (16 samples, water-depth threshold 0.001). The two border rows use a 50% placement chance, dropping inward to 32% (depths 2–4), 12% (5–8), and 1.2% (9+). Deployment clearances remain. All random draws happen before exclusion, preserving species/rotation at retained sites.

The deterministic layout has 439 trees across all seven types. Of 396 border cells, 381 are dry and eligible; 199 are occupied (52.2%). Only two trees occupy the central 271 cells. Border coverage no longer overrides stream exclusion. All original source sites/assets and previous packages remain intact.

The packaged forest gate checks water clearance at every root, absence of trees on excluded wet border cells, roughly half occupied dry border cells, all seven species, deployment clearance and all seasonal resources. An independent Node read of stream.bin confirmed the 381 dry / 15 excluded border split. Imported tree caches were rebuilt from stable source metadata to clear stale texture-UID references; original assets were preserved.

The current evaluation ran fullscreen at 2560x1440, unlike the earlier 1280x720 capture; do not interpret the frame-time difference as a controlled performance regression. Diagnostic images are user://forest-24-43-combat.png, forest-24-43-border.png and forest-24-43-whole-map.png. Final executable is dist-24.43/AdventureParty.exe.

Final packaged placement, water exclusion and seasonal checks passed without warnings/errors; worker lifecycle 1 started / 1 stopped / 0 active. Fullscreen medians: combat 72.523 ms, border 63.865 ms, whole-map 163.086 ms. These are whole-frame timings; the full-map stress case remains expensive. Local commit only; no push.
