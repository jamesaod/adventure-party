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
