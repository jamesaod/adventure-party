shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D artwork : source_color, filter_linear_mipmap;
uniform bool cutout=false;
uniform float threshold=0.1;
uniform float faction=0.0;
uniform bool cleanup_only=false;
#include "res://tree_wind.gdshaderinc"
void vertex(){VERTEX=(inverse(MODEL_MATRIX)*vec4(tree_wind((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,TIME),1.0)).xyz;}
void fragment(){
 if(cutout && texture(artwork,UV).a<threshold)discard;
 // High/low components preserve orthographic depth through an RGBA viewport.
 float d=FRAGCOORD.z*255.0;
 vec3 encoded=vec3(floor(d)/255.0,fract(d),cleanup_only?.5:faction);
 ALBEDO=mix(encoded/12.92,pow((encoded+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),encoded));
}
