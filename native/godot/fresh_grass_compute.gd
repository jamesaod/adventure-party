extends RefCounted
const SOURCE="""#version 450
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) buffer Instances { vec4 row[]; } blades;
layout(set=0,binding=1,std430) buffer Commands { uint args[]; } command;
layout(set=0,binding=2) uniform sampler2D terrain;
layout(push_constant,std430) uniform Params { mat4 clip; vec4 tile; vec4 options; vec4 bounds; } p;
float hash(vec2 v){return fract(sin(dot(v,vec2(127.1,311.7)))*43758.5453);}
void main(){
 uint id=gl_GlobalInvocationID.x;
 if(p.options.x<0.5){if(id==0)command.args[1]=0;return;}
 if(id>=9216)return;
 vec2 grid=vec2(id%96,id/96);
 vec2 seed=p.tile.xy+grid*p.tile.z/96.0;
 float rnd=hash(seed+31.7);
 vec2 pos=p.tile.xy+(grid+vec2(hash(seed),hash(seed+17.1)))*p.tile.z/96.0;
 // Smooth growth fields replace hard cell ownership and center attraction.
 vec2 cell=floor(pos/1.4),flow=vec2(0);float total=0.0,clump=0.0;
 for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
  vec2 c=cell+vec2(x,y);vec2 site=(c+vec2(hash(c),hash(c+19.2)))*1.4;
  float d=dot(site-pos,site-pos);float weight=exp(-d/1.1);
  float value=hash(c+43.1);float facing=value*6.283185;
  clump+=value*weight;flow+=vec2(cos(facing),sin(facing))*weight;total+=weight;
 }
 clump/=max(total,0.0001);
 vec4 land=textureLod(terrain,(pos-p.bounds.xy)/p.bounds.zw,0);
 if(land.g<0.5||hash(seed+97.3)>p.options.y)return;
 vec3 root=vec3(pos.x,land.r,pos.y);
 vec4 clip=p.clip*vec4(root+vec3(0,0.3,0),1);
 float margin=1.2;
 if(clip.w<=0 || abs(clip.x)>clip.w+margin || abs(clip.y)>clip.w+margin || clip.z>clip.w+margin || clip.z< -clip.w-margin)return;
 float angle=atan(flow.y,flow.x)+mix(-2.7,2.7,hash(seed+53.6));
 // 18 inches * (1.5 world units / 10 feet) = 0.225 world units.
 // Normalize the rendered high-detail curve apex, not its control point height.
 float upright=smoothstep(0.78,0.98,rnd),peak=0.0;
 for(int i=1;i<=7;i++){
  float t=pow(float(i)/7.0,0.85),u=1.0-t;
  peak=max(peak,3.0*u*u*t*0.64+3.0*u*t*t*mix(0.86,1.10,upright)+t*t*t*mix(0.18,0.85,upright));
 }
 float h=0.225*mix(0.85,1.15,rnd)*mix(0.95,1.05,clump)/peak;
 float width=mix(0.005,0.010,hash(seed+73.2));
 uint slot=atomicAdd(command.args[1],1);uint base=slot*4;
 float c=cos(angle),s=sin(angle);
 blades.row[base]=vec4(c,0,s,root.x);
 blades.row[base+1]=vec4(0,1,0,root.y);
 blades.row[base+2]=vec4(-s,0,c,root.z);
 blades.row[base+3]=vec4(h,width,clump,rnd);
}
"""
