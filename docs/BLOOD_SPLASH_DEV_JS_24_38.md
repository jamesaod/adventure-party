# Directional blood prototype — DEV-JS-24.38

User requested directional splash plus droplets, wound-following emission during falls, and daylight/moonlight checks at normal combat zoom. Persistent stains are deferred.

Implementation: a dedicated lit billboard shader animates a procedural liquid fan with stretching fingers and breakup over 0.36 seconds. This first prototype uses code-generated shapes rather than a finished artist-authored flipbook atlas. Elongated droplets align with projected travel. Both remain depth tested and non-emissive; surface roughness/specular provide limited wet response. Blood shares one bounded MultiMesh batch (896 slots; at most 16 bursts).

Store the actual hit wound in the actor's local/bone space. Death emission reuses that wound and follows its posed transform; delayed drops capture the wound position at release. Airborne drops then follow their own world trajectory instead of translating with the corpse. Existing arrow cone remains ten degrees. No persistent stains or ground writes.

Validation:
- Original blood test passes impact origin, ten-degree cone, bone fall, translation, visibility and expiry.
- Added assertions verify already-released drops stay independent, delayed drops use the moved wound, and death retains the original wound offset.
- Lighting fixture: noon/night blood image signal 8085.78 / 631.91; both snow eligibility and pool regressions still pass.
- Packaged --blood-splash-smoke passes: actual-size captures at camera sizes 6 and 12, noon and midnight, three phases per splash; falling animation captures; clean shutdown started=1/stopped=1/active=0; empty stderr.
- Reviewed daylight, moonlight and falling-body images. This is an appearance prototype for user review, not final VFX art.

Separate executable: C:/Users/james/Tools/GodotJS-development/dist-24.38/AdventureParty.exe. Prior candidates preserved. No remote push. Ground snow, tree snow, movement and Workshop code unchanged.
