# Native application structure — G003

The normal local launch now opens Adventure Party's title screen. Combat Test opens encounter setup with add/remove groups, unit type, Friendly/Hostile side, quantity and seed. Launch creates the configured deployment preview; Return to Setup preserves the editable roster. Quit exits the native application.

## Ownership boundaries

- `app.gd` owns application routing, UI controls and the editable encounter draft. It replaces and frees screen/view instances. No game rule resolution belongs here.
- `encounter_config.gd` owns versioned, serializable encounter configuration, validation and expansion into stable per-session unit IDs. `create_session` copies the setup, so UI changes cannot mutate the running session. Its data contains no nodes, textures or other rendering resources. Seed currently determines repeatable presentation phases, not yet combat randomness.
- `encounter_preview.gd` is a disposable presentation adapter. It consumes a session and catalog, creates actor views and lays out friendly/hostile formations. Asset resources are loaded once per type. Loading yields every four actors. It does not invent movement/targeting/attack rules.
- `actor.gd` remains the reusable view of one unit, owning animation timing, skeleton and sockets while sharing immutable assets.
- `main.tscn` / `main.gd` remain the import regression harness, entered only by `--self-test`; they are no longer the game's home screen.
- The Workshop bridge is the catalog/asset adapter. More native-ready definitions should enter through this shared adapter, not new UI code per species.

Next integration: a combat session controller consuming these unit IDs and the setup snapshot; the controller will own rule state/action timing and emit presentation updates to actor views. Port and test existing movement/target/combat semantics against WebGL. Keep camera, rendering and UI out of authoritative resolution. The validation-field layout is not a tactical deployment algorithm.

## Current scope

Two native-ready production types: Wood Elf Archer and Orc Warrior, with their published default equipment. Each may be on either team. At least one group per side and at most 48 total units for this migration test. The only field is the explicitly labeled validation plane. Production maps, Carl/player setup, equipment overrides, weather, initiative, navigation, targeting, attacks and victory are not yet connected. The button says Launch Encounter Preview rather than implying a playable battle. Roster survives screen changes, not application exit. These are migration limitations, not new game rules.

## Validation

From repository root:

```
node scripts/run-godot.mjs test-flow
node scripts/run-godot.mjs test-flow-gpu
node scripts/run-godot.mjs test
```

G003 checks the real menu/start button signals and count control; invalid total disables launch; edited roster determines actor count; IDs are unique; session snapshots are detached; unknown types/oversized or one-sided rosters are rejected; JSON configuration round-trip is valid; old scene weak reference clears after return; three additional launch/return cycles retain exactly the requested actor count. Native Vulkan Mobile flow and existing import/independent-animation checks pass on the local RTX 3070. Internal QA captures live under the same Godot user-data directory as previous diagnostics.

No browser runtime changes or repository push. Normal launch remains `node scripts/run-godot.mjs play` or `Run Local.cmd`. Application build G003; asset bridge/import gate G002.
