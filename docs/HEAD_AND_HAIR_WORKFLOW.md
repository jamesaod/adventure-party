# Adventure Party head and hair workflow

At the start of a new head, hairstyle or beard, and when a revision resumes, remind James that this workflow applies. Link this guide, identify the current step and name the reference needed. Continue from the last approved step. An existing model can enter at step 5. For a color or fit change, revisit the relevant source and resume at step 6 or 7.

Start a [review sheet](HEAD_AND_HAIR_REVIEW.md) for each character. Keep the original packages intact and save the first placement before local fitting. Use the same sheet through gameplay review.

## Asset targets

| Separate part | Target triangles | Per exported texture |
| --- | ---: | ---: |
| Head | 3,000 | 256 × 256 |
| Hair | 3,000 | 256 × 256 |
| Beard including moustache | 1,000–1,500 | 256 × 256 |

These are targets for new assets. Record actual exported triangles separately from vertex counts and explain deviations. The beard target is **provisional** until the first beard passes fitting and motion review.

## Steps

1. **Generate a four-view portrait in Codex.** Supply [Scarlett’s original four-view sheet](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/Scarlett_FourView_Symmetric.png) directly as the fixed style image for every generation and revision. Use the character’s own original references for identity, anatomy and hairstyle. James prefers **front, back, left, right** for every input set. Arrange front and back across the top, then true left-facing and right-facing profiles below. Use Scarlett for style regardless of the older layout. Keep optional three-quarter studies separate. Use consistent soft neutral light, framing and scale.
2. **Review the master portrait with James.** Check likeness, proportions, expression, skin finish, hairline, part, color and silhouette. Match any beard to the broad faceted style of the hair and check its outline around the mouth and jaw. Keep the approved sheet as the color and style reference. Reopen James’s original images on every pass and follow his corrections.
3. **Prepare eight independent images, or twelve with a beard.** Make four matching bald views showing ears and neck, and four matching hair-only views. Use front, back, left and right for each set. Match scale, eye line and framing to the approved master. Preserve the part, fringe and ear coverage on their correct sides by rotating the head. Never mirror a hair profile. Name each PNG by asset and direction. Verify that the hair has a hollow skull cavity, an open underside and tapered tips. Exclude any face, neck, mannequin or flat closing disk. For a beard, use a clean-shaven bald head and add four standalone beard views including the moustache. Keep the cheek and jaw contact surfaces hollow and the mouth opening clear. Verify the sideburn boundary across both pieces.
4. **Generate the head and face in Meshy and standalone hair in Tripo3D.** Use the approved bald views in Meshy, retaining brows, lashes, ears and neck. Use only the hair views in the hair run in Tripo3D. Generate the beard separately from its own four images. Keep the shaded inner surface of the back hair visible through the face opening wherever the hairstyle covers the nape. Match each PNG to its corresponding view by orientation, independently of upload order. Inspect the underside, hairline, ears and back before export. Confirm the scope of any external upload or paid run with James.
5. **Bring each asset back to Codex.** Export a textured FBX ZIP or GLB with all maps from each service. Verify UVs and base color on import. STL is useful for geometry review only. Record triangle counts, dimensions, texture sizes and material channels before editing.
6. **Optimize the head first, then fit the other pieces in Blender.** Record units, axes, centerline and eye line. Measure bare crown to chin, skull width and depth against the matching base. Record each part’s initial uniform scale. Preserve facial proportions, UVs, lashes and the neck boundary. Finish head reduction and rebaking before fitting the hair or beard. Recheck the bare face against the originals. Any later change to the skull or jaw requires a fresh fit check.
   - Remove stray geometry, hidden heads and closing disks. Save the initial placement on the optimized head. Use the forehead, temples, both ears, crown and nape as landmarks. Check each ear arch from its own side. Adjust the local width, height and depth of the arches, hairline, locks and bun independently. Preserve the intended coverage and volume above the ears.
   - Fit the beard around the cheeks, jaw and chin with clearance for the lips. Check sideburns with and without hair. After each reduction and final adjustment, run the [geometry and export checks](#geometry-and-export-checks).
7. **Match the artwork.** Follow the [original artwork shading pass](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/AI_FACE_HAIR.md#shading-from-the-original-artwork) on every new or revised asset. Record source regions, sRGB swatches and linear luminance percentiles for hair, skin and lips separately. Shape shadows around the locks and facial planes while preserving dyes, clear skin and neck continuity. Inspect the inside of the part and both temples from oblique angles. Close any gaps on the hair itself and compare before and after in Godot using identical light, dyes, camera and pose. Apply the [faceted hair volume check](#faceted-hair-volume) at every revision, including imports and combat assembly. Smooth uneven skin shading separately. Protect eyes, brows and lips. Sample the hair separately in all four approved source views, excluding skin and background. Record shadow, midtone and highlight samples by view for each hair or beard piece. Use them to recolor the locks while preserving light and dark detail for dyeing. Compare the rendered result with the originals under consistent light. Record differences.
8. **Prepare the Godot assets.** Measure the current matching body in bind pose. Fit and bind the neck through the head, neck and chest. Keep the fitted pieces in the head coordinate frame. Preserve independent selection and dye control for the head, hair and optional beard. Repeat the export checks after binding or rebaking. Preserve existing save IDs. Generate combat remaps for faces only. Use the same fitted portrait hair mesh in the creator, combat preview and assembled units, including tied and tucked styles. Budget the full cut for combat and measure crowded scenes before accepting expensive styles.
9. **Review in Character Creator.** Follow the [routine checks](#routine-checks) once per candidate. Keep the [picker conventions](#picker-conventions) when adding choices.
10. **Show the six-picture combat comparison.** Use the [combat sheet](#six-picture-combat-comparison) for the final candidate. Record visible issues and untested cases in the [review sheet](HEAD_AND_HAIR_REVIEW.md#combat-evidence). Get James’s review before changing defaults.

## Routine checks

- **Fit.** Reopen the original references. Check the changed parts against the matching base, including the front, back and both profiles, bare and fitted where relevant. Inspect ear clearance, scalp, nape, lips and sideburns. Keep the matte hair and export checks from steps 6–8. Reuse unchanged measurements and comparisons from the same approved assets.
- **Creator.** Select the new parts independently. Try one alternate pairing, toggle a new beard off and on, and check that the active dyes stay put. Inspect the exposed neck and hairline through a walk, jog and combat stance. Check for clipping, flicker and delayed hair motion. Use the same session for the four matching Godot views and a quick look at the combat preview.
- **Shared finishes.** Run [check_character_finishes.gd](../scripts/check_character_finishes.gd) across both bodies for every head, hairstyle or outfit change. Include beard changes. Check the result once per revision across the batch.
- **Handoff.** Capture the final candidates together where possible. Send the six-picture sheet and one normal-distance frame. Reuse this pass for gameplay evidence. Repeat only affected checks after fixes and refresh any images that no longer match the delivered assets.

## Six-picture combat comparison

Use the [Crown and Chiseled sheet](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/BraidedAndBearded/Game/Combat/Closeups.png) as the layout example. Capture the actual equipped characters in one Godot encounter with their combat meshes active. Keep the creator preview separate.

| Row | Front three-quarter | Profile | Rear three-quarter |
| --- | --- | --- | --- |
| Top | Character A, face and hairline | Temple, ear and beard join | Crown, braid and nape |
| Bottom | Character B, same angle | Same side and framing | Same rear angle |

For one character, use the bottom row for the **same character from the opposite side**. If reviewing a specific correction, a matched before-and-after pair of rows also works. Label the rows and identify the side shown. Keep scale, lighting, pose and camera elevation consistent down each column. Remove helmets and keep other actors and weapons clear of the face. Check both sides even when only one appears on the sheet.

Also save [one uncropped gameplay view](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/BraidedAndBearded/Game/Combat/GameplayHUD.png) at the normal camera angle and zoom. Watch a short movement at that distance. Use temporary characters and leave saves and default rosters unchanged. No attack rolls, kills, damage checks or performance benchmarks are needed for a routine visual review. If live capture is blocked, mark it untested.

## When to expand testing

Run only the rows that apply. Use the same session and evidence for overlapping checks.

| Change or symptom | Extra checks |
| --- | --- |
| New head, revised neck fit, binding or body opening | Follow [head and neck fitting](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/HEAD_NECK_FITTING.md) at steps 8–9. Include the bare seam, neck and shoulder extremes, collars, headwear and moving poses. |
| New face, complexion, lip mask or shader | Run the [lip and skin comparison](#lip-color-and-skin-tone-checks-for-steps-7-and-9). Reuse the approved face check for hair-only revisions. |
| Roster, picker, dye or profile logic | Run [the picker check](../scripts/check_character_pickers.gd). Verify affected IDs, body swaps and profile round trips in memory. |
| Combat remap, skeleton, socket, attachment or assembly changes | Run the relevant [detail](../scripts/check_character_detail.gd) and [assembly](../scripts/check_character_assembly.gd) checks. Exercise affected movement and attacks in the same encounter if the live binding or animation path changed. |
| Long or loose hair, clipping, visible lag or rendering regression | Reproduce with the affected gait, gear, pose and camera. Compare creator and combat views. Measure frame cost for expensive styles or a suspected slowdown. |

If James requests a deeper test, include it. Record why each extra check ran and what failed. Keep unresolved issues visible.

## Picker conventions

Step 9 includes a side-by-side check of every female and male head card in the packaged creator. Render the fitted portrait without hair, beard or equipment. Use the same paused pose, upright orthographic camera, 15° yaw toward viewer right and creator lights for the whole strip. Frame each head at the same apparent size with level eyes, 7–10 pixels above the crown and a straight neck crop at row 116 of a 128-pixel transparent square. Exclude the shoulder line and any sloping neck seam. Adjust camera framing only, never mirror the portrait. Check the cards on both selected and unselected backgrounds.

Regenerate the complete head strip with the workspace script `outputs/Rowan/HeadMix/CreatorQA/render_picker.gd`. Review `FinalCards.png` against the source views, then install it as `native/godot/creator/HeadCards.bin` (PNG bytes). Match the explicit ID mapping in `make_strip`. Leave the separate hair and beard atlases in place.

Keep independent horizontal thumbnail rows with arrows at both ends. Show up to four cards per row, with bald heads above standalone hair and a separate beard row where supported. Keep names and IDs in headings and tooltips. Preserve thumbnail-only selection, stable saved IDs and display order. Browsing leaves the selection intact. The active Hair Color swatch carries across cuts, heads and outfits. Preserve existing bald profiles without adding a standalone Bald button or preset grid.

## Geometry and export checks

1. Check each reduced mesh for self-intersections. Test head against hair, head against beard and hair against beard wherever present. Inspect any hits, exposed scalp, floating edges and unintended gaps around the ears, lips and nape. Correct visible clipping and document intentional hidden contact separately.
2. Export separate GLBs sharing the same origin, axes and scale. Reimport those files together in a clean scene without realigning them. Verify transforms, triangle counts, UVs, texture dimensions, materials and shading. Repeat the intersection and clearance checks on the reimported meshes.
3. Complete the [matched comparison](HEAD_AND_HAIR_REVIEW.md#comparison-images) for every character. Keep static fit, Godot motion and actual gameplay results separate. Mark missing evidence as untested.

## Faceted hair volume

Use [the original Scarlett four-view](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/Scarlett_FourView_Symmetric.png) as the style standard for the **3D hair volume** of every cut. Use each character’s own references for the silhouette, color, part, hairline, ear coverage, length and direction of the locks.

- **Reference and hair-only inputs.** Ask for broad angular planes that turn with each lock from the crown through the temples, fringe, back and tapered ends. Keep highlights restrained and matte. Preserve those shapes in the four hair-only views.
- **Model and fit.** Shape the main masses first. Group planes along the sweep of the locks, breaking the surface at ridges and bends. If imported shading rounds off the ridges, blend smooth and face normals selectively along the locks. Correct the geometry wherever the silhouette is wrong. Inspect hair and any beard separately from front, back and both profiles with a single matte color and textures disabled. The planes must still read when rotated. Rework a smooth cap, painted-only facets or a field of noisy triangles before texturing. Keep the face shading finer and independent.
- **Portrait and combat review.** Compare front, back and both profiles with the character sheet and Scarlett under fixed lighting. Check the part, silhouette, ear tuck and tips after fitting and combat assembly. Show a matched before and after. Check motion for flickering edges and lost lock shapes at gameplay distance. Record any remaining mismatch.

## Lip color and skin tone checks for steps 7 and 9

Honey exposed a defect on dark skin. Preserving a rectangular patch of the original face texture left a pale box around the lips. Check every new face for this before accepting it.

- For a painted face, derive a soft lip mask from the **undyed** lip pigment. In [Honey’s skin shader](../native/godot/creator/honey_skin.gdshader), red and blue relative to green identify the rose pigment. A feathered mouth region excludes other features. Calibrate it for the new atlas. Never protect the whole region from the skin dye.
- Tint only that mask, the modeled lip surfaces or the procedural lip border. Preserve the mouth crease, upper and lower lip shading and texture. Surrounding skin must take the full complexion change. Keep Natural as the original appearance for existing profiles.
- Hold hair, pose, framing and light fixed. Inspect all ten skin tones, especially the darkest, with Natural and a contrasting lip color. Check the corners, skin above the lip and chin for a box, halo or spill at portrait and gameplay distance. Switch faces, change skin and reload a profile to verify the colors remain independent. Save a comparison sheet and record any defects.

## Supporting instructions

Use the [generation guide](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/AI_FACE_HAIR.md) and [portrait workflow](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/outputs/Rowan/PORTRAIT_WORKFLOW.md) for the existing asset, fitting and validation procedures. Follow the [character coordination board](C:/Users/james/OneDrive/Documents/ChatGPT/_Adventure%20Party%20Development_/CHARACTER_COORDINATION.md) and running-game rules before preparing, launching or packaging Godot.
