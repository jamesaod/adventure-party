# From an illustration to a playable equipment set

## Source images on every revision

James's supplied source images are the visual target for every modeling revision. Reopen the relevant originals at each pass and compare each body directly with the closest matching views before accepting or advancing it. Check silhouette, proportions, transitions, drape and material detail. Record the source view, visible mismatch, change and remaining differences. Previous renders, generated turnarounds and numerical checks are secondary evidence and cannot replace this comparison. Follow James's explicit corrections where they differ from the source.


Use this sequence for the next set. The Sylvan elf is the worked example. Copy the [review sheet](SET_REVIEW.md) for each set. Keep the reference, matched captures, decisions and unresolved defects together. A later pass should be able to reproduce the decision without the chat.

## 1. Decide what belongs to the set

Start with the supplied art. If only one angle exists, make a front, back and two-profile turnaround as a working interpretation. Mark inferred details and resolve conflicts in favor of the original art and James’s corrections. Separate items by what the player can equip independently.

| Sylvan decision | How it affected the build |
|---|---|
| Heavy tunic, open V and close red collar | Used CC5 Tunic Sash as a construction guide. Removed invented lacing. Replaced the sash with a shaped belt and buckle. |
| Asymmetric shoulder wrap | Trace its high side, low side, folds and solid brooch in the front view. A symmetric cape can pass the rear view and still miss the design. |
| Quiver owns the diagonal strap | Hide the quiver. Its strap should disappear with it. |
| Turned leather boots and embroidered trim | Model the cuff, sole and silhouette. Put the embroidery, grain and fine wrinkles in textures. |
| Pointed ears and loose hair | Review the bare head first. Check that the ear tips stay readable under the hair. |

Record which details are unique to this design. The 2 cm cloak shell and 2× weight are Sylvan settings, not defaults for other fabrics.

## 2. Establish the camera and the two bodies first

1. Equip the matching base, save the body settings and freeze a neutral pose. Record the camera, projection, zoom, lighting, viewport and display sizes. Compare the same pose with and without the base silhouette.
2. Capture front, rear, profile and rear three-quarter at eye level. Add a separate gameplay capture. Check equal axis scales and matching source and display aspect ratios before judging width.
3. Fit one male and one female version under one set ID. Switch body twice and check that each torso, leg, boot and cloak selection returns correctly. Check both without hair or weapons.

**Why this comes first.** The old mosh pit displayed 1440 × 922 in 1280 × 720. That widened the image about 14% relative to its height. Looking down also shortens projected height. P gives a level inspection view. Never sculpt away a display error.

## 3. Build from the body outward

| Pass | Work | Check before moving on |
|---|---|---|
| Skin and rig | Reuse exposed skin from the matching body, including the V, forearms and legs. Preserve joint names, weights, normals and alignment. | Compare skin boundaries at the neck, wrists, cuffs and boot tops while bending. |
| Tunic | Fit shoulder and chest surfaces, then belt, sleeve and hem. Measure the widest hip level. Let fabric fall from there. | Side view at high knee lift and full backswing. The thigh should carry the front and side of the hem forward. Check for shorts showing through and a sharp centre wedge. |
| Boots | Fit the calf and ankle, then build the turned cuff, foot and sole. | Check heel lift, toe push-off, deep knee bend and clearance under the hem. |
| Cloak | Fit the inner surface to the dressed chest, shoulder and back. Place thickness outward. Attach the brooch after fitting the cloth. | Inspect edge-on for air gaps. Check both elbows at peak backswing. Spread pressure across folds without inflating the arm clearance. |
| Head and hair | Use the portrait workflow. Start with scalp and large shapes, add smaller locks, then shader detail. | Rotate the head with cloak on and off. Check temples, nape, ear tips and hair contact at both stride extremes. |

For Sylvan, [the builder](../scripts/build_sylvan.py) creates the fitted tunic and boot meshes, adapts FHead and FH13 for the female elf and generates the material maps. [The creator](../native/godot/creator/creator.gd) also changes fit, weights, skin, hair and materials at runtime. Inspect both sources before editing. The builder writes several assets together. Use a separate generator or explicit target for a new set. Preserve the working Sylvan assets.

**Review the plain shapes here.** If the profile is wrong, correct the fit before spending time on texture detail or baking animation.

## 4. Add surface detail where it survives gameplay zoom

Use shared, dyeable wool on the tunic and cloak when the art calls for the same fabric. Use leather colour variation, normals and roughness on the boot and cuff. Keep raised geometry where it changes the outline or creates visible depth. Inspect in sun and shade at creator and battlefield distances. Record changes to triangles, surface count, texture memory and draw calls separately.

