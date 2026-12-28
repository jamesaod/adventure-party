shader_type spatial;
render_mode cull_back;
uniform sampler3D body_map : filter_linear,repeat_disable;
uniform sampler3D arm_map : filter_linear,repeat_disable;
uniform vec3 pivot;
uniform vec3 corner;
uniform vec3 span;
uniform vec3 offset;
uniform float inner;
uniform float width;
uniform mat4 arm;
varying vec3 origin;
varying vec3 ray;
void vertex(){
 origin=VERTEX+offset;
 ray=normalize((inverse(MODELVIEW_MATRIX)*vec4(0.,0.,-1.,0.)).xyz);
}
vec3 field(vec3 p){
 vec3 uv=(p-pivot-corner)/span;
 vec3 st=((arm*vec4(p,1.)).xyz-pivot-corner)/span;
 float a=textureLod(body_map,uv,0.).r;
 float b=textureLod(arm_map,st,0.).r;
 vec3 edge=min(min(uv,1.-uv),min(st,1.-st))*span;
 float k=width*mix(1.,1.18,smoothstep(.025,.085,pivot.z-p.z))*smoothstep(.005,.034,min(edge.x,min(edge.y,edge.z)))*
 smoothstep(inner-.023,inner+.053,p.x*sign(pivot.x))*smoothstep(-.193,-.105,p.y-pivot.y);
 float w=clamp(.5+.5*(b-a)/max(k,.00001),0.,1.);
 return vec3(mix(b,a,w)-k*w*(1.-w),w,k*w*(1.-w));
}
float flax(vec3 cloth){
 vec2 warp=vec2(cloth.x+.67*cloth.z,cloth.y+.4*cloth.z);
 float fleck=fract(sin(dot(floor(warp*560.0),vec2(13.61,73.15)))*753.351);
 return .91+.14*fleck+.033*sin(warp.x*1361.)*sin(warp.y*1477.);
}
void fragment(){
 vec3 p=origin;
 vec3 hit=vec3(0.);
 for(int i=0;i<54;i++){
  hit=field(p);
  if(hit.x<.00005){break;}
  p+=ray*(.89*hit.x);
 }
 if(hit.x>.0001 || hit.x<-.0002 || hit.z<.00006){discard;}
 vec3 e=vec3(mix(.005,.029,smoothstep(.0001,.005,hit.z)),0.,0.);
 vec3 n=vec3(field(p+e.xyy).x-field(p-e.xyy).x,
 field(p+e.yxy).x-field(p-e.yxy).x,field(p+e.yyx).x-field(p-e.yyx).x);
 mat4 mv=VIEW_MATRIX*MODEL_MATRIX;
 NORMAL=normalize(mat3(mv)*n);
 vec4 viewpos=mv*vec4(p-offset,1.);
 LIGHT_VERTEX=viewpos.xyz;
 vec4 clip=PROJECTION_MATRIX*viewpos;
 DEPTH=clip.z/clip.w;
 ALBEDO=vec3(.755,.633,.458)*mix(flax((arm*vec4(p,1.)).xyz),flax(p),hit.y);
 ROUGHNESS=.88;
}
