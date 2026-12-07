shader_type spatial;
varying float trail_pressure;
#include "res://grass_trail.gdshaderinc"
#include "res://snow_surface.gdshaderinc"
varying vec2 snow_position;
render_mode cull_disabled;
#include "res://wind.gdshaderinc"
uniform float grass_height=1.0;
uniform sampler2D atlas : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D unit_clearance : filter_linear,repeat_disable;
varying float clearance;
void vertex(){snow_position=MODEL_MATRIX[3].xz;vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;vec4 trail=texture(unit_clearance,(MODEL_MATRIX[3].xz+64.0)/128.0);clearance=trail.r;trail_pressure=trail.g;VERTEX.y*=grass_height*(1.0-clearance);
 VERTEX=grass_trail_bend(VERTEX,MODEL_MATRIX,trail);
 VERTEX=snow_press(VERTEX,snow_position,1.0-UV.y);
 vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX+=(inverse(MODEL_MATRIX)*vec4(grass_wind(wp,clamp(VERTEX.y/0.72,0.0,2.0),TIME),0.0)).xyz;}
void fragment(){
 if(clearance>0.95)discard;
 vec4 c=texture(atlas,UV);ALBEDO=c.rgb*COLOR.rgb*mix(0.85,1.08,1.0-UV.y);ALPHA=c.a;ALPHA_SCISSOR_THRESHOLD=0.5;
 NORMAL=normalize(mix(FRONT_FACING?NORMAL:-NORMAL,normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz),0.7));
 ALBEDO*=1.0-trail_pressure*.22;ROUGHNESS=0.95;SPECULAR=0.08;
 vec4 snow_state=snow_at(snow_position);float coat=snow_cover_at(snow_position);ALBEDO=mix(ALBEDO,vec3(0.78,0.83,0.88),coat*0.85);
}
