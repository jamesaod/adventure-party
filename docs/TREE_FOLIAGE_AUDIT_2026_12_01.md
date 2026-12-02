# Foliage source audit — 2026-12-01

Scope: American beech compared with the raised-crown white oak, through SpeedTree source, browser exports, and native Godot exports. Read-only production audit; G054 remains unchanged.

## Confirmed findings

- The full-detail AmericanBeech_Green.spm visibly contains dark foliage fans in SpeedTree itself. This is not solely a Godot or reduced-LOD artifact.
- Its main Leaf Mesh generator uses a baked leafy twig cluster, not one leaf. Interval count 2, spread 0, Match parent anchor, Unification None, sky influence 0.25 and alignment 0.392 repeat these clusters at common attachment points. This supports the observed fan-like appearance; no single scalar alone establishes the cause.
- SpeedTree UI confirms this generator uses Local lighting, smooth 0, parent puffiness 0, puffiness 0 and unify 0. Source XML reports LightingStyle=1. The oak generators use LightingStyle=0 (Global), with varied orientation settings and several foliage generators. Lighting style changes normals, not card placement.
- Oak also uses grouped cards and zero spread in some generators. Those settings alone are not errors; the complete cluster design, placement and normal authoring must be compared.
- Browser and Godot export POSITION, NORMAL and TEXCOORD_0 arrays match byte-for-byte across both beech surfaces and all four oak surfaces. Import conversion did not rearrange these cards. This does not establish identical runtime tangent handling or lighting.
- The beech cluster RGB image contains baked shading and color padding. Its separate opacity map excludes the padding; RGB padding must not be diagnosed as a visible artifact.

Machine-readable source hashes, generator settings and export comparison: TREE_FOLIAGE_AUDIT_2026_12_01.json.

## Remaining uncertainty

Godot's lighting, back-face normal handling and missing SpeedTree transmission inputs may amplify darkness. Their individual contribution has not been measured. Full-detail source already has the clumps, so increasing exported polygon count cannot by itself solve the source arrangement.

## Controlled correction sequence

1. Work on a separate beech source copy, preserving trunk, branches, seed, scale and original files.
2. Compare local versus authored global foliage normals independently of placement. Preserve cast shadows; do not mask the issue with emission or unshaded foliage.
3. Refine cluster anchor/orientation and distribution along twigs to remove repeated fan arrangements. Evaluate from the gameplay camera and multiple rotations, not just a frontal authoring view.
4. Export through the existing pipeline, compare appearance and triangle cost, then extend the verified recipe to seasonal siblings. Do not blindly copy oak values across species.

References: https://docs.unity.com/en-us/speedtree-modeler/10/lighting-leaves-and-fronds and https://docs.unity.com/en-us/speedtree-modeler/10/leaf-mesh-generator-properties .

## Isolated foliage revision R01 — December 1, 2026

Native working copy: `tools/tree-production/american-beech/AmericanBeech_Green_FoliageRevision01.spm`. Original preserved. Export staging: `.local/beech-foliage-r01`. Godot specimen: `native/godot/foliage_review/candidate.gltf`; comparison runner `compare.gd`. Not connected to production outdoor scene; G054 remains unchanged.

Changes tested in SpeedTree: main leaf generator global lighting, medium puff normal shaping 0.5, global unification, interval spread 0.5. Frequency, count, source scale and wood retained. Full-detail triangle count 82,046 -> 81,886. Runtime comparison preserves existing 12,188 wood triangles byte-for-byte and uses revised LOD2 leaves: 10,758 vs previous 10,794 (total 22,946 vs 22,982). No claimed performance gain from that small count difference.

Godot GPU comparison executed successfully on RTX 3070 / Forward Mobile. Same light, camera, shader and scale on both specimens. Existing production beech textures retained for final comparison. Candidate conversion removes obsolete browser radial-exposure COLOR_0 accessor, which the current foliage shader does not use. Initial malformed candidate import was corrected; do not reuse that intermediate file.

Visual acceptance FAILED: candidate foliage is excessively speckled compared with baseline. Global orientation/normal changes are not sufficient to accept this revision. Do not roll it into production or propagate it to Fall/Winter. Investigate card overlap/orientation and LOD export before further integration. Prior commentary describing a texture-layout mismatch was an initial hypothesis, not established cause; switching texture files did not eliminate the artifact. Final comparison saved at `.local/beech-foliage-r01/comparison.png`.

