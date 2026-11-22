# Humanoid rig pipeline

Adventure Party treats a humanoid model's authoring bone names as import data, not as runtime API names.

## Semantic rig roles

The Studio rig adapter maps common skeleton conventions onto stable roles such as:

- `hips`, `spine`, `chest`, `upperChest`, `neck`, `head`
- `leftShoulder`, `leftUpperArm`, `leftForeArm`, `leftHand`
- `rightShoulder`, `rightUpperArm`, `rightForeArm`, `rightHand`
- upper/lower legs and feet on both sides
- index, middle, ring, pinky and thumb chains on both hands

The first-pass alias set recognizes Mixamo, common Blender/Rigify naming, Unreal-style side suffixes, Bip01/Biped names, and simple generic names. Renderer, equipment, IK and animation code should request semantic roles instead of checking one model's raw bone names.

## New humanoid workflow

1. Load a GLB, glTF or FBX model in **3d studio**.
2. Studio analyzes the skeleton automatically. The Model summary reports the detected rig family and mapped core-role count.
3. Correct model orientation and calibrate physical size in T-Pose.
4. Use **Load animation FBX** to add a humanoid animation. The retargeter maps source and target bones through semantic roles, derives each rig's anatomical right/up/forward basis, converts source bind-pose rotation deltas into the target basis, then applies them to the target bind pose. This allows +Z-forward and -Z-forward humanoids to share the same animation family without mirroring the limbs.
5. Equip a weapon or shield. Equipment sockets resolve `rightHand` and `leftHand` through the same rig adapter.
6. For two-handed equipment, the solver resolves the left shoulder, upper arm, forearm, hand, torso and finger chains through semantic roles.
7. Tune model-specific grip/socket offsets only when anatomy or authored pivots require an artistic correction.
8. Capture Ready, Attack and Prone poses and test them in combat.
9. Once approved, preserve the model and any model-specific corrections as catalog/profile data rather than adding renderer-specific code.

## Orc acceptance asset

The first non-Carl acceptance model supplied for this pipeline is **Male Orc Fighter 3D Model.glb**.

Observed source facts:

- SHA-256: `a0b63e9ae67c47779baf9e254660918c073ab1684237f528c43bb9f7e9f9c688`
- one skin
- 65 joints
- complete Mixamo-style body hierarchy
- five complete finger chains per hand
- no embedded animation clips in the uploaded GLB
- repository path: `assets/models/orcs/male-orc-fighter/male-orc-fighter.glb`
- Studio library ID: `male-orc-fighter`

The rig maps all 20 current core humanoid roles and therefore qualifies for equipment attachment and retargeting experiments. The exact uploaded GLB is repository-backed and selectable as **Male Orc Fighter** from the Studio Model Library. Its source contains no embedded clips and, importantly, its skin bind stance has lowered arms rather than the true T-pose used by Carl and the UAL2 donor. Automatic runtime retargeting produced torso-clipping arm poses, so the raw Orc is kept animationless. A separate **Male Orc Fighter — UAL2 One-Handed Proof** is generated offline with the proven Carl bake, using Carl's T-pose bind rotations as a same-exporter reference while preserving the Orc's own model data.

## Orc skin-weight QA (Candidate Rev 104)

Visual QA of the baked one-handed sword animation identified thigh/skirt geometry
following a hand during the attack. The uploaded Orc source itself has **544 vertices**
with both arm and leg influences of at least 5%; one upper-thigh vertex is 70% leg
and 29% left pinky. The source GLB and the Carl-method baked proof remain unchanged.

The Studio catalog now opts both Orc entries into `skinWeightRepair:
"cross-limb-components-v1"`. After GLTF loading, before framing and equipment
setup, `js/studio-skinning.mjs` uses triangle connectivity and dominant anatomical
bone families to remove cross-limb weights from affected disconnected mesh pieces.
It renormalizes retained weights and updates the GPU skin-weight attribute. No
bone hierarchy, animation, inverse bind matrix, material, or equipment socket is
changed. Carl and other models do not opt into the repair.

