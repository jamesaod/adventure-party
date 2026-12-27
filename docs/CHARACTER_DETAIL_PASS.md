# Character asset detail pass

Start with the [Sylvan equipment workflow](SYLVAN_WORKFLOW.md) and [review sheet](SET_REVIEW.md).


Use the Sylvan wool and folded boots as visual references. Preserve the Adventure Party silhouette and check readability at battlefield zoom before adding close-up detail. This is a proposed queue. Check off each item only after its captures and timings are recorded.

## Pinned experiment — bake cloth motion before scene entry

- [ ] Prepare shared walk and run cycles per body, garment and fit during loading. Reuse existing samples when available. Invalidate them when the mesh, rig, animation, cloth settings or solver changes.
- [ ] Start each unit at its own animation phase. Blend into live cloth for close inspection, sharp turns, impacts and falls. Check the transition for popping and intersections at the sleeves, hips and knees.
- [ ] Compare cold and warm load time, peak memory, live solver time, FPS and 95th percentile frame time in the 48-unit mosh pit with one and twelve Sylvan outfits. Keep the camera and motion seed fixed. Report cached and live actors separately.

Baseline from the development mosh pit on an RTX 3070, 48 roaming units with a fixed camera and seeded roster. The selected unit used the live creator update. Other Sylvan cloaks replayed sampled cycles. Each selection ran for four seconds after warm-up.

| Sylvan outfits | Selected Sylvan FPS | Selected Rowan FPS | Reselect Sylvan FPS | Selected Sylvan update |
|---|---:|---:|---:|---:|
| 12 | 21.8 | 73.6 | 22.9 | 31.0–31.7 ms |
| 1 | 22.4 | 75.0 | 22.7 | 30.8–31.3 ms |

The timer covers the full selected character update. Profile the cloak and hair separately before attributing cost to either. A single moving unit with 47 stationary units still needs its own measurement.

## Sylvan playback in Godot

Default Sylvan fits at weight 2 use shared, phase-indexed cloak meshes and hair contacts for Stand, Walk, Jog, Run, Combat and the first 78 percent of Death. The final fall, rapid turns, stops, clip changes, nonstandard weights and altered fits use the live solver. Use **Live cloth** in the creator for forced live comparisons. The baked path uses nearest-frame sampling. It cannot model arbitrary impacts or additional animation names.

Regenerate all 12 clip files after changing the base bodies, animation tracks, fit, tunic, or cloak solver. With the game closed, run the following from the repository root in PowerShell using the project Node executable.

```powershell
node scripts/run-godot.mjs script (Resolve-Path scripts/bake_sylvan.gd).Path (Resolve-Path native/godot/creator).Path
node scripts/run-godot.mjs script (Resolve-Path scripts/compare_sylvan.gd).Path (Resolve-Path .local).Path
```

Run `scripts/check_sylvan_transitions.gd` with the same runner to check both bodies. All boolean results should be true. FIXED TICK exercises 60 movement ticks per second at 75 rendered frames per second. STOP verifies sustained rest triggers the live response.

Check for twelve BAKED records, then eight CAPTURE records. Mode 0 forces live and mode 1 uses the cache. Check the frame counters for unexpected fallbacks. The comparison samples 40 walk and 28 run phases twice, first from the rear quarter and then in profile. On the development RTX 3070, warmed character updates measured 28.49–30.25 ms live and 0.20–0.23 ms cached. This excludes cold loading and rendering. The compressed clip files total 39.5 MB on disk. Decoded clips and renderer meshes remain shared for the session.

## Processing order

