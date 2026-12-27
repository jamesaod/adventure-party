shader_type fog;
global uniform sampler2D combat_cloud_mask;
global uniform vec2 combat_cloud_drift;
global uniform vec3 combat_cloud_sun;
global uniform bool combat_cloud_enabled;
uniform float strength = 0.45;
void fog() {
 // Same sun-line projection and drift as cloud_light.gdshaderinc.
 vec2 ground = WORLD_POSITION.xz - combat_cloud_sun.xz * WORLD_POSITION.y / max(combat_cloud_sun.y, 0.12);
 vec2 uv = ground / 256.0 + 0.5 + combat_cloud_drift;
 float transmission = texture(combat_cloud_mask, clamp(uv, vec2(0.001), vec2(0.999))).r;
 float bounds = smoothstep(0.0, 0.02, min(min(uv.x, uv.y), min(1.0-uv.x, 1.0-uv.y)));
 float height_fade = smoothstep(-0.5, 1.0, WORLD_POSITION.y) * (1.0-smoothstep(12.0, 24.0, WORLD_POSITION.y));
 DENSITY = combat_cloud_enabled ? 0.008 * strength * height_fade * bounds : 0.0;
 // Native volumetric lighting supplies sun color, depth occlusion and scene shadows.
 // Cloud transmission modulates scattering, not a separately animated noise field.
 ALBEDO = vec3(transmission);
 EMISSION = vec3(0.0);
}
