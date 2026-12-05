shader_type spatial;
#include "res://snow_surface.gdshaderinc"
varying vec2 snow_position;
render_mode cull_disabled;
#include "res://hex_surface_trial.gdshaderinc"
varying float trial_remove;
uniform sampler2D hex_wear : filter_linear, repeat_disable;
#include "res://wind.gdshaderinc"
uniform float grass_height=1.0;
uniform sampler2D unit_clearance : filter_linear,repeat_disable;
varying float clearance;
void vertex(){
 trial_remove=0.0;
 if(hex_trial){
  vec2 root=MODEL_MATRIX[3].xz;
  float bare=max(hex_bare(root),texture(hex_wear,(root+64.0)/128.0).r);
  // Clear whole clumps at the edge; keep full density and height outside.
  trial_remove=bare>=0.35?1.0:0.0;
 }
snow_position=MODEL_MATRIX[3].xz;vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;clearance=texture(unit_clearance,(p.xz+64.0)/128.0).r;VERTEX.y*=grass_height*(1.0-clearance);
 VERTEX=snow_press(VERTEX,snow_position,UV.y);
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX+=(inverse(MODEL_MATRIX)*vec4(grass_wind(wp,clamp(VERTEX.y/0.72,0.0,2.0),TIME),0.0)).xyz;}
void fragment(){
 if(clearance>0.95 || trial_remove>0.5)discard;
 ALBEDO=COLOR.rgb*mix(0.85,1.08,UV.y);
 NORMAL=normalize(mix(FRONT_FACING?NORMAL:-NORMAL,normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz),0.7));
 ROUGHNESS=0.95;SPECULAR=0.08;
 vec4 snow_state=snow_at(snow_position);float coat=snow_cover_at(snow_position);ALBEDO=mix(ALBEDO,vec3(0.78,0.83,0.88),coat*0.85);
}
