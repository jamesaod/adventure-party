# REMOVED - user rejected this experiment (2026-12-13)

The four-ray implementation, shader, controls and runner were removed in DEV-JS-24.110. This document is retained only as historical evidence; the instructions below no longer apply. Do not restore this approach without a new request.

# Four layered rays - DEV-JS-24.109

User request 2026-12-13: individual, stylized layered shafts rather than general cloud fog. Previous cloud-shaft test was explicitly rejected as fog with no discernible rays; technical pass was not visual acceptance. This test isolates beam shape before procedural cloud association.

## Controls
Main game F3 > Weather > TRY FOUR LAYERED RAYS. Sets the selected style to four manually placed rays and strength65%. Ray width defaults4ft, adjustable2-12ft. Existing LIGHT SHAFTS (TEST) slider controls intensity; zero restores the prior Environment and sun fog-energy value. Click the test button again to place rays in the current camera view. After placement they remain world-anchored; camera motion does not move them. Sun direction remains the actual scene light. Night disables them. No forced hour, cloud coverage, ambient, surface sun intensity, or camera adjustment in the user control.

## Rendering
cloud_layered_rays.gdshader defines four tapered volumes with faint shoulders, middle bands and brighter cores of varying width/intensity. Density is exactly zero outside these shapes, with zero global fog density. Native Forward+ volume lighting applies depth integration and scene shadows. These are not emissive overlays or flat sprites. Native froxel filtering still softens transitions; this does not claim the reference video's exact implementation or hard polygonal borders.

The same existing cloud_shafts controller owns one FogVolume and swaps styles; previous haze and layered rays cannot stack. The layered style uses a deliberately artistic60x multiplier ONLY on the sun's volumetric-scattering contribution, restored on disable. Surface sun energy is unchanged. Radius is half the width in feet converted to internal units. Beam height is60ft for this first pass. Midpoints are placed on the camera center ray at half beam height; projecting onto ground alone wrongly positioned the visible portions above the frame.

Cloud coupling is deliberately deferred: these four rays do not yet choose procedural cloud openings, drift with wind, or alter ground cloud illumination. They remain a shape test, not a finished cloud-weather system. Local lights may also illuminate native fog volumes. Visual approval remains with James.

## Validation
--layered-rays-test runs the real combat scene, presses the actual test button and exercises width/strength/off/reenable. Checks exact environment and fog-energy restoration, zero global density and unchanged surface sun energy. Captures off/on in the existing user-data folder for inspection. Fixed-camera, AI-off, VSync-off timing is a bounded scene measurement, not a universal performance claim. Source test passed:17.420ms off versus18.127ms on median. Inspected render shows separated diagonal bands and clear intervening terrain. Initial weak/offscreen and overly bright iterations were revised before handoff.

Canonical source remains native/godot and scripts/godotjs-battlefield. No asset changes, push or backup in this task.

Packaged verification: export passed without errors; actual AdventureParty.console.exe returned LAYERED_RAYS_PASS and exited0 with workers active0. Median frame time22.684ms off versus23.173ms on (about0.49ms added in this fixed RTX3070 scene); p9523.558/24.023ms. Build metadata verifiedDEV-JS-24.109. Logs: integrated-build/layered-rays-package.log and layered-rays-packaged-test.log.
