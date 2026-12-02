# G004 — hex deployment and movement slice

Normal flow: title → encounter setup → Enter Movement Test. Click either side's unit; green hexes are legal destinations and gold marks selection. Click a legal cell to travel. Mouse wheel zooms; middle-drag pans. Return to Setup resets the encounter and its movement budgets.

## Engine boundaries

- `data/movement-field.json`: authored radius-17 axial test field, blocked cells/edges and stable water-depth data. Plain colored hexes are intentional test presentation, not migrated production terrain art.
- `movement_rules.gd`: pure single-hex deployment, rounding/projection, occupancy/edge checks, wading costs, weighted reachability and command execution. No scene-tree or animation dependency.
- `combat_session.gd`: owns authoritative units, selected ID, field and command lock. Starting coordinates follow production autonomous-roster formation rules: compact placement, occupancy rejection and at least ten hexes between opposing occupied cells. Unit movement allowance currently comes from published Workshop base move; derived encumbrance/effects are not ported.
- `hex_battlefield.gd`: draws the field/highlights, maps camera rays to hexes, creates reusable actor views, forwards commands and animates accepted paths. Commands commit their validated final position and cumulative cost atomically; all new movement/selection commands are locked until visual travel finishes. This intentionally precedes stepwise combat reactions. Leaving the scene disposes its bound tweens and actors.
- `app.gd`: menu/setup/session lifecycle. `encounter_preview.gd` is the preceding G003 presentation reference and is no longer launched.

## Browser comparison

`scripts/build-godot-movement-fixtures.mjs` extracts and executes the actual production functions using the repository's existing `combat-test-source.mjs` helper. It does not write an independent JS movement algorithm. The host supplies the same authored field and single-hex unit state to both engines. Production functions exercised include `deployConfiguredCombatMobs`, `combatReachableMovement`, `unitTransitionBlocked`, `canUnitStandAt`, `computeCombatWaterStepCost`, `combatWadingHeight`, `combatWadingCost`, axial disk and distance. Runtime map data is separate from the generated expected-result fixtures.

Passing comparisons:

- Five cases: dry movement, water crossing, a shorter unit blocked by depth, a partially spent budget, and an exhausted budget.
- 291 exact reachable-cell entries, cumulative costs and reconstructed paths. Every nontrivial expected destination is executed independently and checked for final coordinates and spent points. Rejected off-map commands leave state unchanged.
- Ten wading thresholds around 25%, 50%, 80% and 100% of unit height, including impassable water. Nine stable-depth samples per edge, matching production cost calculation; no ripple-driven cost changes.
- Deployment positions match for 2+2, 3+5 and 24+24 rosters.
- Every cell in the radius-17 map survives world/hex coordinate roundtrip.
- Native GPU flow uses actual viewport input events to select and move, then checks authoritative result, budget and final visual position. Headless flow calls the same command entry points directly because headless viewport mouse routing differs. Setup isolation, repeated teardown and original independent-animation/equipment tests remain passing.

Commands: `node scripts/run-godot.mjs test-flow`, `test-flow-gpu`, and `test-gpu`. The launcher regenerates oracle fixtures; a missing pass marker or logged runtime error fails the command. Verified locally on Godot 4.7.2 / Vulkan Mobile / RTX 3070, 2026-12-01. No speed improvement claim or full-game parity claim.

## Deliberate scope limits

Only the current Archer and Orc's single-cell footprints are available. No rotating/multi-hex footprint, procedural terrain/stream generation, architectural geometry conversion, fallen-tree geometry, enlargement, encumbrance recalculation, initiative, half-move attack eligibility, reactions/opportunity attacks, AI, damage or victory has been ported. Geometry-aware wall/debris systems must later provide equivalent blocked transitions; the current fixture uses authored blocked cells/edges. Native water presentation is colored flat hexes, with real depth-based movement costs. No swimming. The initial deployment oracle is autonomous, so no Carl/player occupied footprint is inserted. Facing animation is presentation-only for these nonrotating footprints.

The next engine step is authoritative turn/action sequencing and stepwise movement reactions, followed by targeting/attack resolution using browser fixtures. Do not treat this free-control movement test as a replacement for those rules.
