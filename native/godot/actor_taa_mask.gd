extends RefCounted
const SOURCE="""
#version 450
layout(local_size_x=8,local_size_y=8,local_size_z=1) in;
layout(set=0,binding=0) uniform sampler2D actor_silhouette;
layout(set=0,binding=1) uniform sampler2D previous_silhouette;
layout(r8,set=0,binding=2) uniform writeonly image2D cleanup;
layout(r8,set=0,binding=3) uniform writeonly image2D next_silhouette;
layout(rg16f,set=0,binding=4) uniform readonly image2D velocity;
layout(push_constant,std430) uniform Params {vec2 size;float reset;float strength;} params;
void main(){
 ivec2 p=ivec2(gl_GlobalInvocationID.xy);if(any(greaterThanEqual(p,ivec2(params.size))))return;
 vec2 uv=(vec2(p)+.5)/params.size;
 float center=textureLod(actor_silhouette,uv,0.).a;
 imageStore(next_silhouette,p,vec4(center));
 float region=0.,changed=0.;
 for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
  vec2 at=uv+vec2(x,y)*2./params.size;
  float current=textureLod(actor_silhouette,at,0.).a;
  float previous=params.reset>.5?0.:textureLod(previous_silhouette,at,0.).r;
  region=max(region,max(current,previous));changed=max(changed,abs(current-previous));
 }
 float speed=length(imageLoad(velocity,p).xy*params.size);
 float reject=region*max(smoothstep(.1,.75,speed),smoothstep(.05,.25,changed));
 imageStore(cleanup,p,vec4(params.strength*(params.reset>.5?region:reject)));
}

"""
