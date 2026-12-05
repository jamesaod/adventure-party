shader_type spatial;
render_mode cull_disabled;
#include "res://tree_wind.gdshaderinc"
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
uniform float snow_depth=0.0;
varying float support;

void vertex(){
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 vec3 n=normalize(transpose(inverse(mat3(MODEL_MATRIX)))*NORMAL);
 support=smoothstep(0.1,0.9,max(n.y,UV.y));
 float pillow=support*support*(3.0-2.0*support);
 float depth=min(snow_depth*0.35,UV.x);
 p.y+=depth*pillow;
 n=normalize(mix(n,vec3(0,1,0),support*min(depth*4.0,.35)));
 NORMAL=normalize(transpose(mat3(MODEL_MATRIX))*tree_wind_normal(p,n,TIME));
 VERTEX=(inverse(MODEL_MATRIX)*vec4(tree_wind(p,TIME),1.0)).xyz;

}
void fragment(){
 if(snow_depth<0.0005||support<0.04)discard;
 
 ALBEDO=vec3(.902,.916,.930)/snow_light_normalization;
 ROUGHNESS=.94;SPECULAR=.2;IRRADIANCE=vec4(snow_ambient_irradiance,1.0);
}
