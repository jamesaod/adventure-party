shader_type spatial;
render_mode cull_disabled;
#include "res://world_maps/streams/water_foam.gdshaderinc"
#include "res://world_maps/streams/water_impulses.gdshaderinc"
uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D contact_map : filter_linear, repeat_disable;
uniform float vertical_scale=1.0;
// Convert rendered depth to the authored metres used by the combat optical equations.
uniform float authored_to_world=0.4921259843;
uniform sampler2D base_heights:filter_linear,repeat_disable;
uniform float water_level=-0.16;
uniform vec3 fringe_color=vec3(0.43,0.53,0.59);
uniform float flow_speed=0.5;
uniform float fringe_strength=0.37;
uniform float fringe_opacity : hint_range(0.0,1.0)=0.50;
varying vec2 ground_position;
varying vec3 surface_world;
// Preserve base geometry; local foot pulses perturb only the surface normal.
void vertex(){
 ground_position=VERTEX.xz;
 vec2 s=texture(channel,(VERTEX.xz-stream_bounds.xy)/stream_bounds.zw).rg;
 VERTEX.y=texture(base_heights,(VERTEX.xz-stream_bounds.xy)/stream_bounds.zw).r+(water_level-texture(channel,(VERTEX.xz-stream_bounds.xy)/stream_bounds.zw).b*0.0015+0.005)*vertical_scale;
 NORMAL=vec3(0.0,1.0,0.0);
 surface_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
 vec2 uv=(ground_position-stream_bounds.xy)/stream_bounds.zw;
 vec4 s=texture(channel,uv);
 float water=s.g/authored_to_world;
 if(water<0.001) discard;
 float edge_width=max(0.0055,fwidth(water)*0.75);
 float pool=smoothstep(0.0065-edge_width,0.0065+edge_width,water)*smoothstep(0.0,0.002,water);
 vec3 bed=texture(soil,vec2(ground_position.x/3.0+0.5,0.5-ground_position.y/3.0)).rgb;
 bed*=0.64;
 bed=mix(bed,bed*vec3(0.84,0.78,0.66),0.25);
 vec3 puddle=mix(bed*0.65,vec3(0.25,0.29,0.28),0.38);
 vec3 color=mix(bed,puddle,pool);
 color=mix(color,vec3(0.075,0.105,0.115),pool*(1.0-exp(-2.6*water))*0.9);
 color+=vec3(0.035,0.042,0.045)*pool;
 float distance_to_shore=texture(shore_map,uv).r/authored_to_world;
 float contact_distance=texture(contact_map,(ground_position+64.0)/128.0).r*0.25;
 if(contact_distance<0.20)distance_to_shore=min(distance_to_shore,contact_distance*1.25);
 float fringe=water_foam(ground_position/authored_to_world,distance_to_shore,TIME,flow_speed,fringe_strength)*pool;
 vec2 gradient=impulse_gradient(surface_world.xz)*pool;
 vec3 wave_normal=normalize(vec3(-gradient.x,1.0,-gradient.y));
 NORMAL=normalize((VIEW_MATRIX*vec4(wave_normal,0.0)).xyz);
 vec3 view_direction=normalize(CAMERA_POSITION_WORLD-surface_world);
 float fresnel=0.02+0.98*pow(1.0-clamp(dot(wave_normal,view_direction),0.0,1.0),5.0);
 vec3 reflected=reflect(-view_direction,wave_normal);
 vec3 sky=mix(vec3(0.34,0.38,0.40),vec3(0.15,0.25,0.36),clamp(reflected.y,0.0,1.0));
 float reflection=pool*mix(0.10,0.28,smoothstep(0.02,0.75,water))*clamp(0.5+fresnel*3.0,0.5,1.0);
 color=mix(color,sky,reflection);
 color=mix(color,vec3(0.12,0.19,0.24),smoothstep(0.02,0.25,water)*0.65);
 // Original browser shoreline/contact blending, scaled by requested opacity.
 float foam_alpha=clamp(fringe,0.0,1.0)*mix(0.30,0.48,1.0-smoothstep(0.14,0.20,contact_distance))*fringe_opacity;
 // Browser palette constants are display-space; native lighting consumes linear color.
 // Retain a visible water surface in shallow channels; depth still controls absorption.
 float base_alpha=pool*mix(0.35,0.45,smoothstep(0.02,0.75,water));
 float combined_alpha=base_alpha+(1.0-base_alpha)*foam_alpha;
 ALBEDO=(pow(max(color,vec3(0.0)),vec3(2.2))*base_alpha*(1.0-foam_alpha)+pow(fringe_color,vec3(2.2))*foam_alpha)/max(0.0001,combined_alpha);
 // Match the simulator: constant material response, waves change normals only.
 ROUGHNESS=0.24;METALLIC=0.0;SPECULAR=0.65;
 // Surface reflection is separate from the unit's 40%-minimum depth tint.
 ALPHA=combined_alpha;
}