Next source pass should isolate spread, unification, and normal shaping independently, and inspect the full-detail export against LOD2. User references call for lateral sprays with visible twig spacing, rather than radial clumps. Preserve seasonal skeleton and physical scale.

## Foliage revision R02 — December 1, 2026

User direction: foliage spaced along twigs/branches, broad leaf surfaces predominantly upward with natural tilt. Saved native source `AmericanBeech_Green_FoliageRevision02.spm` beside dependencies. Retained R01 interval spread 0.5/global unification and tested Sky influence 0.85, then moderated to 0.65 to avoid excessively flat layers. Original wood, seed and scale retained. This orients existing baked twig sprays; it does not rebuild individual leaves within those textures.

**Correction to R01 diagnosis:** excessive Godot speckling was caused by the isolated texture copies having `mipmaps/generate=false`, while production imports have it enabled. Disabling normal maps/shadows did not remove it. Referencing the production imported textures directly removed the speckling. The prior texture-layout hypothesis was not established. No production shader changes were required.

Reproducible conversion: `tools/tree-production/american-beech/build-foliage-review.cjs`, run from repository root after Games OBJ export into `.local/beech-foliage-r02`. Output `native/godot/foliage_review/revision02-verified.gltf`, with existing production wood and shared imported textures. Original production assets unchanged. Full detail remains 81,886 triangles; runtime candidate 12,188 wood + 10,758 foliage = 22,946. Geometry orientation check: area-weighted absolute vertical component of face normals rises from 0.629 (R01) to 0.881 (R02); this measures surface inclination, not one-sided front-face direction. Hashes and measurements: `.local/beech-foliage-r02/verification.json`.

Validation: clean verified Godot import; GPU side-by-side comparison with matching materials, lighting, scale and MSAA; production battlefield isolated replacement at original transform, three camera angles, then setup cleanup. `BEECH_BATTLEFIELD_PASS`. Captures in `.local/beech-foliage-r02`. Speckling absent; foliage reads as layered sprays rather than radial fans. User visual approval remains pending. Review runners are `native/godot/foliage_review/compare.gd` and `battlefield.gd`. G054 production forest remains unchanged, no seasonal rollout, no push/publication. No frame-time gain claimed.

## Clearance03: large-tree minimum clearance

User established a 10-foot ground-to-lowest-branch rule. Separate source AmericanBeech_Green_Clearance03.spm preserves R02. Branch 1 Generation > Boundaries > First raised from 0.36 to 0.84; Last remains 0.90. Seed, trunk, roots, leaf orientation/materials and game scale retained. This redistributes the crown upward; it is not a uniform tree resize.

Full export lowest woody component: Z=7.306 source metres, 10.1894 gameplay feet. LOD1 wood minimum: Z=7.76275, 10.8264 gameplay feet. Conversion: source * 43.38933076913966 * (0.18*240/210/64*1.5), with 1.5 game units per 10-foot hex. One trunk and known basal root components excluded; all remaining woody components checked including drooping tips. Full: 1318 branch components; LOD1: 340. Runtime 11438 wood + 9816 foliage = 21254 triangles. This measurement is static, not a wind-motion guarantee.

Reproduce: export all OBJ LODs as .local/beech-clearance-r03/beech-final.obj using the documented metre/Z-up export; run tools/tree-production/american-beech/build-clearance-review.cjs. Godot clearance_battlefield.gd passed three angles at production placement/scale and production shared textures, with no errors. Local summer beech source asset updated for normal rebuild; Fall/Winter source revisions remain pending and must inherit the clearance skeleton when authored. Other species unchanged. Previous glTF preserved under .local/beech-clearance-r03/before-integration; previous binary retained.

Clearance03 SHA256: source 8ab6fceaeaf89894b52e315b0b634ec107a8bda373cc9d3db505725b8252d321; runtime binary ecedd6d1089b88d9e2a2f994f5e54d8c90c4a52a88b4cee5e272e30b11cb6350. Normal outdoor exporter regenerated the updated beech successfully; existing user game process was left running.
