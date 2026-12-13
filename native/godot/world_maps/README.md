# Integrated map authoring

Canonical implementation: `battlefield/world_maps` in the combat project.
The older Native-Hex-Terrain-Editor directory is retained for existing maps and history; do not develop a second implementation there.

## Views and ownership
- `app.gd`: main menu, retained editor document, combat view, return routing.
- `world_maps/editor.gd`: authoring tools, undo/redo, save/load. Keys 1 Landforms, 2 Ground, 3 Vegetation, 4 Water. Numeric entry retains focus handling.
- `world_maps/terrain_generator.gd`, shaders, assets and stream/trail code: authoritative authored-world generation and materials.
- Existing combat tree resources and `tree_materials.gd` are referenced directly. Both views use `daylight.gd`; no artistic lighting values changed.
- `world_maps/bake.gd`: creates a PackedScene plus recipe and combat field data in `user://map_bakes/<content hash>`. Completed terrain, water, foliage, material masks and static terrain collision are saved. Combat instantiates the scene without regenerating terrain.
- `world_maps/runtime_world.gd`: lightweight shared terrain-height sampling for combat actors.
- Existing `combat_session.gd`, movement rules, actors, HUD and AI continue to own gameplay.

## Workflow
Open Map Editor from the main menu (or launch with `-- --map-editor`). Build a map; finish/cancel draft paths and allow generation to finish. Test in Combat bakes and opens that exact authored map. The combat menu offers Return to Editor; it restores the same unsaved document and undo history. Bake for Combat prepares the cached scene without switching views. Save map preserves the editable recipe separately.

## Packaging
Export the combat project using its existing Windows preset. Include `.mjs` stream tools. Ship `node.exe` beside AdventureParty.exe; runtime_tools.gd extracts the bundled tools to user storage before execution. Procedural stream generation is editor work; baked combat loading does not invoke Node.

## Current limits
This integration does not complete ramp traversal, cliff/obstacle movement rules, navigation baking, or water/vegetation gameplay interactions. Authored height sampling is the terrain/ramp sampler; stream excavation is visual and movement depth is cell-based. Existing hand-authored combat scenarios remain available. The editor document does not become a second combat implementation.

## Validation
`-- --integrated-map-test` checks four tabs, draft rejection, stream and trail placement, tree placement, cached baking, combat roster deployment, rendered water/bed, exact recipe transfer, retained editor identity, undo, and menu round trips. Run both source and exported build tests after integration changes.

Texture migration lesson: preserve the original .import [params], especially mipmaps, normal-map interpretation and compression. Remap resource paths/UIDs separately. Copying PNG files alone resets Godot import defaults and causes severe distant texture aliasing. On 2026-12-12 all 41 migrated asset import parameter sets were verified against the original editor; 31 required restoration.
