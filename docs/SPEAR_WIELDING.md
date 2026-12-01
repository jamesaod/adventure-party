# Contextual spear melee use

2026-11-23, local implementation.

Spear, Spear Type 2 and 1.0 Spear use one asset each. An equipped shield, weapon or item occupying the off hand selects 1H Stab (one-handed-thrust); an empty off hand selects Two-Handed Spear (two-handed-spear). This controls Workshop support-hand constraints, combat appearance, attack/idle/move assignment selection and melee damage. Minimum required hands remains one, allowing shields and off-hand equipment. Existing automatic shield selection still applies before equipment synchronization.

Damage comes from AD&D 2E The Complete Fighter's Handbook, Equipment, p. 93: https://files.spawningpool.net/docs/Vault2.0.-.TTRPG-Gamebooks/Dungeons%20%26%20Dragons%20%5Bmulti%5D/AD%26D%202nd%20Edition/Accessories/PHBR1%20-%20The%20Complete%20Fighters%20Handbook.pdf

| Grip | Small/medium target | Large target |
| --- | --- | --- |
| One hand | 1d6 | 1d8 |
| Two hands | 1d8+1 | 2d6 |

The melee resolver checks the current equipped inventory at attack time; the character sheet uses the same table during equipment synchronization. Existing Strength, magic and other damage modifiers remain downstream. Tridents, polearms and long spears are outside this change.

Throw Long Objects is a single Workshop assignment (throw-long-objects), without Idle or Move slots. It can store and preview an animation; if empty it borrows Throw, then the established attack fallback. Per James, thrown-spear/javelin mechanics and runtime dispatch are deferred. No missile damage or throwing behavior was changed.

Checks: test-combat-spear-wielding exercises the actual melee damage resolver and equipment synchronization as well as target size, switching, shields, off-hand items, appearance and assignments. Import checks cover the animation handoff. User performs visual QA.

Workshop authoring correction (2026-11-23): spearPreviewHands resolves explicit preview assignment slot first, then clip handedness, then equipment context. An occupied off hand always stays free of support-hand IK. Model & animations and Equipment Fitting retain the same preview context; choosing another animation or action updates it immediately. One-handed preview does not alter combat damage rules. Verified on Orc export (11) across repeated 1H/2H switches, tab round trips, spear variant swaps and explicit one-handed slot previews. Export (11), 76 clips, imported and live-verified with backup .local/workshop-imports/2026-11-24T00-57-41.371Z-orc-warrior-15fea3bb.

Polearm preview correction: screenshot used voulge-guisarme-1 with female CombatIdle1H01 in 1H Stab Idle. Preview handedness now overrides support constraints for any equipped weapon, not only spears. Verified actual upper-arm and forearm quaternions match the authored one-handed pose across Model/Equipment tabs; Polearm Idle restores support-hand IK. Combat handedness/damage remains equipment-driven.
