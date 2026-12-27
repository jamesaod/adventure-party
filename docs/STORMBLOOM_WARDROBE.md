# Stormbloom residents

Run Stormbloom Wardrobe.cmd in the active local repository. Choose one of 16 residents, change the five garment slots and palette, and drag to rotate or wheel to zoom. Shuffle changes only clothes and colors. Reset restores the selected resident. Walk and Idle preview the two included clips.

Export dressed GLB produces a separate self-contained animated asset in .local/storm-folk named by base, five option indices and palette. Re-exporting that recipe replaces its generated file. Each of the 16 named GLBs contains the default look. F-wardrobe.glb and M-wardrobe.glb are source libraries with overlapping pieces for programmatic selection, not dressed models. The local catalog lists options and hex swatches in order of outer cloth, lining, lower fabric, leather, trim, metal and footwear. Custom exports use the same fitted pattern generator as the viewer. The Godot runtime loader explicitly enables vertex colors on the mesh material. Enable vertex color as albedo if importing manually into a scene where the model appears white.

## Reproduction

- Use Node 24 and the existing pinned GodotJS 4.7.2 development tree. Check Adventure Party is closed before building. No redirected or parallel builds.
- Source of the fitted clothing and the 16 character recipes is scripts/storm-folk.mjs. The native preview and regression runner is native/godot/storm_wardrobe.gd in the normal generated project. The launcher supplies AP_FOLK and AP_FOLK_NODE.
- Run node scripts/storm-folk.mjs for all bases and both libraries. The --diagnostic option generates the two fit subjects and a two-person catalog, so always finish by regenerating the full set. A single independent export is available through node scripts/storm-folk.mjs --fit F05 12411 Teal.
- The kit uses local licensed SIDEKICK Starter heads, hair, hands and skeletons with newly constructed garment meshes. Retargeted Idle and Walk use the project's existing Quaternius animation donors. Keep the assets and exports within the licensed project. No public redistribution.
- In the usual launcher environment pass -- --folk-check for contact sheets, -- --folk-ui-check for the Rowan export smoke test or -- --folk-street for a temporary market render. The latter does not save or populate the normal city.
- Checked two neutral rigs, hands, test curls, idle, gait and the final GLB round trips with up to four bone influences and eight time samples on each clip. Adjusted apron, knee clearance and tunic overlaps during review. The final Godot test exercises 96 outfit assemblies and renders a sample of alternate combinations. The garments use skeletal weighting, without a cloth simulation. Extreme poses and every combination have not been visually tested.

