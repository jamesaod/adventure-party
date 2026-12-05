# G072 — snow lighting and outline occlusion

Dead/dying actors are excluded from the shared outline mask. Ordinary silhouette outlines now test the main scene depth so terrain/snow cannot reveal hidden feet; the dedicated wall/tree cover pass retains its faction-outline behavior. Grass does not register as cover.

Falling flakes no longer use unshaded rendering. Their billboard positions and normals feed Godot's native lighting with rough diffuse shading and no specular response. Sun, sky ambient, local lights and shadows apply; no separate fixed night tint or emission. Ground snow already uses the lit ground material.

Validation: daylight_test passed GPU sun/cloud/season/twilight states, controls and teardown. snow_lighting_test passed seven corpse proxies disabled and rendered day/night representative flake RGB sums 1.9373 / 0.0980. Focused diff whitespace checks passed. Snow-covered foot occlusion still needs user visual confirmation in the original camera view. G071 worker/upload costs and incomplete corpse-settling integration regression remain outstanding.
