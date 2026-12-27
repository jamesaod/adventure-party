shader_type spatial;
render_mode cull_disabled;
#include "res://snow_surface.gdshaderinc"
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
#include "res://snow_grain.gdshaderinc"
uniform float depth;
uniform float deck_scale=.4921259843;
varying vec3 pos;
varying float thickness;
varying vec3 rim;
void vertex(){
 pos=VERTEX;

 float scale=deck_scale;
 thickness=UV.y<0.?snow_height(pos.xz)*scale:min(depth,UV.y);
 rim=vec3(0.,1.,0.);
 float profile=UV.x;
 if(UV.y<0.){
  vec2 arc=sqrt(max(vec2(0.),1.-UV2*UV2));
  profile=arc.x*arc.y;
  vec2 slope=thickness*UV2*arc.yx/(vec2(.135,.0972)*max(arc,vec2(.012)));
  rim=normalize(vec3(slope.x,1.,slope.y));
 }
 VERTEX.y+=.00045+thickness*profile;
}
void fragment(){
 if(thickness<.00015)discard;
 float powder=clamp(thickness/.025,0.,1.);
 ALBEDO=mix(vec3(.754,.775,.796),vec3(.902,.916,.930),powder)*(1.+powder_grain(pos.xz))/snow_light_normalization;
 if(UV.y<0. && (INV_VIEW_MATRIX*vec4(NORMAL,0.)).y>.9){
  vec2 d=snow_bounds.zw/vec2(textureSize(ground_snow,0));
  vec2 slope=vec2(snow_height(pos.xz+vec2(d.x,0))-snow_height(pos.xz-vec2(d.x,0)),
                  snow_height(pos.xz+vec2(0,d.y))-snow_height(pos.xz-vec2(0,d.y)));
 
  vec2 grad=slope/(2.*d)*(deck_scale);
  NORMAL=mat3(VIEW_MATRIX)*normalize(rim-vec3(grad.x,0.,grad.y)*rim.y);
 }
 ROUGHNESS=.92;
 SPECULAR=.2;
 IRRADIANCE=vec4(snow_ambient_irradiance,1.);
}
