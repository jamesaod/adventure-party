shader_type spatial;
render_mode cull_disabled, diffuse_burley, alpha_to_coverage;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal=false;
uniform float normal_strength=1.0;
uniform float alpha_cutoff=0.35;
uniform float roughness=0.9;
uniform float specular=0.5;
void fragment(){
 vec4 leaf=texture(albedo_map,UV)*albedo_tint;
 ALBEDO=leaf.rgb;
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=alpha_cutoff;
 ALPHA_ANTIALIASING_EDGE=max(0.0,alpha_cutoff-0.02);
 ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(albedo_map,0));
 if(!FRONT_FACING)NORMAL=-NORMAL;
 if(has_normal){NORMAL_MAP=texture(normal_map,UV).rgb;NORMAL_MAP_DEPTH=normal_strength;}
 ROUGHNESS=roughness;SPECULAR=specular;METALLIC=0.0;
 // Generated COLOR contains browser radial exposure, not authored SpeedTree AO.
 // Do not apply that synthetic darkening or emissive fill to these materials.
}
