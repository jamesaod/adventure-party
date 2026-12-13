// Shader adaptations of Blender/Cycles v4.3.0, with v5.1.0 Voronoi PCG cell hashing.
// Hash, fractal and Gabor: Copyright Blender Foundation, Apache-2.0.
// Perlin gradients: Copyright Sony Pictures Imageworks and Blender Foundation, BSD-3-Clause.
// See assets/SHADER-NOTICES.txt. Authored graph values remain IRCSS MIT.
uint rotl(uint x,uint k){return (x<<k)|(x>>(32u-k));}
uint hash_final(uint a,uint b,uint c){
 c^=b;c-=rotl(b,14u);a^=c;a-=rotl(c,11u);b^=a;b-=rotl(a,25u);
 c^=b;c-=rotl(b,16u);a^=c;a-=rotl(c,4u);b^=a;b-=rotl(a,14u);c^=b;c-=rotl(b,24u);return c;
}
uint hu2(uvec2 k){uint s=0xdeadbeefu+21u;return hash_final(s+k.x,s+k.y,s);}
uint hu3(uvec3 k){uint s=0xdeadbeefu+25u;return hash_final(s+k.x,s+k.y,s+k.z);}
float hf2(vec2 p){return float(hu2(floatBitsToUint(p)))/4294967295.;}
float hf3(vec3 p){return float(hu3(floatBitsToUint(p)))/4294967295.;}
vec2 hf22(vec2 p){return vec2(hf2(p),hf3(vec3(p,1.)));}
vec2 hf32(vec3 p){return vec2(hf3(p),hf3(p.zxy));}
float grad3(uint h,vec3 p){
 h&=15u;float u=h<8u?p.x:p.y;float v=h<4u?p.y:((h==12u||h==14u)?p.x:p.z);
 return ((h&1u)!=0u?-u:u)+((h&2u)!=0u?-v:v);
}
float sn3(vec3 p){
 // Cycles' precision wrapping, including truncating remainder for negative coordinates.
 vec3 correction=.5*step(vec3(1000000.),abs(p));
 p=p-trunc(p/100000.)*100000.+correction;
 ivec3 i=ivec3(floor(p));vec3 f=fract(p);vec3 t=f*f*f*(f*(f*6.-15.)+10.);
 float v0=grad3(hu3(uvec3(i)),f);
 float v1=grad3(hu3(uvec3(i+ivec3(1,0,0))),f-vec3(1,0,0));
 float v2=grad3(hu3(uvec3(i+ivec3(0,1,0))),f-vec3(0,1,0));
 float v3=grad3(hu3(uvec3(i+ivec3(1,1,0))),f-vec3(1,1,0));
 float v4=grad3(hu3(uvec3(i+ivec3(0,0,1))),f-vec3(0,0,1));
 float v5=grad3(hu3(uvec3(i+ivec3(1,0,1))),f-vec3(1,0,1));
 float v6=grad3(hu3(uvec3(i+ivec3(0,1,1))),f-vec3(0,1,1));
 float v7=grad3(hu3(uvec3(i+ivec3(1,1,1))),f-vec3(1,1,1));
 return .982*mix(mix(mix(v0,v1,t.x),mix(v2,v3,t.x),t.y),mix(mix(v4,v5,t.x),mix(v6,v7,t.x),t.y),t.z);
}
float source_fbm(vec3 p,float detail,float rough,float lac){
 float sum=0.;float amp=1.;float total=0.;
 for(int i=0;i<=int(floor(detail));i++){sum+=sn3(p)*amp;total+=amp;amp*=rough;p*=lac;}
 float first=.5*sum/total+.5;
 float next=.5*(sum+sn3(p)*amp)/(total+amp)+.5;
 return mix(first,next,fract(detail));
}
vec3 noise_offset(float seed){return vec3(hf2(vec2(seed,0.)),hf2(vec2(seed,1.)),hf2(vec2(seed,2.)))*100.+100.;}
float source_ridged(vec3 p){
 p+=4.699999809*vec3(sn3(p+noise_offset(0.)),sn3(p+noise_offset(1.)),sn3(p+noise_offset(2.)));
 // Authored detail=0, offset=0: (offset-abs(snoise)) squared.
 float s=sn3(p);return s*s;
}
vec2 source_voronoi_hash(ivec2 v){
 v=v*1664525+1013904223;v.x+=v.y*1664525;v.y+=v.x*1664525;
 v=v^(v>>16);v.x+=v.y*1664525;v.y+=v.x*1664525;
 return vec2(v&ivec2(0x7fffffff))/2147483647.;
}
float source_voronoi(vec2 p){
 vec2 cell=floor(p);vec2 local=fract(p);float best=100.;
 for(int j=-1;j<=1;j++){for(int i=-1;i<=1;i++){
  vec2 offset=vec2(float(i),float(j));
  vec2 d=abs(offset+source_voronoi_hash(ivec2(cell+offset))-local);
  float dist=pow(sqrt(d.x)+sqrt(d.y),2.);best=min(best,dist);
 }}
 // Author: Minkowski exponent=.5; randomness=1; normalize=true.
 // Max distance = distance((0,0),(1,1)) = 4. Roughness=0 disables further octaves.
 return best/4.;
}
float source_gabor(vec2 p){
 vec2 cell=floor(p);vec2 local=fract(p);vec2 sum=vec2(0.);
 vec2 freq=1.100000739*vec2(cos(.973893702),sin(.973893702));
 for(int j=-1;j<=1;j++){for(int i=-1;i<=1;i++){
  vec2 offset=vec2(float(i),float(j));vec2 current=cell+offset;
  for(int k=0;k<8;k++){
   vec2 q=local-offset-hf32(vec3(current,float(k*3+1)));
   float d=dot(q,q);if(d>=1.){continue;}
   float weight=hf3(vec3(current,float(k*3+2)))<.5?-1.:1.;
   float envelope=exp(-3.141592653589793*d)*(.5+.5*cos(3.141592653589793*d));
   float angle=6.283185307179586*dot(q,freq);
   sum+=weight*envelope*vec2(cos(angle),sin(angle));
  }
 }}
 return (atan(sum.y,sum.x)+3.141592653589793)/6.283185307179586;
}
float source_remap(float x,float a,float b){return clamp((x-a)/(b-a),0.,1.);}
vec3 source_overlay(vec3 a,vec3 b){
 return mix(2.*a*b,1.-2.*(1.-a)*(1.-b),step(vec3(.5),a));
}
struct StoneResult {vec3 color;float roughness;float height;float moss;};
StoneResult source_stone(vec2 uv,vec3 stone,vec3 moss_color){
 vec3 p=vec3(uv,0.);
 float noise=source_fbm(p*2.700000048,4.099999905,.779999971,2.099999905);
 vec3 c=vec3(mix(.149685964,.676166534,source_remap(noise,.299999982,.799999952)));
 float ridged=source_ridged(p*1.600000143);
 c=mix(c,c*vec3(.538088262,.543628037,.495890379),source_remap(ridged,.199999988,.499999911));
 // MULTIFRACTAL detail=0 outputs 1+snoise, not normalized fBM.
 float low=smoothstep(.699999928,1.,1.+sn3(p*.500000238));
 float g=source_gabor(uv*1.700000286);
 c=mix(c,c*.570938826,clamp(low+g,0.,1.));
 float vor=source_remap(source_voronoi(uv*.400000185),.099999994,.300000012);
 c=mix(c,source_overlay(c,vec3(.625622034)),clamp(1.-low-vor,0.,1.));
 StoneResult result;
 // Blender's implicit Color->Value conversion is an RGB average.
 result.height=dot(c,vec3(1./3.));
 c=source_overlay(c,stone);
 float m=mix(.099999994,.699999928,source_remap(source_fbm(p*30.69999886,2.299999952,.920000017,2.),.299999982,.799999952));
 float moss_mask=source_remap(source_fbm(p*2.600000143,2.,.463999987,3.599999905),.499999970,.299999952);
 result.color=mix(c,source_overlay(vec3(m),moss_color),moss_mask);
 result.roughness=mix(.399999976,.899999976,source_remap(noise,.399999976,.699999928));
 result.moss=m;
 return result;
}
