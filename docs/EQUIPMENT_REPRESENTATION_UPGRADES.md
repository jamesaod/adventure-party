# Equipment representation upgrades — 2026-11-24

Legacy item IDs, names and rules remain unchanged. Workshop and combat presets resolve these IDs to the current 128px 1.0 assets. Preset revision 101 resets obsolete geometry-specific fits once; new adjustments remain saved. Existing encounters should be restarted after a refresh.

- hand-axe → axe-1
- battle-axe → axe-1
- long-sword → longsword-1
- flaming-sword-5 → longsword-1
- short-sword → shortsword-1
- spear → spear-1
- spear-2 → spear-1
- longbow → longbow-1
- crossbow → light-crossbow-1

Arrow catalog inspection now matches the 1.0 arrow already used in combat. Flail and tree clubs already use their 1.0 assets.

## No matching 1.0 model

- Shield, Orc
- Two-Handed Sword
- Bow
- Sling
- Quarterstaff
- Wooden Staff 1
- Dagger
- Trident
- Scimitar
- Broadsword
- Lucerne Hammer
- Mace
- Morning Star
- Club
- Horse Head Staff
- Round Wooden Shield
- Two-Handed Battle Axe
- Great Mace
- Maul
- Two-Handed Falchion
- Warhammer — Type 1
- Warhammer — Type 2
- Staff
- Composite Longbow

Orc shield and Orc/Elf quivers already use their latest optimized assets, but are not versioned 1.0 entries. The 1.0 Voulge-Guisarme is available as its own item; it is not a Lucerne Hammer replacement. A 1.0 crossbow bolt asset exists for inspection; dedicated combat projectile artwork is not connected by this change. Armor visuals are part of character models, not a separate 1.0 equipment mesh library.

Validated: representation checksum/mapping test, actual Orc hand-axe combat recipe, legacy/current fit behavior, loadout rules, flaming sword and procedural bow strings. Visual fit review remains with the user.

Combat fit correction: legacy loadout IDs now resolve a valid saved fit for their upgraded representation when their own fit predates the upgrade. The returned fit retains the inventory ID and current preset revision so normalization preserves the authored position, rotation, and scale. Current explicit legacy-ID fits still take precedence. Verified against the imported Orc Warrior axe fit through the repository combat recipe and normalization.
