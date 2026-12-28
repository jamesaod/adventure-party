# Head, hair and beard review

Copy this template into the character’s review folder. Link the [workflow](HEAD_AND_HAIR_WORKFLOW.md) from the copy using its actual location. Record **pass**, **needs work**, **untested** or **not applicable** for each check. Include evidence and any remaining differences.

| Record | Details |
| --- | --- |
| Character, revision, reviewer and current step | |
| Original photos or artwork and available views | |
| Approved master, Scarlett style sheet and James’s corrections | |
| Bald, hair-only and optional beard-only input sets | |
| Body, pose, units, axes, eye line, crown to chin, skull width and depth | |
| Optimized head version used for fitting | |

## Asset measurements

Use [the workflow targets](HEAD_AND_HAIR_WORKFLOW.md#asset-targets). List texture sizes by channel and note any exceptions. Keep the beard budget provisional until tested.

| Part | Source package and triangles | Source maps | Initial scale | Reimported GLB and triangles | Exported maps |
| --- | --- | --- | --- | --- | --- |
| Head | | | | | |
| Hair | | | | | |
| Beard and moustache | | | | | |

## Comparison images

Save a matched before-and-after sheet for every character. Use **first placement on the optimized head at left** and **reimported separate GLBs at right**. Use front, back, left-facing and right-facing rows. Lock pose, framing, lens, lighting and dye between columns. Keep labels off the reconstruction inputs.

Link the comparison, bare head, matte four-view hair and optional matte beard sheets. Include an underside check. Compare each angle directly to James’s closest original view. Identify any inferred details where the source is obscured.

| View | Original reference | Initial mismatch | Local correction | Remaining difference |
| --- | --- | --- | --- | --- |
| Front | | | | |
| Back | | | | |
| Left-facing | | | | |
| Right-facing | | | | |

**Original painting shading record** — Link the original and sample rectangles, sRGB swatches and 10th, 50th and 90th percentile linear luminance for each material. Note inferred views, protected masks, optional markings, dye settings and differences from the source. Attach matched before and after renders, matte hairline and temple checks on both sides, bald and swapped fits, and the gameplay result.

Record shadow, midtone and highlight samples from each approved view separately for hair and beard. Note the color space and exclude skin and background.

## Fit and validation

| Check | Result | Evidence, defects and follow-up |
| --- | --- | --- |
| Optimized bare face, features, UVs and neck boundary | Untested | |
| Forehead, temples, both ear arches, crown, bun and nape | Untested | |
| Beard fit at lips, cheeks, chin, jaw and sideburns with hair on and off | Untested | |
| Matte planes, silhouette, tips and hollow underside | Untested | |
| Self-intersections per mesh and intersections between parts after reduction | Untested | |
| Clean GLB reimport, alignment, materials, counts and repeated intersection tests | Untested | |
| Creator four views, independent part selection, one cross-fit and dyes | Untested | |
| Shared finishes on both bodies and exposed seams | Untested | |
| Walk, jog and combat stance with the changed pieces | Untested | |
| Extra checks triggered by the change, with reason and result | | |

## Combat evidence

Follow the [six-picture comparison](HEAD_AND_HAIR_WORKFLOW.md#six-picture-combat-comparison). Link the final images once per batch. Record the build, outfits, camera settings and active head, hair and beard IDs.

| Capture | Result | Evidence and observations |
| --- | --- | --- |
| Six close-ups in two rows of three, front three-quarter, profile and rear three-quarter | Untested | Sheet link and row identities |
| One uncropped normal-zoom gameplay frame and short movement check | Untested | Frame link, visibility, seams and motion |

Use one row per character. For a single character show opposite sides or a labeled before-and-after correction. Keep the live encounter separate from the creator preview. For [extra checks](HEAD_AND_HAIR_WORKFLOW.md#when-to-expand-testing), mark unrelated cases **not applicable** and missing required evidence **untested**.

Record static fit, creator review and gameplay decisions separately. Include outstanding work and James’s review before changing defaults.
