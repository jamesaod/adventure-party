shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never,diffuse_lambert_wrap,specular_disabled;
#include "snow_surface.gdshaderinc"
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
uniform bool snow_mode=false;
varying float opacity;
void vertex(){
 vec3 center=MODEL_MATRIX[3].xyz;opacity=INSTANCE_CUSTOM.b;
 if(snow_mode){float depth=snow_effective_depth(INSTANCE_CUSTOM.rg);opacity*=smoothstep(0.001,0.012,depth);center.y+=snow_height(INSTANCE_CUSTOM.rg)*(1.5/3.048);}
 vec4 p=VIEW_MATRIX*vec4(center,1.0);
 p.xy+=VERTEX.xy*vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
 VERTEX=p.xyz;NORMAL=vec3(0.,0.,1.);POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
 float edge=1.0-smoothstep(0.22,0.5,length(UV-0.5));
 if(opacity*edge<0.01)discard;
 ALBEDO=snow_mode?vec3(.902,.916,.930)/snow_light_normalization:vec3(.175,.009,.011);
 if(snow_mode)IRRADIANCE=vec4(snow_ambient_irradiance,1.);
 ROUGHNESS=1.;ALPHA=edge*opacity;
}
