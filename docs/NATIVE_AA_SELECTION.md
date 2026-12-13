# Native AA selection — DEV-JS-24.81

7 December 2026. Local only; published release unchanged.

F3 now offers FSR 2.2 NATIVE AA alongside the previous MSAA 2x/4x/8x and TAA + ACTOR CLEANUP comparison. FSR uses the pinned engine's built-in temporal FSR2 resolve with scaling_3d_scale=1.0. This is FSR 2.2 at native resolution, not FSR 3 Native AA from the comparison article. No frame generation or reduced resolution.

Selecting FSR disables ordinary TAA, MSAA and the actor cleanup compositor, and clears the falling-actor cleanup flag. Selecting TAA restores bilinear native-resolution rendering before enabling its effect. Unchecking FSR restores the saved MSAA level; the MSAA button exits either temporal mode and cycles samples. MSAA remains the initial setting in each encounter. Temporal methods remain opt-in. No engine binary changes in this revision.

DLAA is NOT implemented. Its disabled menu entry explicitly says UNAVAILABLE IN THIS BUILD. This is an engine limitation, not an assertion that the user's RTX 3070 is incompatible. Do not mark the user's full DLAA request complete or substitute another algorithm behind this name.

## DLAA investigation and remaining work

The pinned 4.6.1 source contains no DLSS or Streamline backend. NVIDIA's official nvidia-pt-dlss branch currently reports 4.8.0-dev. Its implementation includes drivers/streamline (initialization, capabilities and device integration), renderer_rd/effects/dlss, proprietary runtime DLL loading through sl.interposer.dll, texture resource/state exposure and temporal resolve integration. Native resolution selects sl::DLSSMode::eDLAA. Copying a menu enum or a DLL alone will not enable it.

A compatible backport must preserve our GodotJS worker fixes and existing renderer patches, add the supported SDK/runtime and capability/failure fallback, connect jitter/depth/motion/color/exposure and texture barriers, invalidate history on resize/camera cuts, then rebuild and pin both editor and export templates. Test on RTX hardware plus unavailable SDK/device fallback before enabling DLAA. Do not replace the pinned engine with the 4.8 development fork as a shortcut. No NVIDIA SDK or fork was installed or executed in this change.

Sources:
- https://docs.godotengine.org/en/4.4/tutorials/3d/3d_antialiasing.html
- https://github.com/NVIDIA-RTX/godot/tree/nvidia-pt-dlss
- https://raw.githubusercontent.com/NVIDIA-RTX/godot/nvidia-pt-dlss/version.py
- https://raw.githubusercontent.com/NVIDIA-RTX/godot/nvidia-pt-dlss/drivers/streamline/streamline_context.cpp
- https://raw.githubusercontent.com/NVIDIA-RTX/godot/nvidia-pt-dlss/servers/rendering/renderer_rd/effects/dlss.cpp

## Validation

native_aa_test.gd runs the actual encounter with moving actor frames and native FSR rendering, image capture, resize, FSR/TAA exclusion, stopped cleanup dispatch, restored/cycled MSAA and a new encounter. Source execution passed with clean worker shutdown. A pre-existing debugger-port collision was logged; no rendering/script errors were observed. Packaged equivalent: --native-aa-test. A still capture confirms scene output; it does not establish ghost-free motion or a performance improvement. User visual QA remains necessary.

Rollback: select MSAA in F3, or launch the preserved dist-taa-cleanup-01 executable. New delivery is dist-native-aa-01/AdventureParty.exe.

Exported executable validation passed on RTX 3070: NATIVE_AA_PASS, exit 0, empty stderr, two workers started/stopped with zero active. Export completed without errors.
