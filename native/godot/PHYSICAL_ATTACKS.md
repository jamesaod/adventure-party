# Physical attack rules — native migration foundation

The shared rules library is now connected to the G006 manual melee slice. See MELEE.md for current capabilities and remaining integration limits.

`physical_attack_rules.gd` ports the production physical d20 resolver, six facing sectors, size-dependent damage expression selection, and dice expressions. It receives resolved modifiers, active effect IDs and an injected die function; it owns no scene, unit, animation, clock or random generator. Independent actors cannot inherit another actor's result or condition list.

The existing browser behavior gives sleep/held-person/held-undead automatic hits BEFORE natural 1/20 handling. Other natural 1s miss and natural 20s hit regardless of modifiers. Rear attacks report +2, rear/flank shield denial and direct-rear beneficial Dexterity denial. These are reported inputs for the future armor/modifier integration, not yet applied to native unit stats.

The fixture generator extracts and executes actual production functions through `combat-test-source.mjs`. It verifies melee and missile wrappers still agree with the universal resolver. Native flow tests compare 2,500 hit cases (all raw rolls, five target numbers, five modifiers and five condition sets), all 36 facing combinations, 35 weapon-size selections and 33 dice cases. Dice tests compare both totals and exact die-call sizes/counts. JSON round-trip normalization is confined to test comparisons because Godot container equality distinguishes JSON floats from native integers.

Run `node scripts/run-godot.mjs test-flow` or `test-flow-gpu`. Both now generate the attack fixtures and require the physical-rule pass marker. Source assets and browser runtime remain unchanged. The fixtures are derived and ignored by Git; the generator and native tests are source.

Remaining before playable attacks: production unit stat/equipment derivation, armor and situational modifier ownership, action budgets, legal target validation, command/impact timing, HP and death application, result presentation, then ranged handling. The Archer carries a bow and must not silently receive an invented melee loadout. Full status effects, reactions and AI remain separate migration work. No performance improvement is claimed from this rules port.
