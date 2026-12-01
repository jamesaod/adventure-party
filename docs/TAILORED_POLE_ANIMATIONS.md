# Tailored male pole animations

Updated 2026-11-23 (America/New_York).

Tailored Animations is the first/default Animation source and uses A-Z ordering. Original Kevin source names/keys and loaded clip IDs remain intact. Display names migrate in loaded drafts, including assignment labels; save the draft to persist. Female clips are unchanged.

- CombatIdlePolearm01 -> M Two Handed Pole Idle
- AttackPolearm01 -> M Two Handed Pole Slash
- AttackPolearm02 -> M Two Handed Pole Slash
- AttackPolearm03 -> M Two Handed Pole Overhead Attack
- Combined clip -> M Two Handed Pole Running

The two Slash animations remain separate. Duplicate names show the original source clip beside the display name in the animation list.

Running uses the hips/root/legs (30 channels) from Kevin Melee M - Shield Forward, Weapon at Shoulder Ready and the idle upper body (135 channels). Rest transforms match exactly. The upper-body idle cycle is fitted to the 0.633333325-second running cycle. The animation is authored on the Kevin male rig and adapted normally when selected on a MOB. It does not replace existing action assignments automatically.

Reproduction: workspace work/tailored-pole/build.mjs, install.cjs, revise-names.cjs. Source mappings and checks are in build-report.json and tailored-entries.json. Validation confirms exact lower tracks, sampled upper-body agreement, 61 finite retargeted poses, and browser import/preview of all five clips. User judges the final motion visually.

New asset and recipes archived with matching SHA-256 at:
C:/Users/james/Proton Drive/james.demacek/My files/Adventure Party Asset Archive/Current Source Assets/tailored-animations/pole-male-1795479146520

Proton cloud synchronization is unverified.

Tailored library curation: only explicitly approved entries carry tailoredLibrary=true. Combined/derived clips are not automatically admitted. Initial curated list consists of the five male pole entries above; older bow and shoulder-running clips remain in Kevin library and On this MOB when loaded.

Naming correction: male AttackPolearm01 is M Two Handed Pole Stab; male AttackPolearm02 remains M Two Handed Pole Slash.

Running head correction: forward-head carrier changes only neck/head rotation channels. Neck compensates for the idle torso orientation; sampled head direction matches the running donor within 0.062 degrees. Entry retains sourceKey and uses retargetVersion 4. Selecting an older loaded version reimports in place, preserving clip ID and assignments. Recipe: work/tailored-pole/fix-head.mjs, head-correction.json.

Forward-head source and validation archived with matching SHA-256 at C:/Users/james/Proton Drive/james.demacek/My files/Adventure Party Asset Archive/Current Source Assets/tailored-animations/pole-forward-head-1795480980101. Proton cloud synchronization unverified.

Curated addition: M One Handed Weapon Ready Running is the final requested display name for Kevin Melee M - Shield Forward, Weapon at Shoulder Ready. Motion/source identity retained; one-handed preview metadata explicit.

## Female equivalents
Eight F-prefixed entries mirror the eight approved male entries. Six female Kevin source clips are display-renamed with unchanged source keys and IDs. F One Handed Weapon Ready Running combines female Run_Forward_RightShoulder with female BowIdle01 left shoulder/arm/forearm/hand rotations at time zero. F Two Handed Pole Running combines female CombatIdlePolearm01 upper body with that female running motion, with neck/head correction to keep the head facing forward. No male motion was relabeled as female.

The loaded-clip naming migration handles both sexes and retains assignments. Female hybrid source carriers are installed in the local library and study library. All eight source clips retargeted successfully across 248 sampled Orc poses; running leg tracks match their female donor exactly. All eight imported and previewed through the real Workshop with no page errors. Male curated entries remain unchanged.

Reproduction: workspace work/tailored-female/build-one.mjs, build-two.mjs, fix-head.mjs, install.cjs. Reports and source mapping are alongside them. Verified SHA-256 archive: C:/Users/james/Proton Drive/james.demacek/My files/Adventure Party Asset Archive/Current Source Assets/tailored-animations/female-set-1795483026112. Proton cloud synchronization unverified.


Bow draw correction (2026-11-24): M Bow Sequence and F Bow Sequence use source-time draw progress across the 0.8-second Load phase. The shared arrow state caps limb morph while the string nock follows the actual right hand; this prevents an out-of-range fitted hand from instantly saturating the bow solver. Release remains immediate. Legacy bow timings use the same 0.8-second ramp, shortened if release occurs sooner. Browser sampling verified both sequences at 0%, 10%, 22.5%, 35%, 47.5%, 72.5%, and full bend. Procedural bow, arrow pickup and animation timeline tests pass. Visual acceptance remains with the user.
