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
