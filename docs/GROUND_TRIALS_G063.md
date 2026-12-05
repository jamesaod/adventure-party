# G063 grass and forest floor comparison

Local trials are available in combat under Environment / Test > Native Diagnostics > Ground. Original remains the default and restores the previous grass layout and ground appearance. Trials do not persist between encounters.

- Short field: 28% of eligible original root sites, shorter blades, wider blade footprint, textured ground.
- Meadow: deterministic patches with 5–32% root density and height variation. No flowers added in this pass.
- Woodland: approximately 3.5% density near tree centers rising to 22% outside; leaf-litter ground and sparse fallen twig geometry. A cached 256x256 tree-site mask approximates canopy extent; it is not a lighting, shadow or gameplay visibility calculation. Seasonal leaf accumulation and tree-fall updates are future systems.

All profiles reuse original eligible roots, stream exclusions, terrain height and per-actor foot/corpse contact mask. No navigation, unit animation, water or tree settings change. Four-blade meshes remain opaque, two-sided, receive lighting/shadows and do not cast shadows or act as outline occluders. Grass uses existing spatial MultiMesh chunks. Woodland twigs are one small additional batch. Dead leaves/small debris primarily live in the ground texture instead of thousands of separate objects.

Trial density follows projected blade size using orthographic camera size and viewport height. Nested deterministic subsets avoid a random reshuffle when zooming. Only counts change on zoom/resize; transforms stay uploaded. Some density transition remains visible; final art/LOD approval is pending. No distance-based LOD assumptions are used for the orthographic camera.

Six 2K CC0 textures, 16.3 MB download total, use GPU compression and mipmaps. Both material sets are shared by trial profiles. Reverting to Original releases trial texture references. The tiny canopy mask persists for the encounter to avoid recalculation. Profile switching rebuilds the active grass batch (about one second on the test machine); this is an explicit diagnostic operation, not a per-frame task. Original geometry is retained in source and regenerated exactly when selected.

Validation: ground_trials_test.gd runs through UI signals, repeated profile switches, deterministic transform buffers, restoration, invalid input, unchanged tree instance/navigation data, zooms 8/37/50 and teardown. grass_contact_test.gd verifies moving/lifted feet, ground height, compact footprint, corpse contact and removal. Vulkan import and shader compilation passed. Timing data is in ground-trial-performance-g063.json. It is uncapped fixed-camera whole-frame timing on RTX 3070, not isolated GPU time, an FPS guarantee, or final visual acceptance; repeated original samples vary appreciably.

Run the comparison with the configured local Godot console executable:
`--path native/godot --script res://ground_trials_test.gd`

Design references: [Godot MultiMesh batching/culling](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html), [Godot LOD](https://docs.godotengine.org/en/4.7/tutorials/3d/mesh_lod.html), [Poly Haven licensing](https://polyhaven.com/license). This trial uses explicit density selection, not automatic mesh LOD. Source URLs and hashes are in native/godot/ground_trials/sources.json.
