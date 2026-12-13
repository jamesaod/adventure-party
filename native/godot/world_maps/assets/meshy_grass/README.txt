Clover Field — preserved original five-map set.
User-supplied grass trial, 2026-12-10

Source files copied unchanged from H:/Downloads:
albedo.png = Meshy_AI_Dragonlance_Grass_Wider_Field.png
normal.png = Meshy_AI_Grass_Normal_Map.png
roughness.png = Meshy_AI_Grass_Roughness_Map.png
height.png = Meshy_AI_Grass_Height_Map.png
ao.png = Meshy_AI_Grass_AO_Map.png

All maps 1024x1024. Color is sampled as sRGB; other maps as linear data.
Lossless RGB import with mipmaps and anisotropic filtering. No normal-channel
compression or automatic green-channel inversion. Normal/height gradients agree.

Select Grass: Meshy PBR trial in the texture dropdown. Original restores the
approved combat material. New maps cover grass ground and the grassy bank blend;
blades sample the supplied albedo to blend with the ground. Rocks, soil, water,
combat lighting and mesh geometry retain the approved baseline.

Height uses parallax with one inch of total relief, not vertex displacement.
Normal strength 1.0; supplied roughness remapped into 0.85-1.0 for matte grass;
grass specular 0.08. AO strength 0.35 to avoid
multiplying the painted shadows at full strength. These are isolated material
settings in grass_pbr.gdshaderinc, not changes to lighting.

Texture scale revision: 2x UV repetition in both directions (details half as large).
All five ground/bank maps and blade color sampling use the same scale.
Blade geometry, terrain geometry, and Original material scale are unchanged.