The exact uploaded Orc has 7,008 vertices; this profile corrects **750 vertices**
in 53 disconnected surfaces and reduces the mixed arm/leg count from 544 to zero.
Use `node scripts/test-orc-skinning.mjs` to verify the repair against the actual
source GLB and `node scripts/audit-orc-skin-weights.mjs` for detailed diagnostics.
The Studio's read-only `adventureParty3DStudio.snapshot().skinRepair` exposes
the applied correction count during QA. The original source SHA-256 is protected
by regression tests.

**Visual acceptance remains necessary:** in the Model Library choose
**Male Orc Fighter — UAL2 One-Handed Proof**, equip sword and shield, and scrub
`UAL2_Sword_Regular_A` across all frames. Inspect both upper legs, skirt,
shoulders, hands, and equipment sockets. This fix removes anatomically impossible
arm/leg skin influences but does not claim to repair other model-weight errors
or guarantee every future character model is clean.

## Current limitations

This is a first pass, not a promise that every humanoid rig will be zero-touch.

- Animation retargeting currently bakes quaternion/rotation tracks. Root-motion and arbitrary bone translation tracks are intentionally not transferred.
- A skeleton with unusual names that do not match the alias catalog may need a saved model-specific mapping profile.
- Weapon and shield attachment bones can be found generically, but unusual hand anatomy or asset pivots may still need a small model-specific socket correction.
- The two-handed solver requires recognizable shoulder/upper-arm/forearm/hand chains. Finger wrapping requires recognizable finger chains.
- Repository-backed runtime animation families still exist as an experimental path, but a compatible semantic skeleton is not sufficient by itself: the donor and target reference poses must also be compatible. The raw Orc demonstrated this failure because its bind stance is not the donor T-pose.
- The current production-style proof path is an offline bake: exact UAL donor + untouched target + known-good same-exporter T-pose reference + preservation tests. **Load animation FBX** remains available for ad hoc experiments.

The target architecture is **model + semantic rig profile + generic animation family + equipment profile**, with model-specific corrections stored as data.

## Orc Warrior finger repair and acceptance gate (21 November 2026)

The new spiked-cap Orc Warrior initially failed: nearest-finger weights made a
1.76 mm palm edge stretch to 35.87 mm in idle (20.37x), and repositioned finger
joints retained incorrect motion curl. Joint-coordinate agreement and finite
whole-body bounds did not establish quality. Earlier v2 completion claims are
superseded.

The repair uses topology-connected continuous palm/finger weights, then fresh
CC5 Humanoid characterization from the fitted neutral skeleton with a mapping-only
profile. Do not reuse stale T-pose rotations after fitting. A small native grip
export must pass before exporting the full animation library. When temporarily
prefixing bones to avoid CC5 preset auto-detection, strip that prefix from every
animation channel as well as bones and weight groups during packaging.

Inspect BOTH hands from palm and dorsal views in neutral, relaxed idle and grip;
reject spikes, inverted webbing and wrong-direction curl. Inspect the final GLB,
not only the native master: four-influence truncation introduced an additional
small bow-pose discontinuity here, repaired by a common four-weight blend on the
affected edge and its UV duplicates. That correction is model-specific.

The final validator checks local hand-edge stretch at 61 samples of each of 35
clips (2,135 poses), plus bindings, finite geometry, textures and neutral size.
This mesh's regression limit is 3x for edges over 0.1 mm in its hand region;
maximum observed 2.98x. Numerical checks complement visual inspection; they do
not prove anatomical quality or every-frame/equipment contact correctness.

Reproduction and evidence:
`C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/work/orc-warrior-v2/RIGGING-NOTES.txt`
Native master: `Orc-Warrior-v2-Repaired.ccProject` in that folder.
Build, normalization, four-weight correction, validation and packaging scripts:
`C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/work/v3/`.

