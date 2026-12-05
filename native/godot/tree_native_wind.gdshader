shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "res://tree_wind.gdshaderinc"
#include "res://foliage_palette.gdshaderinc"
uniform sampler2D albedo_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 albedo_tint:source_color=vec4(1.0);
uniform bool has_albedo=true;
uniform sampler2D normal_map:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float normal_strength=0.0;
uniform float roughness=1.0;
uniform float metallic=0.0;
uniform float specular=0.3;
uniform float alpha_cutoff=0.0;
uniform vec4 backlight_tint:source_color=vec4(0.0);
uniform sampler2D ao_map:filter_linear_mipmap_anisotropic,repeat_enable;
uniform bool has_ao=false;
void vertex(){vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;vec3 wn=normalize(transpose(inverse(mat3(MODEL_MATRIX)))*NORMAL);NORMAL=normalize(transpose(mat3(MODEL_MATRIX))*tree_wind_normal(wp,wn,TIME));VERTEX=(inverse(MODEL_MATRIX)*vec4(tree_wind((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,TIME),1.0)).xyz;}
void fragment(){
 vec4 color=albedo_tint*(has_albedo?texture(albedo_map,UV):vec4(1.0));
 if(alpha_cutoff>0.0)color.rgb=balanced_canopy_green(color.rgb);
 ALBEDO=color.rgb;ROUGHNESS=roughness;METALLIC=metallic;SPECULAR=specular;
 ALPHA=color.a;ALPHA_SCISSOR_THRESHOLD=max(0.001,alpha_cutoff);
 ALPHA_ANTIALIASING_EDGE=max(0.0,alpha_cutoff-0.02);
 ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(albedo_map,0));
 if(normal_strength>0.0){NORMAL_MAP=texture(normal_map,UV).rgb;NORMAL_MAP_DEPTH=normal_strength;}
 BACKLIGHT=backlight_tint.rgb*(has_albedo?texture(albedo_map,UV).rgb:vec3(1.0));
 if(alpha_cutoff>0.0)BACKLIGHT=balanced_canopy_green(BACKLIGHT);
 if(has_ao)AO=texture(ao_map,UV).r;
}
