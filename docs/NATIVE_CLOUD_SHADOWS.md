# Combat cloud shadows — 7 December 2026

User approved the revised standalone Perlin-Worley model and requested game integration. The large 128-world-unit pattern is the default. Cloudiness controls density coverage; Wind controls drift (zero stops it). Returning coverage to zero restores original materials. Fixed reference-lighting mode remains a clear-sky comparison. The cloud slider releases that reference override.

## Density and caching

`cloud_density.gdshaderinc` uses the accepted lab's warped multi-scale periodic volume plus nonperiodic weather modulation. Runtime volume: 64 cubed RGB8, 768 KiB. A shared 256 squared viewport integrates 32 samples along sunlight and caches transmission over a 256-unit footprint. Wind updates the sampling offset. Before the cache margin is exhausted it recenters into the same continuing density field. Coverage/sun-direction changes are debounced 120 ms. At very low solar elevation the existing uniform overcast attenuation remains the fallback; the spatial mask is disabled at night.

## Material integration

The native transparent-caster prototype was rejected: alpha hashing produced visible grain. No invisible cloud caster is shipped. `cloud_materials.gd` adds the same transmission sample to the direct-sun lighting of existing materials. Existing shader vertex/fragment programs, textures, uniforms, alpha handling, skinning, normal maps, wetness and snow are retained. ShaderMaterial objects are decorated in place so owner updates keep working. StandardMaterial code/uniforms are obtained through the engine's native shader inspection hook and cached into encounter-owned ShaderMaterials; this path was tested in the exported executable. Wet/dry unit variants are prewarmed, and material swaps use the active decorator immediately.

The light function ports the current Godot 4.6 Burley/Lambert-wrap diffuse, backlighting, Schlick/GGX specular and multi-scatter energy compensation. `build-cloud-brdf.mjs` reproduces the engine's 128 squared / 1024-sample DFG energy lookup (64 KiB). The port covers the active combat material modes; new advanced material modes such as anisotropy/clearcoat require extending this light function rather than assuming automatic parity. Native ambient, object shadows and indirect lighting remain outside cloud attenuation. Moon and local lights are not spatially masked.

The material cache is reused across frames, with a once-per-second reconciliation for new/replaced geometry; material code is never rebuilt per frame. First activation can compile new shader variants. This is additional fragment work and occasional cache baking, not free rendering; no isolated GPU speed claim has been made. Global sampler state is disabled on teardown and shared shader resources are restored.

## Verification

`cloud_shadows_test.gd` / packaged `--cloud-shadows-test`: actual cloud/wind sliders; cloud darkening in captured pixels; 26 unit surfaces and 136 tree surfaces decorated in the fixture; water decoration; live texture/uniform identity; stationary mask reuse; wind start/stop; zero-coverage restoration and reenablement; clean worker shutdown. The exported executable passed with no shader/runtime errors. Visual inspection rejected the grainy prototype and confirmed smooth shading in the retained implementation. Final artistic acceptance remains with the user.

References: original cloud model https://www.guerrilla-games.com/read/the-real-time-volumetric-cloudscapes-of-horizon-zero-dawn ; lighting equations from the pinned Godot source, `servers/rendering/renderer_rd/shaders/scene_forward_lights_inc.glsl` and `forward_clustered/integrate_dfg.glsl` (Godot MIT license, distributed with the game).

## F3 environment menu and cloud sharpness (7 December 2026)

All weather, season/time/reference lighting, snow, mud and vegetation/terrain diagnostic controls now live in the scrollable F3 overlay. F3 toggles, Escape closes before other combat actions; key-repeat is ignored. Combat stats/sound, framing, AA and rotation remain outside. Cloud Sharpness spans 0–100%, with 50% retaining the original transmission map. Below 50%, a cached nine-tap binomial filter softens edges (up to four texels); above 50%, smoothstep contrast sharpens them. The extra 256-square filter viewport updates only on debounced cloud changes/recentering, never per object. Coverage and opacity remain independently controlled; sharpening can shift the apparent edge footprint. No grass wind changes. Rendered tests verify distinct endpoints, actual F3/Escape input, relocated controls, cached idle and existing units/trees/water coverage.

## Corrected cloud-local controls (7 December 2026)

Supersedes the earlier opacity and sharpness implementation. Cloud Opacity now scales local volumetric density before Beer-Lambert sunlight integration, not the final shadow map. Half density produces approximately sqrt(full-density transmission), preserving clear gaps and the distinction between thick cores and thin edges. It no longer changes the whole-scene ambient/sky evaluation. Coverage alone still sets the spatial threshold.

Cloud Sharpness adjusts the density transition width around the fixed threshold midpoint: 0% width .34, 50% .18 (original), 100% .02. No screen-space blur/contrast pass remains. Above 50%, integration gradually increases from 32 to 96 samples to reduce layering at narrow density boundaries. This is cached map work only. One 256-square viewport replaces the previous raw+filtered pair; scene shaders simply sample its transmission with no global opacity blend. Settings rebake after the existing 120 ms debounce; idle does not rebake. Changing sharpness may naturally change apparent cloud footprint, but it does not move the coverage threshold.

Verification uses actual UI sliders, zero-opacity clear transmission, half-density Beer-Lambert comparison (rather than accepting a global mask fade), spatial edge gradients, cached idle, F3/Escape and existing shared shading of units/trees/water. The intermediate .004 edge-width/32-sample version showed layering and was rejected during visual inspection.
