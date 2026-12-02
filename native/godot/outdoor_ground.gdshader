shader_type spatial;
render_mode cull_disabled;
#include "res://water_depth.gdshaderinc"
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform sampler2D wear_map : filter_linear, repeat_disable;
varying vec2 ground_position;
void vertex(){ground_position=VERTEX.xz;}
void fragment(){
 vec2 state=texture(channel,(ground_position-stream_bounds.xy)/stream_bounds.zw).rg;
 float bank_wetness=max(smoothstep(0.0,0.14,state.r),smoothstep(0.0,0.02,state.g));
 float wear=bank_wetness;
 wear=max(wear,texture(wear_map,(ground_position+64.0)/128.0).r);
 vec3 soil_color=texture(soil,ground_position/3.0).rgb;
 vec3 dry_ground=mix(texture(grass,ground_position/3.0).rgb,soil_color,wear);
 // Permanent stream wetness uses the browser bank mask, independent of rainfall.
 vec3 wet_soil=soil_color*(1.0-bank_wetness*0.36);
 wet_soil=mix(wet_soil,wet_soil*vec3(0.84,0.78,0.66),smoothstep(0.55,0.95,bank_wetness)*0.25);
 ALBEDO=mix(texture(grass,ground_position/3.0).rgb,wet_soil,wear);
 // Preserve bed detail and use the same linear absorption as submerged actors.
 float pool=smoothstep(0.0,0.02,state.g);
 vec3 wet_bed=wet_soil*0.45*water_depth_multiplier(state.g);
 ALBEDO=mix(ALBEDO,wet_bed,pool);
 ROUGHNESS=0.95;
}