| Priority | Assets | Work | Acceptance check |
|---|---|---|---|
| 1 | Base bodies, heads, hands and feet | Share one small mipmapped complexion texture. Keep dye controls. Blend only coincident skin normals. | Compare light, medium and dark swatches at neck, ears, wrists and knees. Check for grain swimming under movement. |
| 2 | Basic, Field, Laced Tunic, Briar | Reuse a linen or wool sample with separate dye and trim masks. Put stitches in texture. | Cuffs clear arms and wrists. Skin comes from the matching base. Neckline stays clean with hair and cape equipped. |
| 3 | Riding boots, gloves, belts, pouches and straps | Adapt the folded boot leather grain and roughness. Add wear at creases and holes with a mask. | Leather bends naturally at ankle, elbow and hand. Buckles read as metal under moving light. |
| 4 | Standard mantle and wizard mantle, robe and hat | Scale wool to garment size. Keep broad folds in the silhouette and fine weave in shading. | Pinned shoulders, fixed length, heel clearance, no shelf after collapse. Check hat and beard. |
| 5 | Dress, SlitDress, Tartan and Briar skirt | Share weave, keep pattern alignment through pleats and use masks for borders. | Check widest hip contact, hem clearance, knee lifts, crossed legs and turns. |
| 6 | Padded, Leather, Studded, Brigandine and Rowan | Separate quilt, hide and metal response. Use baked stitch and rivet detail except at silhouette edges. | Confirm shoulder reach and overlapping plates during attacks. No glitter at field scale. |
| 7 | Short cuts, waves, ponytails and braids | Group by length. Soften normals within locks, retain part lines and use restrained highlights. | Crown follows head. Tips lag, settle and clear cheeks, collar, cloak and helmets. |
| 8 | Weapons, shields and quivers | Reuse wood, leather and metal materials. Keep diagonal straps with the equipped item. | Verify grip, stow, draw, shoulder clearance and equipment swaps. |

## Repeat for each batch

1. Record the asset ID, existing material slots, triangles, texture memory, draw calls and baseline frame times. Capture front, profile, rear and three-quarter views with fixed camera, pose and lighting.
2. Compare each supported fit with its matching base in the same pose and proportions. For skirts, locate the widest hip before deciding where fabric falls free. Keep male and female armor variants under the same equipment identity.
3. Start with shared maps and existing surfaces. Prefer one dyeable material per existing slot, no added passes and no extra triangles. Add geometry only for a visible silhouette or joint problem. Check UV density, mipmaps, roughness and color in daylight and shade.
4. In Godot inspect stand, walk, jog, run, 180-degree turn, sudden stop and combat. Review rear arm swing and hair tips frame by frame. For cloth, record longest shoulder-to-hem strip, minimum floor clearance and final motion. Check both face-up and face-down falls across all 54 applicable cases.
5. Run the 48-unit mixed mosh pit with the changed item actually equipped. Record count of live and cached garments, resolution, GPU, mean FPS and p95 frame time for idle and roaming. Compare matched runs with the same seed, camera and frame cap. Test live cloth separately with 4, 8 and 12 actors.
6. Save comparisons and outstanding defects. Verify the character creator and gameplay select the same assets, then repeat the checks after packaging when a build is requested.

## Standard mantle and wizard cloth

Run these separately with the preview closed. The bake writes 24 compressed files for both bodies. Rebuild after a base, rig, animation, material layout or solver change. Wizard robe and cloak share a sample index. Standard mantle over a long skirt and wizard robes with unmatched footwear use live fitting. The Live cloth switch forces live simulation on the selected character.

```powershell
node scripts/run-godot.mjs script (Resolve-Path scripts/bake_wardrobe.gd).Path (Resolve-Path native/godot/creator).Path
node scripts/run-godot.mjs script (Resolve-Path scripts/check_wardrobe.gd).Path (Resolve-Path native/godot/creator).Path
node scripts/run-godot.mjs script (Resolve-Path scripts/wardrobe_mosh.gd).Path (Resolve-Path .local).Path
```

The check compares every thirteenth vertex at 40 walk and 28 run phases after one warmup cycle. Other actions only check that playback starts. Their initial live pose can differ from a warmed cycle. The mixed mosh pit uses sampled movement on background characters and the hybrid path on the selected character. Use P to inspect at eye level, F to leave focus, and left or right to change units. Check source and window pixel sizes in the log before judging proportions.


## Shared skin and hair finishes

Use the matching base mesh for exposed skin. Route face, jaw, ears, neck, torso, hands, legs and feet through the shared skin finish. Preserve authored maps and keep lips, eyes and hardware separate. Apply strand detail to the hair, brows, braids and facial hair. Keep the original movement of each cut.

Compare light and dark dyes in fixed lighting. Turn the head and check the hairline, ear, jaw, neckline, cuffs and ankles for seams. Walk and run animated heads with and without headgear. Check highlights and clipping at portrait and gameplay distance, including a background unit. Record still-only portraits separately.

Run scripts/check_character_finishes.gd through the project Godot runner after closing the game. Check the log for errors and an empty failure list. Extend the face and special material cases when the catalog grows.

`node scripts/run-godot.mjs script (Resolve-Path scripts/check_character_finishes.gd).Path`

The check covers creator material assignments and motion flags. Inspect the rendered results separately. Combined legacy textures need region masks before applying these treatments.
