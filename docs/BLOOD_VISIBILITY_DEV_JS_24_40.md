# DEV-JS-24.40 — blood visibility and delivery

User reported no blood during gameplay. Prior automated instance-count tests were insufficient; they did not prove visible output. The incomplete 24.39 executable had also not been delivered. We have not established which build was used for that observation.

Changes:
- Larger lit droplets with a 9 by 5 pixel minimum billboard footprint, 48 impact particles and a 0.65–0.90 second lifetime. The directional swing/arrow trajectories remain.
- Two-thirds of the impact particles are submitted synchronously during emit_burst, before the impact event, rather than waiting for the next process callback or a gradual emission ramp. The remainder trail briefly from the wound.
- Cached posed skin bounds move an outgoing spray out of an opaque body envelope. This is a conservative bone-box approximation; no new per-hit skinning pass. Wound attachment and independent airborne trajectories remain.
- No persistent stains, snow/movement changes or changes to the saved combat rules.

Validation separates two purposes:
- blood_render_test deliberately freezes the scene and toggles particles to compare images. It measures red-particle pixels only around projected particles and rejects background variation using a second particles-off control image. These pauses are diagnostic, not gameplay behavior.
- blood_timing_test runs real melee and arrow attacks without pausing, hiding particles or writing screenshots during combat. It asserts 32 particles on the impact event and records the next rendered frame. Development results: 7.98–9.26 ms in four day/night cases.
- combat_blood_test passed wound/bone motion, independent released drops, arrow cone, lifetime and skin-envelope origin checks.

At zoom 12, the pre-change controlled test detected 75–95 daytime blood pixels; the initial revised test detected 147 melee and 363 ranged pixels. Counts are test-specific visibility evidence, not a universal aesthetic acceptance claim. Moonlight remains dark through the scene lighting.

Standalone package tests and artifact information are recorded after export below. Prior builds are preserved; no remote push is authorized.

## Delivered package

Separate dist-24.40/AdventureParty.exe exported successfully, including Workshop assets and external fallback. Package size: 2.478 GiB. The first export reported a headless resource-import teardown leak while importing concurrently present movement-lab assets; a second export completed without warnings/errors. No engine gate was weakened.

Both packaged tests completed with clean stderr and balanced worker shutdown. External log validation confirms four impacts each with 32 particles already submitted and first-render intervals 10.956, 14.38, 14.728, 13.771 ms. Controlled render counts: orc-warrior 12h: 271; orc-warrior 0h: 291; wood-elf-archer 12h: 119; wood-elf-archer 0h: 308. These checks validate nonzero rendered output and onset; they do not guarantee visibility from every camera/occlusion.

Executable/PCK hashes and test values are stored in the package blood-validation.json. Unrelated movement-lab work in the checkout was not edited or staged for this change.
