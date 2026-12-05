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
#include "res://tree_wind.gdshaderinc"
#include "res://foliage_palette.gdshaderinc"
void vertex(){vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;vec3 wn=normalize(transpose(inverse(mat3(MODEL_MATRIX)))*NORMAL);NORMAL=normalize(transpose(mat3(MODEL_MATRIX))*tree_wind_normal(wp,wn,TIME));VERTEX=(inverse(MODEL_MATRIX)*vec4(tree_wind((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,TIME),1.0)).xyz;}
void fragment(){
 vec4 leaf=texture(albedo_map,UV)*albedo_tint;
 ALBEDO=balanced_canopy_green(leaf.rgb);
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
