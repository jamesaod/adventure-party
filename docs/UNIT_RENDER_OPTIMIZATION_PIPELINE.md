# Unit attachment outline batching and the creation pipeline

## Current scope — R238C502

Production Wood Elf Archer and Orc Warrior are enabled (`outlineAttachmentPilot` on their runtime assets), following their separate R238C501/R238C502 checks. This optimization changes only their hidden-unit silhouette submissions. Body materials, shadows, animations, combat rules and imported source files are unchanged. Set `adventurePartyOutlineAttachmentPilot=false` for the original path.

## Authoring: no new bake or manual merge

Continue creating separate body, weapons, strings, shields and accessories. Preserve the authored rig, attachment hierarchy, materials and independent clips. Do not merge equipment into the body mesh solely for this optimization: equipment must remain independently animated, replaceable and hideable. No re-export or reimport is required for existing units. No Blender/CC/SpeedTree/Meshy workflow changes are required.

## Runtime preparation

The renderer builds a position/index/attachment-ID buffer on the first needed silhouette draw, not in the authoring pipeline or mandatory battle setup. Each draw supplies the current attachment model-view matrices from the borrowed unit pose. Immutable geometry may be reused across appearances/actors that reference the same runtime root, but current matrices are supplied synchronously for each actor; no animation clock or skeleton state is shared.

Only visible rigid triangle meshes with a single visible material and suitable position storage qualify. Skinned, instanced, morphing, array-material and explicitly dynamic-position meshes retain their existing draws. Changed position versions trigger a conservative fallback and exclusion from batching; they are never recopied every frame. Geometry replacement, membership, visibility, draw-range and index-version changes invalidate the combined layout. Lines/points/sprites keep the original path. The cache is limited to eight appearance roots and 2 MiB of combined buffer payload per renderer and clears on scene change, context loss and disposal. Source geometry is borrowed and never disposed by the batcher.

Runtime procedural deformation code must continue the normal Three.js contract: mark edited BufferAttributes `needsUpdate` or replace the attribute. This is not a new artist task. Newly introduced unmarked in-place mutations would break ordinary GPU updates as well and require fixing the runtime producer.

## Adding production unit types

Do not enable batching automatically just because a unit has a humanoid rig. Opt in a type only after checks cover independent actors and its actual moving/firing/death/attachment behaviors, visibility/equipment changes, cache lifetime and bounded memory. Compare original and optimized silhouette pixels, and body pixels after restoring borrowed materials. Measure complete outline CPU costs, initialization cost and dynamic fallbacks, not just draw counts. Keep the original path whenever parity or benefit fails.

Possible future importer diagnostics can report rigid/skinned/dynamic mesh counts and expected batch eligibility, but no new import schema or automated asset rewrite is needed for this pilot. Current checks are renderer tests and per-type production validation.
