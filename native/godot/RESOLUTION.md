# G009 — battlefield pixel-density regression

The G008 HUD embedded a SubViewport in a logical 1280×720 UI. At a 2560×1440 window the root UI stretch was 2×, but the battlefield still rendered at 932×546 and enlarged to 1864×1092. This lost detail even when zoomed in; it was not caused by model simplification.

The viewport container now sits in a layout-owned Control. Its size follows the battlefield's displayed pixel density and its inverse scale preserves the logical UI rectangle. Root-window and layout resize signals resynchronize it. MSAA returns from the embedded view's 2× to the original prototype's 4× setting. Geometry, textures, actor poses and camera zoom limits are unchanged. Actual high-resolution rendering naturally costs more pixels than the prior undersized target; no performance gain is claimed.

Verified Vulkan: 1280×720 -> 932×546; 1920×1080 -> 1398×819; 2560×1440 -> 1864×1092. resolution_probe.gd asserts matching render dimensions, stable UI footprint, and real window-space mouse movement targeting at each scale. It also saves user://g009-closeup.png for internal review. The full Vulkan combat/UI/AI flow gate passed after the viewport change. The click test helper now correctly transforms native viewport coordinates through the UI transform and root-window stretch when injecting physical window input.

Run the pinned console Godot with --path native/godot --quit-after 600 --script res://resolution_probe.gd. This is a separate resolution regression check; it is not automatically invoked by the normal launcher. Source assets and WebGL are unchanged. Local-only G009.
