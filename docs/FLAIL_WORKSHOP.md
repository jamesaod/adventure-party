# Flail Workshop bakes

The Equipment preview contains a collapsed Flail animations section. Bow attack sequence is also collapsed by default.

1. Load the MOB, equip a main-hand flail, and finish its grip fit.
2. Assign idle, movement, one-handed attack, hit and death clips. Rows include resolved fallbacks, labeled explicitly.
3. Open the flail simulator lab to tune chain length and head weight. Return and click Use lab settings.
4. Auto-generate flail animations, then select each row to preview the recorded weapon motion alongside the character.
5. Save the draft or export the Workshop ZIP to retain flailPhysics records.

Grip, size, body height/orientation, clip data, assigned timing/speed and physics settings contribute to the bake signature. Changes mark records Needs rebake. Selecting another animation restores the ordinary weapon preview. Bakes use the currently fitted hand socket and source character animation on a cloned model.

This is a preview bake implementation. Combat playback does not consume these records yet. Body/ground collisions, death settling and robust transition blending remain unfinished; baked means generated, not visually approved. Loop tails receive a short assisted blend. Head mass changes drag response, not gravitational acceleration. The simulator's Kevin-body grip is separate from the MOB-specific grip; only length and mass transfer through Use lab settings.

Validation: deterministic finite chain-constrained bake regression; browser checks for collapsed bow section, generated records, selected-row playback, stale settings, weapon restoration and shared mass control. User visual review is still required.

Default approved 2026-11-22: chain length 0.5 m; Kevin One-handed attack 4 (right), Attack1H04_R. Existing saved custom tuning and MOB assignments remain unchanged. This is the default lab attack; MOBs still use their assigned character-compatible clips.

The catalog entry is now 1.0 Flail (stable ID flail), assembled from the supplied handle and head. Workshop combat units prepare chain bakes from their actual fitted rig during loading and replay them without per-frame physics. The dedicated orc-flail-demo.html uses the production combat renderer, a temporary orc loadout, Kevin attack 4 retargeted with the existing adapter, and 0.5 m chain length. Existing orc definitions are unchanged. This does not yet consume saved Workshop bake records; combat regenerates from its calibrated rig. Body/ground collisions remain unfinished.

Workshop flail selection now automatically imports and assigns Kevin Attack1H04_R for one-handed swing and shield attacks. Previous assignments are restored on switching away unless manually changed. Save the draft to retain the new assignment.

Jog handle drift fix: Workshop playback uses the live fitted hand socket for the rigid handle, after grounding and hand constraints. Only baked tip-to-head displacement is replayed, rebased onto the live tip. Bake signature version 2 invalidates old absolute-handle previews and includes corrected socket scale in generated endpoints.

2026-11-22 collision/activation correction (supersedes the unfinished body/ground notes above): Auto-generate now activates the selected clip's bake, or the first available row, immediately. Signature version 4 invalidates older records. Body capsules are enlarged from skinned vertices, associated through dominant-weight bone ancestry, including modeled clothing/armor; hands, feet and shoulder spans also have bounds. Fitting happens once per rig/height, not per render frame. Animated bone endpoints update during baking and playback. The head is projected outside body/ground bounds again after interpolation and live socket rebasing in Workshop and combat. Workshop clearance uses the displayed head scale.

These are conservative fitted capsules, not triangle-accurate collision, and separate rigid equipment such as shields is not included. Chain links do not collide independently. Death settling/transitions still need visual review. Save draft before refreshing Workshop, restore it, then Auto-generate to replace stale bakes. Switching to an unrelated animation still restores the ordinary unbaked weapon.

Validation: scripts/test-flail-contact.mjs (wide skinned torso, animated bounds, coordinate conversion, separation and recovery); scripts/test-flail-bake.mjs (18 deterministic bakes); scripts/test-workshop-weapon-scale.mjs. Isolated local Workshop checks generated six assigned/fallback rows and activated playback; 61 sampled frames each of Orc Run01_Forward and Run_Forward_RightShoulder were finite, clear of fitted bounds, with the 0.5 m chain limit maintained. User visual acceptance remains pending.

Follow-up: signature 5 / skin3 fixes the floating-head regression. Before fitting skinned collision bounds, update ancestor transforms and call root.updateMatrixWorld(true), which invokes SkinnedMesh's bindMatrixInverse refresh. updateWorldMatrix alone bypassed that refresh on cloned/reparented meshes, inflating some Orc bake radii beyond 1.5 m. The prior browser clearance check failed to catch this: a head outside an oversized collider still passed clearance. Regression now compares fitted sizes before/after reparenting; browser checks also bound bake radii and actual baked chain length. Shoulder-carry run now keeps the head 0.42–0.495 m below the tip over the sampled loop with a 0.5 m chain. Version 4 bakes require regeneration. Visual acceptance remains with the user.

Linked chain: js/flail-chain.mjs creates ten alternating oval links as one indexed mesh (480 vertices, 960 triangles, one material/draw per chain). Workshop bake preview, simulator lab and the shared equipped/combat flail visual use it. Existing endpoint transforms stretch and orient it; no per-link objects, physics, collision or bake changes. Existing saved bakes remain valid. The mesh stays straight under slack and shortens with endpoint distance. Browser run regression still passes with the linked mesh.

Loop continuity (2026-11-22): Workshop and combat use flail-loop.mjs. Simulate three cycles, resample the final cycle at an exact duration, then use a handle-relative Hermite correction for endpoint position and velocity. Reproject ground/body contacts after blending. Workshop signature version 6 requires older bakes to be regenerated. Non-looping attack/hit records recover toward the constrained hanging offset over up to 0.3 seconds. Runtime contact projection remains authoritative; discontinuous character poses or abrupt contact changes can still affect motion. Tests: scripts/test-flail-loop.mjs, test-flail-contact.mjs, test-flail-bake.mjs. Visual QA remains with the user.
