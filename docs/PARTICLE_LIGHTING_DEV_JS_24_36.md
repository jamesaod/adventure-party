# DEV-JS-24.36: combat particles

Blood now uses depth-tested, environment-lit 3D billboards instead of fixed-color 2D circles. Original impact cone, posed-bone attachment and corpse-following trajectories remain. No emission is used.

Snow kick-up uses existing moving-foot contact events, a 512-particle bounded pool and two batched draws at most for blood plus snow. The shader reads actual local snow depth and constraints; bare ground and excluded areas suppress particles. This is presentation only: accumulation, shelter history, tracks, pushing, movement and both selectable tree methods are unchanged. Fearing remains default.

## Validation

- Rendered noon/night image differences: blood 673.09 / 30.82; snow 7793.75 / 1091.74 (isolated enlarged sprites for measurement). Both darken with environmental lighting.
- Foot-contact integration: moving emits 12 particles; idle emits none.
- Bare-ground and exclusion-mask image differences remain below 0.1.
- Pool reaches but never exceeds 512; expires and stops processing.
- 240-frame off/on samples: 16.94 / 17.97 ms; earlier run 17.01 / 17.46 ms. Local RTX 3070, repeated bursts from all test units; not a hardware-independent GPU benchmark.
- Original blood regression passes impact origin, 10-degree cone, bone fall, corpse translation, visibility and expiry.
- Presentation assertions pass flail, pose independence, bounded blood, outline occlusion and teardown. Updated obsolete fixed 50 zoom assertion to existing camera footprint limit and screenshot outputs to user directory.
- Normal-scale gameplay screenshot inspected; kick-up is deliberately brief and subtle. User visual review remains appropriate.

Separate package: C:/Users/james/Tools/GodotJS-development/dist-24.36/AdventureParty.exe. Prior candidates retained. No remote publication.

## Packaged checks and limits

Export completed without errors. Packaged window-mode test passes fullscreen startup, F11, Alt+Enter, repeat guard and window geometry restoration. The older packaged transition fixture stops at its worker-specific `snow.busy or last_stats.flakes` assertion on the baseline backend; its full 12-cycle gate is not claimed as passed. Focused particle fixture returned to setup and shut down with started=1, stopped=1, active=0.
