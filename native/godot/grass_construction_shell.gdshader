shader_type spatial;
varying float trail_pressure;
#include "res://snow_surface.gdshaderinc"
varying vec2 snow_position;
render_mode cull_disabled;
#include "res://wind.gdshaderinc"
uniform float grass_height=1.0;
uniform sampler2D eligibility : filter_linear,repeat_disable;
uniform sampler2D unit_clearance : filter_linear,repeat_disable;
varying float level;
varying float clearance;
void vertex(){snow_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;level=UV2.x;vec4 trail=texture(unit_clearance,(VERTEX.xz+64.0)/128.0);clearance=trail.r;trail_pressure=trail.g;VERTEX.y+=level*0.4*grass_height*(1.0-clearance)*(1.0-trail.g*.85)*snow_grass_scale(snow_position);VERTEX.xz+=(trail.ba*2.-1.)*level*level*.02*trail.g*(1.0-clearance);VERTEX+=grass_wind(VERTEX,level*grass_height*(1.0-clearance)*(1.0-trail.g*.85)*snow_grass_scale(snow_position),TIME);}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 if(clearance>0.95||texture(eligibility,(UV+64.0)/128.0).r<0.5)discard;
 vec2 p=UV*20.0;vec2 cell=floor(p);float r=hash(cell);
 float height=0.5+0.5*r;
 vec2 center=vec2(0.25+hash(cell+3.0)*0.5,0.25+hash(cell+8.0)*0.5);
 float radius=0.38*(1.0-level/height);
 if(level>height||distance(fract(p),center)>radius)discard;
 ALBEDO=mix(vec3(0.333,0.482,0.165),vec3(0.545,0.620,0.259),r)*mix(0.85,1.08,level);
 ALBEDO=pow(ALBEDO,vec3(2.2));
 NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 ALBEDO*=1.0-trail_pressure*.22;ROUGHNESS=0.95;SPECULAR=0.08;
 vec4 snow_state=snow_at(snow_position);float coat=snow_cover_at(snow_position);ALBEDO=mix(ALBEDO,vec3(0.78,0.83,0.88),coat*0.85);
}
