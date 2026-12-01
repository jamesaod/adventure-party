# Weapon texture comparison lab

Open /weapon-texture-lab.html on the local game server. Covers canonical weapon entries named 1.0. The original and reduced views share camera, lights, geometry and material parameters. All mapped textures are capped at the selected dimension with aspect ratio preserved and no upscaling. Browser canvas high-quality resampling creates disposable preview textures; original files are never rewritten. This preview is not a glTF Transform/Lanczos export; final production variants should be compared again after export.

Memory estimates use RGBA8 texels plus the complete mip pyramid, deduplicated by source and sampler/color-space settings. Estimates exclude geometry, render targets, decoded CPU images and driver overhead. The comparison holds both variants, and shows their combined texture estimate. Repeated instances can share textures. glTF packed metallic/roughness texture counts once. Saved per-weapon preferences are browser-local only and do not affect the game.

Sources consulted: https://threejs.org/manual/pages/textures.html and https://gltf-transform.dev/modules/functions/functions/textureCompress . Recommended production conversion is glTF Transform textureCompress with Sharp, explicit resize and geometry unchanged. WebP reduces transfer bytes; GPU-compressed KTX2 requires separate loader support.

Validation: Chrome headless loaded all five weapons at original, 512 and 128; no page errors; original memory equals baseline and reduced memory decreases. Screenshot inspected for matching geometry, materials and synchronized composition. Existing production models were not modified.
