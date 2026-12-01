# Automatic shields and physical shield size

2026-11-20: one-handed combat loadouts automatically use the best usable carried
shield. Rank by resolved AC bonus, then protected attacks per round; retain the
current shield on a tie. Exactly one shield is equipped. A shield replaces an
off-hand weapon. Two-handed weapons clear shields; switching back restores the
best available one. Class and item restrictions, empty quantities and broken
items are respected. Unknown weapon handedness does not trigger automatic choice.

`auto-shield.mjs` is exposed through the existing repository startup bridge and
called by `syncFighterEquipment` before movement and AC calculation. AI also
resynchronizes when its weapon choice stays unchanged, refreshing appearance
only when equipped flags change. Workshop combat fits fall back to the selected
shield's default attachment when no item-specific fit exists. Authoring selections
in the Workshop are not automatically replaced by this combat policy.

The Workshop disappearance was reproduced as inherited rig scale shrinking a
shield attachment: a 0.45-unit shield became 0.0045 on a centimetre-authored rig.
`createShieldAttachment` now uses the same physical-equipment root calibration
as `createWeaponAttachment`. Existing grip position/rotation and size percentage
are retained; legacy unflagged Studio rigs keep their original attachment scale.
No source meshes, textures, saved inventories or authored fits were rewritten.

Validation:
- `test-combat-auto-shield.mjs`: ranking, ties, class/hand constraints, switching,
  actual runtime AC and AI appearance refresh with an unchanged weapon.
- `test-workshop-shield-scale.mjs`: metre/centimetre source rigs, Workshop/combat
  calibration, animated hand rotation, size slider and legacy behavior.
- Existing weapon scale and Orc shield asset tests pass.
- `check-workshop-shield-scale.cjs`: separate headless Chrome, localhost 8276,
  PLAYWRIGHT_MODULE set to the installed package. Loads actual published Orc
  Warrior and Orc shield assets, builds Workshop and combat scene hierarchies.
  Normalized world-space shield extents match: approximately
  0.437085 × 0.129823 × 0.449757 metres in the authored orientation;
  maximum difference 2.78e-16 metres. Combat calibration 0.6389644553159685.

The user retains final visual QA. Refresh the Workshop after saving any unsaved
work to load the new attachment code. Main-game depth rendering is also now the
default; `?coverRenderer=legacy` remains the explicit rollback switch.
