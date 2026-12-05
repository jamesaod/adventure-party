# G006 — native melee command integration

The title/setup encounter now supports manual melee for the fixed axe-equipped Orc on either side. Adjacent legal targets are red. Click a red hex to attack; damage is applied once during the swing, a defeated actor plays its own death clip, and the turn advances after recovery. The HUD shows HP, remaining movement and the most recent result. Eliminating the other side closes further movement/attack commands. Choose Orc Warrior for both teams to test a complete melee encounter; Archer movement/defense works, but bow attacks and equipment switching are not yet available.

## Definition and equipment boundary

`scripts/godot-combat-bridge.mjs` uses the production Workshop converter, armor/encumbrance module and extracted browser catalogs/AC function. It exports an explicit fixed native inventory matching the imported main-hand appearance. The Archer carries the composite bow; the Orc carries axe-1 with no shield. The production Orc has randomized flail/shield and axe/shield choices; those are NOT yet native-ready and are not silently sampled for the fixed preview model. Source Workshop packages are unchanged. Future variants must import matching equipment and extend this bridge, not attach random statistics to a different visual.

Current derived movement is 9 for the Archer and 10 for the fixed axe Orc, rather than the previous unencumbered 12. AC is 8 and 6 respectively. HP is rolled separately on native session creation from authored 1d8+1 / 1d8; fixed/range policies are also represented. Native RNG is seeded independently, not claimed to reproduce the browser random stream. Both current definitions have STR 10 and zero inherited base attack/damage adjustments; the bridge fails on other Strength values until generalized production ability derivation is integrated. Runtime equipment changes, magical riders, natural attacks and status modifiers are not supported by this slice.

## Command ownership

`combat_session.gd` owns acceptance, movement/attack locks, per-round one-attack budgets, HP and alive state. It rejects friendly/dead/fled/distant/wall-blocked targets, bow melee, exhausted attacks and attacks after movement beyond floored half allowance. Movement and attack completions have distinct kinds plus increasing tokens. Impact revalidates actor/target identity, alive/fled status, positions, allegiance and blocked edge; duplicate/stale callbacks cannot apply damage twice. Scene-node-bound tweens own only presentation and are released with the encounter. Session setup invalidates previous tokens and resets ownership.

The shared physical rules provide natural-roll handling, rear +2, relevant shield/Dexterity denial, THAC0 vs AC and size-based weapon dice. Damage has the production minimum of one; zero HP removes the unit from occupancy/initiative. Each actor keeps its own skeleton, animation player, clock and equipment nodes.

## Verification — 2026-12-01

Headless and Vulkan Mobile/RTX 3070 flow gates pass: all prior movement/initiative/physical-rule comparisons; invalid-target and action-budget cases; wrong completion kinds; early/stale/duplicate completion rejection; miss without damage RNG consumption; lethal damage and neighboring HP isolation; dead-unit initiative skip; victory; invalidated impact; bow exclusion. GPU flow sends an actual target click and checks death/recovery, an unchanged paused neighbor pose, and cleanup when returning to setup mid-windup. Launcher requires each gate's pass marker and rejects script errors even if another test emits a pass.

Run `node scripts/run-godot.mjs test-flow`, `test-flow-gpu`, and the separate existing `test-gpu` asset/animation gate. `node scripts/test-godot-bridge.mjs` checks deterministic imports and preservation of original asset bytes.

## Remaining limitations

This is a narrow manual melee slice, not full browser combat parity. Attack impact currently uses half of the assigned swing duration; authored production windup/impact events and serialized result/death holds remain to migrate. No ranged fire, weapon switching, AI, movement reactions, sweep, haste, multiple attacks, spells/status processing, morale/fleeing, corpse displacement, loot/XP or production terrain yet. Ground is still the hex validation field. No WebGL runtime changes, remote push or performance claims.
