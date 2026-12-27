# Cloud light shafts - local test, 2026-12-13

Reference: Nimble Fox, Attempting To Break My God Rays (Last Round Of Testing), https://www.youtube.com/watch?v=xVRlUZzi0rc (May 3, 2024). Browser inspection of selected frames and creator description. The reference uses a fullscreen orthographic raymarch, 3D simplex noise shared with object shading, and Unity main-light shadows. This implementation is a Godot adaptation, not a port of the creator's undisclosed code.

## Test controls
Main combat application, F3 environment/weather controls: LIGHT SHAFTS (TEST), default 0/off. Start with Cloudiness 50%, Light shafts 65%; late afternoon makes oblique shafts easier to inspect. Cloud sharpness changes the existing shared cloud contours. Zero restores the exact previous Environment resource and sun fog-energy value. Clear skies, reference lighting and night disable the effect automatically. No changes to gameplay lighting/LOS, surface sun energy, assets, or cloud generation.

## Implementation
native/godot/cloud_shafts.gd and cloud_shafts.gdshader are owned by the shared daylight cloud system. A bounded FogVolume samples the existing cached 256-square cloud-transmission map with the same sun-line projection and wind drift as cloud_light.gdshaderinc. No new cloud noise, per-frame mask rebuild, custom fullscreen pass, or TAA compositor changes. Godot native volumetric lighting integrates shadow-map occlusion and depth. Fog scatter receives cloud transmission; air extinction is kept low. An 8x multiplier applies ONLY to the sun's volumetric-fog contribution, restored on disable, to make the low-density test visible. Surface illumination does not receive this multiplier.

The environment is duplicated only on enable or environment replacement. Only volumetric properties change. Ambient/GI fog injection is zero. Volume spans the existing cloud map; it fades below cloud base and at map bounds. Height coordinates inherit the current renderer's internal world units; no new metric UI.

## Limits
Not the video's exact renderer or optimization scheme. Native froxel resolution and temporal reprojection can soften shafts or leave trails during fast motion. The source cloud mask is already integrated through cloud depth, so this projection is valid below the cloud layer, not an in-cloud flythrough. Transmission modulates fog scattering for all native lights; local-light fog is not separately weather-decoupled. Surface local lights are unchanged. Visual approval remains with James. No cloud synchronization, publication or backup requested in this task.

## Validation
--cloud-shafts-test uses the real combat scene and actual F3 slider. Checks default off, enabled volume, unchanged surface sun energy, no extra cloud-mask bakes, exact environment/fog-energy restoration, clear-sky/night disable, and reference-environment switching. Paired captures are written to the existing user-data folder. Off/on/off timing records report median and p95 frame time and measured viewport GPU time. Fixed camera, wind zero, AI disabled, VSync off; scene animation and GPU clocks can still vary. This is a bounded local smoke/performance test, not a general FPS guarantee.

Godot reference: https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html and https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/fog_shader.html. Pinned 4.7.2 fog.cpp inspected for explicit orthographic frustum support.

### Packaged result: DEV-JS-24.107
Export succeeded without errors. Actual AdventureParty.console.exe -- --cloud-shafts-test exited 0 with CLOUD_SHAFTS_PASS and EVALUATION_SHUTDOWN active=0. RTX 3070 / Forward+: off median 23.339 ms, p95 23.854 ms, GPU 22.497 ms; on at 65% median 23.481 ms, p95 24.003 ms, GPU 22.645 ms; off-restored median 23.271 ms, p95 23.777 ms, GPU 22.439 ms. Increment in this fixed scene: approximately 0.15-0.21 ms GPU, not a universal budget. Paired earlier fixed-camera captures inspected: localized light scattering visible through trees, no broad white wash. This is a first-pass subtle effect; visual acceptance remains pending.
Logs: C:/Users/james/Tools/GodotJS-development/integrated-build/cloud-shafts-package.log and cloud-shafts-packaged-test.log. Main local executable remains C:/Users/james/Tools/GodotJS-development/dist/AdventureParty.exe. Test processes exited; no background test left running.
