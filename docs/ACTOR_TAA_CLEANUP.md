# Optional actor TAA cleanup — DEV-JS-24.80

F3 > TAA + ACTOR CLEANUP toggles masked TAA against the existing MSAA mode. MSAA 4x remains the initial default, with the existing 2x/4x/8x selector. Unchecking restores the selected MSAA level; pressing the MSAA selector also leaves TAA. The choice is encounter-local. Disabled until the encounter is ready.

The same Godot 4.6.1/GodotJS versions are retained. A small engine patch reads an optional actor_taa/mask RenderSceneBuffersRD texture at the TAA resolve. Its value raises the current-frame blend weight AFTER luminance-based weighting; full mask means no stale history contribution. Without the mask, the original resolve is unchanged. No painting over the final screen and no global history reset each frame.

The POST_TRANSPARENT compositor reuses the existing actor silhouette viewport, including weapons/shields already represented there. Two R8 silhouette history textures plus one R8 cleanup mask are retained at render size (about 3.8 MiB at the measured 1440x922). Current/previous coverage and motion vectors produce a two-pixel neighbourhood mask. Ordinary stationary background retains temporal accumulation. Moving fall silhouettes are included only while unsettled and tagged to suppress corpse reveal outlines. The thin procedural flail chain is not part of the existing silhouette proxy pass. Occlusion is conservative: the mask can reject foreground pixels overlapping an obscured actor. Transparent/weather ghosting is not addressed. Strong rejection may expose moving-edge shimmer; this is an opt-in visual comparison.

No CPU image readback in gameplay. Diagnostic mask readback and GPU timestamps are explicitly opt-in test flags. Resize recreates buffers through RenderSceneBuffersRD; toggling out disables the compositor and returns MSAA. Actor poses remain shared, with no additional living-actor geometry pass. Cleanup adds one compute dispatch and one mask lookup in TAA.

## Verification

- actor_taa_resolve_test.gd compiles the exact patched resolve source and supplies intentionally wrong history. Fully masked pixels reproduce current input exactly (measured maximum error zero); unmasked pixels still accumulate history.
- actor_taa_test.gd and exported --actor-taa-test cover UI switching, MSAA restore/cycle, active localized mask, falling/settled proxies, buffer resize and clean teardown.
- actor_taa_profile.gd: two warmed passes, 180 measured frames per mode after 90 warmup frames, moving actor, RTX 3070. MSAA4 medians 21.466/21.252 ms; plain TAA 19.955/19.984 ms; masked TAA 19.936/19.689 ms. Direct mask GPU medians .045056/.046080 ms. The small whole-frame difference between plain/masked TAA is measurement variation, not a claimed speedup from the mask. This is one fixture, not a worst-case battle or cold-start benchmark. First toggle can compile pipelines. An unrelated engine process remained present, so absolute timings are not an isolated-machine baseline.

## Reproduction / rollback

scripts/godotjs-battlefield/taa-actor-cleanup.patch covers taa.cpp, taa.h, taa_resolve.glsl and a Windows output-name change. Apply after the existing pinned patches, then run build-patched-engine.ps1 for editor and template_release. Outputs are godot_taa.windows.*; original godot.windows.* binaries are untouched, retaining their original checked hashes. development.mjs verifies both original and patched hashes and the patch SHA-256. Development launcher/export templates explicitly select the patched binaries. Prior engine copies and pre-extension lock are also preserved under C:/Users/james/Tools/GodotJS-evaluation/taa-cleanup-original. Turning the F3 option off is the immediate visual rollback. Keep local; no push requested.
