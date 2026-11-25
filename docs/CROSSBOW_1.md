# 1.0 Light Crossbow and Crossbow Bolt — 2026-11-23

Light Crossbow: 1,007 source triangles, unchanged; one supplied 2048px base-color map, runtime 128px. Normalized stock axis +Y, rear at zero, front stirrup at one. Provisional 34-inch stock length from supplied chart. Existing direct-fire profile, explicit crossbow-light missile rules (1d4+1 vs S/M and L), adjustable right-hand grip. No published MOB loadout changed. Animated string/reload and per-model grip validation remain outstanding; the supplied mesh has no bowstring.

Crossbow Bolt: 91,758 source triangles, unchanged. Supplied base-color, normal, metallic and roughness maps; packed runtime maps capped at 128px. Tail at Y=0, tip at Y=1. Registered for inventory/texture-lab inspection, NOT connected to projectile rendering. Obtain a low-poly remesh before deployment; texture reduction does not reduce geometry. Provisional 16-inch length.

Rebuild: Blender --factory-startup -b --python scripts/convert-crossbow-1.py -- . then scripts/reduce-weapon-textures.py and refresh js/weapon-texture-reduction.mjs from its JSON report. Original ZIPs reside in the Proton full repository backup under each assets/source-equipment/<id>/source.zip; converter currently points to the original Downloads files. Keep source hashes in provenance.json.

Validation: item-catalog regression passed; both original GLBs loaded in the texture lab and produced 128px previews with no browser errors. Crossbow present in STUDIO_WEAPONS. User visual/grip acceptance pending. Proton copies hash-verified locally; cloud sync unverified. No Git push performed.
