# Terrain materials

Use Ground Textures (2). A new document has one base material. Choose a base from the dropdown. Search the catalog and press a thumbnail to add an empty overlay. Layers at the top draw last. Hide, lock, duplicate, reorder and delete affect the selected layer. Paint and Hex use the left button, Shift erases and Esc exits. The repeat distance is measured in feet and relief in inches.

Fill, Noise, Elevation, Slope and Near water write an editable mask when Apply is pressed. Reapply after changing terrain or generator settings. Environment thresholds use hex centers. The water threshold is bank mud coverage. Imported PNG masks use red as coverage, black through white, across the full 128 by 128 render-unit field centered on the origin. Trail path layers follow the shared trail network and take over the default dirt rendering until all such layers are deleted. Lock freezes a path mask. Old recipes without terrain_stack retain the previous two-slot material and paint controls under Legacy paint and variation. Use the legacy switch to isolate the base again.

## Implementation

Register stable keys and unique style numbers in native/godot/world_maps/material_library.gd. Keep style numbers stable for existing documents. Each folder supplies albedo.png and optional normal, height, roughness and ao PNG files. Filename overrides and neutral fallbacks are supported. Use the existing fields for adjustable material defaults. Do not hard-code placements into a material. A new placement writes one mask in terrain_layers.gd. A new transition belongs in terrain_alpha in grass_pbr.gdshaderinc. Keep the same function in editor and authored combat via the baked scene.

Each recipe stores up to eight independent overlays, including hidden layers. Each mask is 1024 square R8. A paint edit updates touched 128 square pages including one texel gutters. Changes to the active set or order rebuild the page array. PBR arrays use 1024 square slices per distinct visible material. The editor caches the last two array combinations. Bakes include the material resources and masks. Regenerate the bake after changes. The ordinary outdoor encounter uses the isolated base and its own environment effects. Use Test Combat to play a particular editor document.

## Verification

Run the packaged development executable with -- --uniform-field-test and -- --integrated-map-test. Check for shader and script errors in addition to the pass lines. Inspect the combat-flat-grass, terrain-layers-editor and integrated-map-combat captures under user://. The two scenes may have different cameras. A successful export alone does not demonstrate rendering parity.
