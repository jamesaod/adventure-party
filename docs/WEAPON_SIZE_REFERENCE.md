# 1.0 weapon sizing — 2026-11-23

User chart has one-foot horizontal intervals. Approximate silhouette measurements, rounded to whole inches: axe 28 in, winged spear 78 in, longbow 72 in. The axe measurement supersedes the earlier 30-inch request. Voulge-guisarme is absent from this chart and retains its provisional 84-inch target. Flail is excluded and unchanged.

The Meshy GLBs have unit-height geometry. Their nativeScale must be inches * 0.0254 for the physical Workshop/combat mounting path. The inherited length / 77.8 formula understated the actual physical length. Fixed only these four 1.0 models. No mesh, texture, statistics, saved grip, or animation edits. Existing saved size percentages remain multipliers on the corrected baseline; reset size to 100% to examine the reference size.

Reference image and checksum: assets/source-equipment/weapon-size-reference/. Preserve in Proton source archive. Original asset exports remain unchanged.

## Kevin reference inspection

Human Melee Animations.zip contains Models/Weapons/Human_Polearm.fbx and male/female Combat/Polearm animations. Inspected the original polearm and male CombatIdlePolearm01 in Blender. Polearm has an authored origin at (0,0,0), bounds Z -0.323317 to 2.045083 m. The animation contains B-handProp.R and B-handProp.L in addition to wrist bones. At frame 1 their world positions were (-0.343287,-0.350567,0.893154) and (-0.012000,-0.514836,1.100410) metres (Blender coordinates). These are reference evidence, NOT transferable absolute offsets for other rigs.

Next grip calibration should reconstruct the reference prop attachment from its authored origin and handProp transform, align the new shaft to that reference, then sample idle and attack clips to verify both palm contacts. Retargeted anatomy may require support-hand IK; static placement alone is not sufficient. Spear remains on its current one-handed profile for now; this sizing change does not silently reassign combat animations. No claim of completed two-handed grip calibration.

## Validation

scripts/test-weapon-physical-lengths.mjs loads actual reduced GLBs and checks rest-geometry tip-to-base lengths through createWeaponAttachment for centimetre/metre/large-unit rigs and Workshop/combat world scales. It reads base positions rather than the conservative morph-inclusive bounding box. All four pass. Item catalog and procedural bow-string tests pass. User visual QA remains pending.

## Follow-up
The experimental alignment pass is now implemented; see REFERENCE_WEAPON_ALIGNMENT.md for scope, rollback and known motion limitations.
