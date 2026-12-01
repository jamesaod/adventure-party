# Workshop weapon scale audit — 20 November 2026

The shared Workshop weapon attachment converted catalogue dimensions into world metres by cancelling all inherited hand scale. Combat first normalizes and calibrates the body into its own scene units. Cancelling that calibration only on the weapon broke the weapon-to-body ratio. This is independent of the corrected CC5 thumbs and affects Workshop weapon attachments on both hands, regardless of source skeleton units.

Measured from current repository GLBs through the production `buildSceneGraph` and Workshop recipe:

| MOB | Combat scene units per metre | Previous combat/Workshop weapon ratio |
| --- | ---: | ---: |
| Orc Warrior | 0.638964 | 1.565032 |
| Wood Elf Archer | 0.631374 | 1.583846 |
| Hill Giant | 0.660571 | 1.513843 |

The fixture profile also reproduced the issue. Wood Elf Mage uses FBX and shares the same affected attachment path; its geometry was not measured in this GLB audit. Legacy Studio/captured units do not enable `workshopPhysicalEquipment` and are not affected by this cancellation. Shields use a separate attachment implementation and do not contain the offending cancellation. Back equipment and the giant's carried tree already receive the physical-to-combat conversion.

## Fix

`loadWorkshopCombatUnit` now supplies its measured metres-to-combat conversion before mounting weapons. `createWeaponAttachment` applies that conversion while cancelling inherited source-rig scale. Workshop continues to use one world unit per metre. Both primary and off-hand weapons use the shared implementation. The expected combat/Workshop weapon-to-body ratio is now 1.0.

No MOB profile, authored weapon size, grip offset, rotation, height or source GLB changed. In particular, this does not resize the Workshop axe to an arbitrary visual preference; it makes combat match the authored Workshop proportion.

`test-workshop-weapon-scale.mjs` verifies both hands, metre and centimetre rigs, several combat scale factors including the measured Orc factor, animated hand rotation, preserved grip offsets, size adjustment and unchanged legacy behavior. Existing back-equipment test passed. Full combat regression result recorded below.

Audit inputs/backups: `C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/work/weapon-scale-audit/`. Keep local; user performs visual QA. Refresh the game and start a fresh combat instance to rebuild existing attachments.

Validation completed: 204/204 combat regressions passed, including the new scale regression. Both corrected modules were verified through the running local server.
