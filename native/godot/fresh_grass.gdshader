shader_type spatial;
varying float trail_pressure;
#include "res://grass_trail.gdshaderinc"
render_mode cull_disabled;
uniform float wind_strength=0.5;
uniform float grass_height=1.0;
uniform float season_mix=0.0;
uniform float lod_blend=0.0;
uniform bool freeze_wind=false;
uniform sampler2D unit_clearance : filter_linear, repeat_disable;
varying float clump_tint;
varying float blade_t;
varying float cross_blade;
varying float blade_tint;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);}
vec3 curve(float t,vec3 a,vec3 b,vec3 c){float u=1.0-t;return 3.0*u*u*t*a+3.0*u*t*t*b+t*t*t*c;}
void vertex(){
 vec2 root=MODEL_MATRIX[3].xz;
 vec4 trail=texture(unit_clearance,(root+64.0)/128.0);float clear=trail.r;trail_pressure=trail.g;
 float h=INSTANCE_CUSTOM.x*grass_height*(1.0-clear);
 float width=INSTANCE_CUSTOM.y;
 float seed=INSTANCE_CUSTOM.w;
 blade_tint=hash2(root+vec2(29.3,11.7));
 clump_tint=INSTANCE_CUSTOM.z;blade_t=UV.y;cross_blade=UV.x*2.0-1.0;
 float clock=freeze_wind?0.0:TIME;
 vec2 direction=normalize(vec2(0.85,0.35));
 float gust=noise2(root*0.28-direction*clock*0.32);
 float flutter=sin(clock*3.4+seed*6.283+root.x)*0.06;
 vec2 push=direction*wind_strength*(0.12+gust*0.60+flutter);
 vec3 wind=inverse(mat3(MODEL_MATRIX))*vec3(push.x,0,push.y);
 float upright=smoothstep(0.78,0.98,seed);
 float lean=mix(1.20,0.35,upright)*h;
 vec3 a=vec3(lean*0.10,h*0.64,0);
 vec3 b=vec3(lean*0.58,h*mix(0.86,1.10,upright),0)+wind*h*0.45;
 vec3 c=vec3(lean,h*mix(0.18,0.85,upright),0)+wind*h;
 float t=pow(UV.y,0.85);float u=1.0-t;
 vec3 center=curve(t,a,b,c);
 // Morph the fine curve onto the coarse three-segment curve before mesh LOD switches.
 float low=floor(UV.y*3.0)/3.0,hi=min(1.0,low+1.0/3.0);
 vec3 coarse=mix(curve(pow(low,0.85),a,b,c),curve(pow(hi,0.85),a,b,c),fract(UV.y*3.0));
 center=mix(center,coarse,lod_blend);
 vec3 tangent=normalize(3.0*u*u*a+6.0*u*t*(b-a)+3.0*t*t*(c-b));
 vec3 side=vec3(0,0,1);
 VERTEX=center+side*cross_blade*width*pow(1.0-UV.y,0.85)*(0.65+0.35*sin(UV.y*3.14159));
 VERTEX=grass_trail_bend(VERTEX,MODEL_MATRIX,trail);
 NORMAL=normalize(cross(tangent,side)+side*cross_blade*0.24);
}
void fragment(){
 vec3 root=vec3(0.007,0.018,0.006),tip=vec3(0.035,0.080,0.020);
 vec3 dry_root=vec3(0.075,0.048,0.014),dry_tip=vec3(0.48,0.34,0.135);
 vec3 color=mix(mix(root,tip,pow(blade_t,0.7)),mix(dry_root,dry_tip,pow(blade_t,0.7)),season_mix);
 color*=mix(0.78,1.15,clump_tint)*mix(0.72,1.22,blade_tint);
 color*=0.93+0.07*exp(-cross_blade*cross_blade*70.0);
 ALBEDO=color;
 vec3 facing=dot(NORMAL,VIEW)<0.0?-NORMAL:NORMAL;
 vec3 up=normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz);
 NORMAL=normalize(mix(facing,up,0.10));
 ALBEDO*=1.0-trail_pressure*.22;ROUGHNESS=mix(0.72,0.95,lod_blend);SPECULAR=0.18;
 BACKLIGHT=color*0.10;AO=mix(0.50,1.0,blade_t);AO_LIGHT_AFFECT=0.15;
}
