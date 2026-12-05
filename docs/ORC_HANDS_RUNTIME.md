# Corrected orc hands: local runtime handoff — 20 November 2026

The corrected CC5 masters were exported with the existing 35-motion library at 60 FPS. No motion retargeting or mesh reduction was applied in Blender. Face corrections remain in the source masters.

- Orc Warrior: replaced the existing `orc-warrior` Workshop MOB using the standard importer. All authored fields outside clip data were compared exactly: height, equipment fits, inventory, stats, assignments and clip identities remain unchanged. Its 30 assigned/available project clips use the updated native animation data. The GLB contains all 35 motions.
- Orc Leader and Orc Chief: registered only as selectable models in `data/studio-models.json`; no MOB profiles were created. Each has 35 embedded motions and textures. Labels end with `CC5 (Corrected Hands)`.
- `data/mob-library.json` is byte-identical to its pre-install snapshot.

Runtime assets:
- Warrior: `assets/workshop-units/orc-warrior/e7e077d9d5945f10c4f311809bc0323929e29ab48e742d28076d2a25b4d2b570.glb`
- Leader: `assets/models/orcs/orc-leader-cc5/d83296ab47aa5faa93b4950f2763e9134942ec6b43a593168eae59368b0dbf54.glb`
- Chief: `assets/models/orcs/orc-chief-cc5/6bad1fbd729499d6ebc5e59b008bbbd9df0658ebe280bbaf4702f8d00ddd883f.glb`

## Conversion detail

The combined CC5 custom-motion FBX includes a neutral pose at frame 1 of every take; motion begins at frame 2. Preserve that neutral pose as the GLB node defaults, then remove the leading frame and shift animation times by 1/60 second. Otherwise Blender's exported defaults can measure sideways and playback briefly shows a T-pose. The existing +90-degree X mesh bind-space correction remains necessary. Constant channels optimized to two keys retain their endpoints, with the duration shortened by 1/60 second; differences under 0.0001 source units are export rounding. After this normalization the Warrior clip durations match the existing assignments within 0.0001 seconds.

Native source projects and reproducible work are in:
`C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure Party Development_/work/`
- `orc-cc5/Orc-Warrior-AccuRIG.ccProject`
- `orc-leader-165c-cc5/Orc-Leader-AccuRIG.ccProject`
- `orc-leader-cc5/Orc-Chief-AccuRIG-Face-Fixed.ccProject`
- `orc-hands-runtime/`: native FBXs/textures, Blender intermediates, final GLBs, build.py, normalize.mjs, validate.mjs, package.mjs, catalog.mjs and install validation.
- `orc-hand-audit/`: previous native hand correction/reload verification and backups.

## Verification and limits

All three GLBs passed checks for embedded textures, upright neutral dimensions, 35 clips, target bindings, hand tracks and finite sampled skinned geometry (61 poses per clip). Native normalized heights: Warrior 0.994111m, Leader 0.951661m, Chief 0.978219m. These are source dimensions, not gameplay heights; Warrior's authored six-foot height is preserved.

Standard Warrior importer validation and live serving checks passed. Leader and Chief GLBs were fetched from the running local game and matched SHA-256 hashes. All authored Warrior non-clip fields and clip identities were verified unchanged; no new MOB entries exist. Import backup: `.local/workshop-imports/2026-11-20T19-46-22.292Z-orc-warrior-646e2c9f`.

Weapon-specific contact and visual gameplay QA remain with the user. Refresh the game and instantiate a new Warrior to use its replacement template. Existing browser-local overrides are not erased. Local changes only; no push or deployment.

The concurrent water-fringing change is installed locally: wider/stronger corpse contact fringe, standing-unit leg contours, and walking exclusion. Focused checks and 203/203 combat regressions passed before this content import.
