# Tree scale verification — 1 December 2026

## Result

All six green broadleaf specimens used by the current Godot outdoor map were opened in SpeedTree Modeler 10.2.0 and freshly exported to isolated local audit staging. No source SPM or production asset was overwritten. The rejected 1.35 enlargement remains removed.

**The substantial discrepancy is unit-to-map calibration, not lost tree scale in the Godot importer.** Tree POSITION bytes are identical between each browser asset and its native generated copy. Actual Godot-loaded mesh bounds agree within floating-point precision. Trees retain the browser conversion `0.18 * (240 / 210) / 64` per hex width, multiplied by native hex spacing 1.5.

Actor.setup instead uses authored `metadata.height` directly as native world height. Browser `repository-mob-frame.mjs` calibrates that same authored height against 3.048 per hex width. Thus native actors are **3.048 / 1.5 = 2.032 times taller per hex**. Archer: 1.233333 hex widths in Godot versus 0.606955 in the browser. Orc: 1.2192 versus 0.600000. No extra actor-parent scale is applied in hex_battlefield.gd.

This explains much of the apparent tree shrinkage beside units. Enlarging all trees would conceal inconsistent calibration. A subsequent correction should centralize authored-asset-to-hex conversion and audit vertical terrain/water/contact dimensions together, retaining authored movement/depth ratios separately from render coordinates. Do not shrink actor metadata used by wading rules indiscriminately. This audit does not change gameplay or presentation sizes.

## Measurements

Heights below include buried root bounds, not only visible trunk/crown above terrain. Source export measurements are authoring units only; map authority remains hex (x,y).

| Specimen | Fresh SpeedTree highest-detail height | Fresh LOD2 height | Current runtime equivalent source height | Current native height / hex width |
| --- | ---: | ---: | ---: | ---: |
| Raised-crown oak | 27.24303 | 27.21533 | 27.24303 | 3.79947 |
| Sugar maple | 20.432158 | 20.805757 | 20.742058 | 2.89281 |
| Tall maple | 21.806558 | 22.119720 | 22.155258 | 3.08990 |
| Broad maple | 21.804791 | 22.146460 | 21.953160 | 3.06171 |
| American beech | 18.639544 | 19.028840 | 19.028540 | 2.65383 |
| Sweet birch | 12.532457 | 12.916520 | 12.916520 | 1.80141 |

Export settings: Games OBJ, all LODs, source Foot converted to Meter, additional scale 1, no swaps/flips. Geometry conversion into runtime is (x,z,-y) times 43.38933076913966, with oak ground datum accounted for by its original converter. Production maple/beech/birch combine LOD1 wood with LOD2 foliage; oak retains its separate recipe. LOD foliage expansion explains why highest-detail bounds alone cannot be compared directly with production.

The fresh maple foliage bounds do not exactly reproduce the old exports: source-equivalent total-height differences versus fresh LOD2 are approximately -0.31%, +0.16%, and -0.87% for original/tall/broad. Beech differs by 0.0003 authoring units; birch matches. These small source regeneration differences are recorded, not silently treated as exact parity or used to replace production assets. They cannot explain the 2.032 actor mismatch. Production browser/native vertex parity is exact for all six.

## Source files inspected

- tools/tree-production/white-oak/sources/WhiteOak_RaisedCrown.spm
- tools/tree-production/sugar-maple/sources/SugarMaple_Green.spm
- tools/tree-production/sugar-maple/variants/SugarMaple_Tall_Green.spm
- tools/tree-production/sugar-maple/variants/SugarMaple_Broad_Green.spm
- tools/tree-production/american-beech/AmericanBeech_Green.spm
- tools/tree-production/sweet-birch/SweetBirch_Green.spm

Oak and maple archived source copies have unresolved material references in the editor; beech and birch displayed their foliage. Geometry was available for measurement. This was a dimension audit, not material/lighting approval. Seasonal siblings, retired firs, fallen logs and clubs were not newly exported in this pass.

## Verification and reproduction

Local evidence and scripts: .local/tree-scale-audit/ (outside OneDrive). compare.mjs measures fresh OBJ bounds; hash-check.mjs hashes actual POSITION bytes across browser/native assets; import-check.gd measures actual Godot imported MeshInstance3D bounds. bounds.json contains all per-LOD min/max/size measurements. Fresh audit textures are not production replacements.

Run `node .local/tree-scale-audit/compare.mjs` and `node .local/tree-scale-audit/hash-check.mjs`. Run Godot headless with `--path native/godot --script <absolute repo>/.local/tree-scale-audit/import-check.gd`. The six position comparisons passed; native bounds passed within floating-point precision; unit comparisons exposed the 2.032 discrepancy. No gameplay code changed, so no broad gameplay regression suite was rerun.

## Seasonal scale contract — 1 December 2026

User requirement: when implementing fall and winter trees, preserve the verified proportions of each corresponding summer specimen. Use one shared source-to-hex conversion, specimen transform and ground datum across summer/fall/winter. Never normalize a seasonal model to its own bounding-box height or crown width: leaf loss and LOD card expansion naturally change those bounds without changing the tree's physical size. Preserve trunk/root placement and major-branch proportions through season switches, including any authored specimen-specific transform.

Before enabling seasonal models, compare matching trunk/root and major-branch landmarks against summer, verify the imported transforms and ground datum, and test switching seasons at a fixed camera with a correctly calibrated unit beside the tree. Foliage bounds alone are not an acceptance check. Apply the same eventual shared calibration correction to every season; do not introduce per-season enlargement factors. The actor-to-hex discrepancy found in this audit is still pending correction; this requirement does not imply it has already been fixed.

## Follow-up: G031

The previously pending actor calibration correction is now implemented using render_scale.gd. Native model heights use 1.5 / 3.048; matching outdoor vertical presentation and water contacts follow the conversion without changing gameplay depth ratios. Trees are not enlarged. Seasonal variants must continue sharing the verified tree conversion. See native/godot/README.md for checks and the held F1 grid.
