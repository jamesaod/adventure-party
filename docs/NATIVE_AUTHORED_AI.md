# Authored orc and elf AI — DEV-JS-24.6

The native controller now consumes behavior, intelligence and morale from the original `instantiateWorkshopCombat` contract. Every weighted loadout and equipped-weapon definition carries the same authored values. Published orc/elf packages and local Workshop revisions are read only; no saved draft is reset. Re-activate previously compiled Workshop generations to rebuild their derived definitions with these fields.

## Source rules and adaptations

- `js/adventure-party.js`: `selectCombatAiWeapon`, `bestCombatWeapon`, `bestRangedAiTargetFrom`, `workshopTargetPriority`, `mobTurn`, `setMoraleFleeing`.
- `js/combat-elven-archer-ai.js`: medium-range positioning, adjacent hold/melee behavior, and hit-chance/distance/HP/ID target ranking. An elf's bow tactics take precedence over generic weakest-visible sorting, as in the browser.
- `js/r220-mob-hazard-awareness.js`: intelligence-based target-memory lifetime, last-observed positions/confidence, visible-first pursuit, weighted paths and the 1000-point leaving-attack penalty.
- `js/combat-navigation-planning.js` and `js/combat-navigation-search.mjs`: later navigation uses visible/confidence/distance/ID ranking, overriding earlier generic weakest-visible melee sorting. Preserve that actual source behavior rather than claiming all authoring options have distinct implemented effects.
- `js/combat-movement.js`: escape requires a further movement point from an edge; arriving at the edge is insufficient.

The implementation is a GDScript port for the existing single-hex native collision, water, LOS, attack-resolution and presentation APIs. `enemy_policy.gd` selects commands; the existing action owner executes them. Selected paths pass adjacency, occupancy and budget validation and remain intact during execution. Weapon changes use the normal prepared model/animation/mount transaction. Perception observations occur before and after committed movement, retaining the last visible position. A bounded directed-edge water cache is scoped to each decision. Searches retain the source iteration limits and deterministic tie order.

Native search is synchronous; the browser's asynchronous navigation worker transport is not migrated in this change. Twelve deterministic validation battles completed in about 0.8 seconds total on this development machine; that is a rules test, not a cross-hardware performance claim. Area-spell hazard knowledge/costs and caster retreat/spell choice await the spell/effect migration. Unsupported custom behavior options remain blocked by the original readiness validator.

## Morale scope

Saved orc morale is 11 and elf morale is 13, including inherited/override handling from the original contract. The panic effect, inability to attack/guard while fleeing, automated retreat, paid edge escape, turn exclusion and hidden escaped actor are connected.

The browser's only automatic casualty morale trigger found is `buildKoboldGroupMoraleCheck`: casualties crossing the Kobold 3:2 ratio, followed by 2d10 against group morale. It explicitly rejects generic 25%/50% casualty triggers. No orc/elf casualty roll was added. Kobold encounters and spell-induced fear are outside this orc/elf step; their original triggers are not advertised as migrated. Caster low-HP retreat remains part of the spell step.

## Verification

- `node scripts/test-native-authored-ai.mjs`: browser-executed exact archer and weighted-navigation fixtures, all intelligence memory bands, published/local saved settings and compiled loadout/weapon variants.
- `authored_ai_test.gd`: exact native route comparison (short/medium/long, blocked, water, walls, unreachable and reactions), hidden-memory expiry, source targeting precedence, equipment/budget preservation, panic/escape and supplied-route validation.
- `ai_battle_test.gd`: twelve seeded complete battles, legal commands, perception-only planning mutation, empty-bow backup and trapped-unit behavior.
- `quick_timing_test.gd`: real scene queued/active Escape cancellation, movement completion, one shot, and AI-driven sword/shield model selection before melee.
- Standard camera, source snow accumulation/tracks and combat timing gates remain required before export.
- Standalone `-- --windowed --authored-ai-test` verifies exported rules and fixture availability.
