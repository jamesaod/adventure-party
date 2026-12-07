# Native lower-body turning

In-place combat facing changes use regular Kevin Turn01_Left/Right clips,
retargeted during preparation for the current Orc and female Elf skeletons.
Only thigh, calf, foot, and toe local rotations are blended. Pelvis, root,
spine, arms, equipment, action clocks and attack release timing are preserved.
The normal action remains active; the layer never changes its animation.

The existing smooth facing tween drives the overlay and its blend-in/out.
Walking and death cancel it; generation tokens reject old callbacks.
Turns under six degrees only change facing. Missing model-specific data uses
the universal biped adapter below. Prepared assets are cached by source model hash. Preparation
hashes model packages, source models, donor clips and retarget code.
There is no retargeting or file loading per frame.

Validation: --turn-legs-test exercises both skeletons and directions, all
non-movement/death action assignments, upper-body global transforms,
equipment mounts, root/action clock preservation, restoration and interruption,
and the real combat facing tween. The generic layer can coexist with casting
poses; this change does not add a spellcasting combat command.

To disable, use the existing tween_property fallback in
hex_battlefield.start_turn. Original source animations are unmodified.

## Universal biped support

Turn support is rig-based, with no species, size or unit-ID restriction. Prepared
clips remain preferred. Other bipeds use the shared donor motion mapped by leg
roles and conjugated through source/target rest frames, cached per skeleton.
The adapter recognizes existing humanoid naming conventions; custom rigs may
provide definition.bipedBones (semantic role to bone name). Both complete
thigh/calf/foot chains are required; toes are optional. Uncharacterized or
ambiguous rigs safely retain smooth facing instead of animating wrong bones.
This is shared animation retargeting, not procedural replacement foot motion.

Native verification covers every catalog unit plus direct loading of the actual
hill-giant GLB through --turn-rig-source=<absolute GLB path>. The giant test
checks both directions, upper-body isolation and pose restoration. It does not
add giants to the currently restricted native combat roster. User visual QA
remains needed for foot placement and the feel of each creature's turn.
