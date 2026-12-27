shader_type spatial;
render_mode cull_disabled;
#include "res://meadow_tint.gdshaderinc"
uniform vec2 map_origin;
uniform sampler2D turf_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D turf_gain : filter_linear, repeat_enable;
varying flat vec3 tint;
void vertex(){
 vec2 p=MODEL_MATRIX[3].xz+map_origin;
 tint=textureLod(turf_albedo,p/3.,6.).rgb*textureLod(turf_gain,p/3.,0.).r*meadow_tint(p);
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float gust=sin(TIME*.8+world.x*.009+world.z*.007)*.6+sin(TIME*1.7+world.x*.031-world.z*.012)*.25;
 vec3 offset=vec3(.075,0.,.035)*gust*pow(max(VERTEX.y*.45/.72,0.),2.)*.5;
 VERTEX+=inverse(mat3(MODEL_MATRIX))*offset;
}
void fragment(){
 ALBEDO=tint*mix(.84,1.16,smoothstep(0.,1.,UV.y));
 NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,.84));
 ROUGHNESS=1.;
 SPECULAR=0.;
}
