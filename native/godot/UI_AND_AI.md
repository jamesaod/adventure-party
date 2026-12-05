# G008 — familiar native combat UI and bounded enemy turns

## Interface

Restores the browser combat composition with native Godot Controls: original licensed Press Start 2P font and cyan/yellow/green palette, framed battlefield, active-unit panel with HP/AC/THAC0/equipment/movement/ammunition, persistent latest-result area, environment/test panel and bottom command bar. Title/setup also use the original font. Battlefield rendering lives in its own SubViewport so panels never cover the playable area. Preparation waits for viewport layout before enabling clicks. Existing font license is retained beside the copied font.

Connected: click movement/targets; E/W/S/D/Z/X use the original axial key mapping; A toggles click-target-only aim; Space ends the friendly turn; I/C open read-only inventory/current combat statistics; Escape cancels aim or returns to setup. Native zoom/pan remain, and Rotate Left/Right directly turn the camera 60 degrees without freezing simulation. Stats toggle native FPS, total renderer draw calls and object count (not CPU/GPU pass timings). Inventory quantities show current ammunition. Equipment editing/full character sheet are explicitly pending.

Wait, Guard, Quick Command, Cast and weather controls are visibly disabled with explanations. Production environment controls, full character/party setup, aim-cursor keyboard navigation, action result queues and remaining browser UI behavior are not claimed restored. This is familiar layout and connected migrated capabilities, not pixel/feature parity for every screen.

## Enemy ownership

Hostile units use `enemy_turn_driver.gd` by default; friendly units stay manual. Enemy AI toggle allows manual hostile testing. Disabling AI lets an already-started action finish safely; it does not interrupt its animation or double-complete a token. UI and map input are locked for automated turns, with camera controls available. Returning to setup frees driver, scene and node-owned tweens.

`enemy_policy.gd` is a stateless, bounded baseline policy applicable to either production type and either side. It chooses a currently legal attack first. Otherwise it examines one reachable-movement result, preferring an affordable position that permits an attack; failing that, a legal position closer to an enemy. It does not mutate the live state while planning. The driver executes only the existing session/view command boundaries, awaits completion, rechecks owner and permits at most four decisions per turn. Empty ammunition, no target or no improving route ends the turn. One movement plus up to two shots fits the current native budgets.

This is not a port of production tactical scoring, hazard/reaction avoidance, memory, retreats, spells or equipment switching. Greedy distance improvement may miss routes requiring an initial detour; it safely ends the turn in that case. Full-map path search/production tactical selection is future work. Bounded termination is not proof that every map has an effective strategy.

## Verification — 2026-12-01

Headless and Vulkan flow checks retain all earlier movement, turn, melee and ranged comparisons. Twelve seeded simulation battles finish within 250 commands using deterministic maximum die rolls to isolate navigation/ownership from combat luck; every selected action is accepted by the same command validators, and planner inputs remain unchanged. Explicit no-ammo and surrounded-unit tests end turns. These are correctness checks, not random-combat balance or performance benchmarks.

Live Vulkan tests exercise automated enemy attack, lock/unlock of player actions, actual window mouse press/release routing through the new battlefield panel, aim shortcut, unit/results/inventory display, reversible camera rotation, and scene teardown mid-AI action. Both old independent animation/command ownership behavior and dead-target skipping remain covered. Internal screenshot review checked combat and setup layouts; user visual QA remains separate.

Run `node scripts/run-godot.mjs test-flow` and `test-flow-gpu`. The launcher requires both AI gates as well as existing pass markers and rejects script errors. No browser runtime/Workshop source changes, push or deployment.
