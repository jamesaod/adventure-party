# Optional DLSS integration assessment — 8 December 2026

Status: investigated, not implemented. No DLSS-enabled executable has been produced. Production remains DEV-JS-24.104. Do not expose an enabled DLSS selector until native evaluation succeeds.

The user authorized optional DLSS with an off switch. Keep it off by default, retain existing AA choices, and preserve the pinned engine until a separate build passes validation.

Local engine inspection: Godot 4.6.1 with GodotJS and the existing TAA patch has FSR2 rendering but no DLSS/NGX/Streamline backend. RenderingDevice has driver_callback_add for graph-scheduled native work; it exposes Vulkan device/image handles, but not the command_buffer_get_native_handle helper used by the inspected prototype. This requires native renderer/driver changes, not just GDScript.

Candidate reference: https://github.com/plankatron/godot/tree/ngx-dlss-linux at f8d44ac6b38c5025593b9f76c0205df1afd208aa. Inspected effects/dlss.cpp and dlss.h are retained under .local/dlss-research. Windows-oriented branch uses Streamline. Direct NGX branch includes dlfcn.h and Linux .so lookup; not a ready Windows/Vulkan port. Do not copy its whole renderer fork or enable its ray-tracing/RR/frame-generation branches for this request. Also review callback resource usages: outputs require write tracking, not blanket texture-sample usage.

Official SDK: https://github.com/NVIDIA/DLSS (Windows_x86_64 NGX libraries and nvngx_dlss.dll are available). Direct NGX Vulkan Super Resolution is the narrow candidate for the RTX 3070; frame generation is outside this request. Read SDK licensing and integration guide before redistribution.

Required implementation and validation:
1. Separate engine build with preserved GodotJS/worker/TAA fixes; do not overwrite pinned editor/templates.
2. Initialize NGX on the render thread with required Vulkan extensions, hardware/driver capability query and graceful unsupported fallback.
3. Register native rendering graph work with correct resource barriers and per-viewport lifetime; provide color, depth, decoded motion vectors, jitter, exposure and history resets.
4. Integrate at the existing temporal-upscaling stage before tone mapping, without applying TAA/FSR/MSAA simultaneously. Keep UI at full resolution.
5. Video options Off, Quality, Balanced, Performance; restore previous AA when disabled. Only advertise availability after NGX capability detection, and handle missing DLL/device reset/errors.
6. Validate resize, camera cuts, actor motion, grass, water, transparency, switching, encounter destruction and non-RTX fallback. Compare actual GPU times and visuals before promoting the engine lock.

Vulkan itself is compatible with DLSS. The engine backend is the missing component; no hardware incompatibility was found for the user's RTX 3070.
