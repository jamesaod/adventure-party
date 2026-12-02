shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled;
#include "res://water_depth.gdshaderinc"
uniform vec4 stream_bounds=vec4(-64.0,-64.0,128.0,128.0);
uniform sampler2D channel : filter_linear, repeat_disable;
uniform sampler2D cutout : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_cutout=false;
uniform float vertical_scale=1.0;
uniform float cutoff=0.01;
varying vec3 world_position;
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 if(has_cutout && texture(cutout,UV).a<cutoff)discard;
 vec2 s=texture(channel,(world_position.xz-stream_bounds.xy)/stream_bounds.zw).rg;
 if(s.y<0.002)discard;
 float h=world_position.y/vertical_scale-(s.y-s.x);
 float pixel=max(fwidth(h),0.0001);
 float line=1.0-smoothstep(0.0,1.0,abs(h)/pixel);
 float submerged=1.0-smoothstep(-pixel,pixel,h);
 if(h>pixel)discard;
 ALBEDO=mix(vec3(1.0),water_depth_multiplier(max(0.0,-h)),submerged)*(1.0-0.5*line);
 ALPHA=1.0;
}
