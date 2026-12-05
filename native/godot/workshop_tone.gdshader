shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 tone = vec3(0.0,1.0,1.0);
uniform vec3 uv_scale=vec3(1.0);
uniform vec3 uv_offset=vec3(0.0);
uniform bool vertex_color=false;
uniform bool vertex_srgb=false;
uniform float roughness_value=1.0;
uniform float metallic_value=0.0;
uniform float specular_value=0.5;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D metallic_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 roughness_channel=vec4(1.0,0.0,0.0,0.0);
uniform vec4 metallic_channel=vec4(1.0,0.0,0.0,0.0);
uniform bool normal_enabled=false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform float normal_depth=1.0;
uniform bool ao_enabled=false;
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 ao_channel=vec4(1.0,0.0,0.0,0.0);
uniform float ao_light=0.0;
uniform bool emission_enabled=false;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy=1.0;
uniform bool emission_multiply=false;
uniform float cutoff=0.5;
void vertex(){
 UV=UV*uv_scale.xy+uv_offset.xy;
 if(vertex_srgb)COLOR.rgb=mix(COLOR.rgb/12.92,pow((COLOR.rgb+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),COLOR.rgb));
}
void fragment(){
 vec4 color=base_color*texture(base_map,UV);
 if(vertex_color)color*=COLOR;
 // Exact original workshop-model-appearance.mjs diffuse-color transform.
 float c=cos(tone.x),s=sin(tone.x);vec3 rgb=color.rgb;
 color.rgb=vec3(
 dot(rgb,vec3(.213+.787*c-.213*s,.715-.715*c-.715*s,.072-.072*c+.928*s)),
 dot(rgb,vec3(.213-.213*c+.143*s,.715+.285*c+.140*s,.072-.072*c-.283*s)),
 dot(rgb,vec3(.213-.213*c-.787*s,.715-.715*c+.715*s,.072+.928*c+.072*s)));
 ALBEDO=max(vec3(0.0),(color.rgb-.5)*tone.y+.5)*tone.z;
 ROUGHNESS=roughness_value*dot(texture(roughness_map,UV),roughness_channel);
 METALLIC=metallic_value*dot(texture(metallic_map,UV),metallic_channel);
 SPECULAR=specular_value;
 if(normal_enabled){NORMAL_MAP=texture(normal_map,UV).rgb;NORMAL_MAP_DEPTH=normal_depth;}
 if(ao_enabled){AO=dot(texture(ao_map,UV),ao_channel);AO_LIGHT_AFFECT=ao_light;}
 if(emission_enabled){vec3 e=texture(emission_map,UV).rgb;EMISSION=(emission_multiply?e*emission_color:e+emission_color)*emission_energy;}
 // ALPHA_MODE
}
