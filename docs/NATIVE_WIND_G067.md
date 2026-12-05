# G067 — native wind

The WIND slider now drives grass, trees, airborne streaks/motes, rain drift and wind ambience. Zero disables motion; no geometry or navigation rebuild is performed. Rain, clouds and wind remain independent controls. Encounter teardown resets the global shader strength and releases playback/overlay resources.

Source implementation inspected: `js/tree-motion.mjs`, `js/combat-ground-cover.mjs`, and `drawWindWeather`, `startWindAmbience`, `scheduleRandomWindGust` in `js/adventure-party.js`.

Grass retains the source two-frequency gust and height-squared root anchoring. All six native diagnostic constructions receive the wind; shells use layer height as their bend weight. Native world coordinates and the test constructions' heights replace browser root/geometry coordinates, so this is an engine/asset adaptation, not pixel-identical movement. Existing foot-clearance and height-slider effects apply before wind.

Trees use the source continuous bend field (not an invented branch rig), radial movement, gust frequencies and finite-difference normals. New Blender assets are normalized to a 1000-unit reference height for the original coefficients; actual tree size, placement and ten-foot clearance are unchanged. Each tree supplies its own world root and measured height, shared by trunk, leaves and outline-cover meshes. Native shader deformation is used by body and shadow passes. No blast/falling-tree impulses are introduced here.

TreeGen standard-material inputs are explicitly transferred to a wind-capable shader: base texture/color, normal map/strength, roughness, metallic/specular, alpha cutout/coverage, backlight and AO when present. Current imported TreeGen materials use scalar roughness/metallic and have no roughness/metallic textures. Future material extensions must extend this mapping. Back-face handling matches the accepted TreeGen material; do not add a second normal flip. Existing legacy foliage shader also receives tree wind. StandardMaterial conversion is not exposed as a runtime scripting API; no private API is used.

Wind streaks retain the original 1224 maximum, source density, motion, width, color, gust and mote formulas. They are clipped to the battlefield. Native drawing uses the existing engine process, not a timer or worker. Godot's [CanvasItem drawing API](https://docs.godotengine.org/en/stable/classes/class_canvasitem.html) supplies the lines and rectangles.

Wind audio uses original bandpass/lowpass filters baked at 0/50/100% and interpolated, rather than recompiling filters when dragging. Native playback uses the source gain, sine breathing frequency/depth and random gust timing/envelopes. It follows SOUND and can play with rain. `scripts/build-godot-wind-audio.mjs` reproduces the loops; provenance is in generated/audio/wind-source.json. No per-frame PCM generation.

Validation: `wind_test.gd` passed all six constructions, three seasons, real slider changes, geometry identity, navigation invariance, wind-only visibility/audio, rain combination, mute, and encounter teardown. GPU log contained no errors. A short local run measured median 6.95 ms off, 7.06 ms at full wind, 6.89 ms off again; these are whole-frame intervals for that run, not hardware-independent costs. Rain regression also passed after the tree-material integration. Visual capture reviewed; final user visual acceptance remains separate.