Installed locally through the standard importer; all 30 authored clip identities,
timings and other settings preserved; live verification passed. Asset SHA-256:
`7f70d6497667bfa6d340774599af5124fb93a04a87407f53583366d873c3950c`.
Backup: `.local/workshop-imports/2026-11-21T19-51-18.199Z-orc-warrior-67e98c1c`.
No push/deploy. Gameplay and weapon-contact QA remain with the user.


## Efficient rigging and import process (21 November 2026)

Treat routine import, new rig authoring, and failed-rig repair as distinct tasks.
A ready, validated asset uses the standard importer directly. A new mesh first
needs anatomy/bind/weight checks. Do not repeat an entire authoring investigation
for a routine replacement, or describe repair time as ordinary import cost.

1. Read the existing recipe and locate the latest verified native master,
   scripts, mapping profile and validation evidence before experimenting.
2. Preflight the actual mesh: neutral A/T pose, separated limbs/fingers, thumb
   direction, usable joint topology, proportions and garment intersections.
   Assess risk from anatomy and mesh quality, not the creature's race label.
3. Prefer supported APIs/CLI/scripts for repeatable operations: weight audits,
   conversion, channel-name normalization, packaging, validation and import.
   Use native UI only where needed. Reuse verified export settings and motion
   lists. During UI work follow the applicable computer-use observation rules;
   reduce unnecessary actions rather than skipping required visual inspection.
   Target modal dialogs by their own window when parent-window activation fails.
4. Validate a small diagnostic export FIRST: neutral, relaxed idle and closed
   grip, both hands/palm/dorsal views. Fix weights and characterization here.
   Do not run full animation exports while that gate fails.
5. Save/reopen the accepted native master, then export the full motion library
   once. Re-export only when a source change or demonstrated failure requires it.
6. Run the established packaging scripts and focused final-GLB deformation
   checks, including the runtime influence limit. Inspect relevant closeups.
   Numeric tests cannot replace visual assessment of curl, webbing and spikes.
7. Use scripts/import-workshop-mob.mjs with the existing stable ID and live URL.
   Once its checks pass, do not run unrelated broad engine suites for a
   content-only import. Preserve authored settings and backups; keep local.
8. Record the accepted recipe, source/master/output paths, failures to avoid,
   precise validation results and remaining gameplay QA. Record major stage
   timings when practical so subsequent bottlenecks are measurable. Do not
   invent expected completion times or treat unmeasured cost savings as proven.

When a test fails, isolate its cause and use the smallest discriminating check.
Avoid repeated full rebuilds, screenshot polling without an expected change,
large diagnostic dumps, and changing several rigging variables at once. Reuse
existing working scripts before creating another implementation. Gate asset
installation on the actual final artifact, not a successful intermediate.

### Stylized humanoids and expected effort

Working hypothesis: an orc with exaggerated hands, short/thick digits, unusual
thumb angle, broad shoulders or a hunched stance may require more fitting than
a conventionally proportioned human or elf. This is anatomical deviation from
the rig/motion reference, not an inherent limitation of the category 'orc'.
A clean humanoid orc can be easier than a poorly posed or poorly modeled human.
Pointed ears alone do not change the limb/hand rig. Facial rigging is separate.

Reallusion recommends A/T poses and permits manual body/finger-guide correction:
https://manual.reallusion.com/Character-Creator-4/Content/ENU/4.2/09-AccuRIG/Quick-Guide-Using-AccuRIG.htm
Thumb direction and joint placement are explicit hand-rigging concerns:
https://manual.reallusion.com/ActorCore-AccuRIG-1/Content/ENU/1.1/07-Hand-Rig/Setting-and-Mirroring-Joints.htm
These sources support anatomy/pose preflight; they do not establish a measured
orc-versus-human difficulty ranking. In this Orc Warrior incident, demonstrated
causes were our weight assignment, characterization reference and export weight
reduction. Do not excuse those implementation/acceptance failures as species
complexity or assume every future orc requires the same model-specific repair.