## 5. Prove the live fit before baking

Use **Live cloth**. Save matching frames of stand, walk, run, jog, combat, a sudden stop and a 180° turn. Compare planted foot, high knee, arm backswing and recovery on each side. Inspect full speed and paused frames. Check fall directions and settled cloth against the [wardrobe test plan](CHARACTER_DETAIL_PASS.md).

| Symptom | First check |
|---|---|
| Hem gets longer with weight | Measure shoulder-to-hem strip lengths through the cycle. Separate mass and damping from the length constraint. |
| Cloak floats above a sleeve | Compare posed sleeve and body surfaces with the inner cloak. Look for duplicated clearance offsets. |
| Narrow upper back or a cuff pokes through | Check panel width and the sleeve’s elbow weight transition before adding collision padding. |
| Hair jumps when playback changes | Compare hair contact samples at the same animation phase. |
| Movement looks correct in the workshop only | Compare equipped IDs, body settings, camera and runtime material overrides in both paths. |

Change one cause at a time. Save the failing frame and reproduce it after the change. A new silhouette or solver change invalidates earlier motion comparisons.

## 6. Bake and measure

Bake after the live shape passes review. Share clip data by body, garment and animation. Keep each actor’s phase and dyes independent. Use live fallback for changed fit, abrupt motion, unsupported clips and final settling. Treat the current handoff as a switch and inspect for pops. Regenerate affected banks after geometry, rig, animation or solver edits. File presence alone cannot detect stale bakes.

Run the [inventory](../scripts/check_sylvan_assets.py) with `python scripts/check_sylvan_assets.py`. It reads the existing files without rebuilding. The current baseline is 7,594 female or 6,183 male tunic triangles and 7,200 boot triangles per fit. These counts exclude the cloak, head, hair and remaining body. Twelve Sylvan clips occupy 39,512,794 bytes on disk.

Use the [Godot commands and performance notes](CHARACTER_DETAIL_PASS.md) for baking, matched playback and transition checks. Follow the project’s running-game rule before any build. Compare identical poses, then test unscripted movement. Measure cold preparation separately from warm frames. In the original 48-unit test the selected elf took about 31 ms live. Replaying its cloak reduced the selected update to about 0.16 ms in the prototype. These measurements are specific to that scene and machine.

## 7. Verify the actual game path

Run the mixed 48-unit mosh pit with both fits visible. Select each fit, orbit, change gait, stop and switch characters. Record cached and live frame counts, mean FPS and p95 frame time. If the solver runs during steady movement, check animation identity, fit settings and motion thresholds. A render between movement ticks once triggered a false stop.

Verify the intended creator and combat paths independently. Mosh pit results cover the test scene. A packaged-game claim needs its own run. Record anything still unverified, especially custom fits, hair clipping, death variants, memory and live transition spikes. Update the review sheet and the reusable rule that would have caught each regression earlier.


## Shared skin and hair finishes

Use the matching base mesh for exposed skin. Route face, jaw, ears, neck, torso, hands, legs and feet through the shared skin finish. Preserve authored maps and keep lips, eyes and hardware separate. Apply strand detail to the hair, brows, braids and facial hair. Keep the original movement of each cut.

Compare light and dark dyes in fixed lighting. Turn the head and check the hairline, ear, jaw, neckline, cuffs and ankles for seams. Walk and run animated heads with and without headgear. Check highlights and clipping at portrait and gameplay distance, including a background unit. Record still-only portraits separately.

Run scripts/check_character_finishes.gd through the project Godot runner after closing the game. Check the log for errors and an empty failure list. Extend the face and special material cases when the catalog grows.

`node scripts/run-godot.mjs script (Resolve-Path scripts/check_character_finishes.gd).Path`

The check covers creator material assignments and motion flags. Inspect the rendered results separately. Combined legacy textures need region masks before applying these treatments.


## Layered armor checkpoint

Capture the current base in a fixed pose and measure chest, upper arm, waist and widest hip. Save the section data and camera settings. Construct the padding from these sections. Inspect front, side and rear overlays before deriving the outer shell from the fitted padding. Keep the original exposed skin. Never reskin a legacy outfit as the new base. Compare directly against each supplied view and note inferred details.

For linked mail, use a repeatable PBR tile with linear normal, metal and roughness data. Set pitch in millimetres along the actual surface. Measure both axes on curved panels, inspect the joining row and check mipmaps at gameplay distance. Record remaining distortion under motion separately. Check the open skirt, cuffs, waist and shoulder in walk, run and combat. Do not promote one body or an unreviewed preview.
