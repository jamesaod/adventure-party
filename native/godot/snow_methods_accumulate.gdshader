shader_type canvas_item;
render_mode unshaded;
uniform sampler2D previous_map:filter_linear,repeat_disable;
uniform sampler2D surface_map:filter_linear,repeat_disable;
uniform sampler2D sky_map:source_color,filter_nearest,repeat_disable;
uniform float deposit=0.0;
uniform float phase=0.0;
uniform bool clear_map=false;
float hash(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void fragment(){
 vec4 s=texture(surface_map,UV);float value=texture(previous_map,UV).r;
 if(clear_map||s.b<.9){COLOR=vec4(0.,0.,0.,1.);}
 else{
  float exposure=0.;vec2 texel=vec2(1./512.);
  for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)exposure+=step(texture(sky_map,(UV*221.-.5)/220.+vec2(float(x),float(y))*texel).r*4.,s.r+.009)/9.;
  float raw=value+deposit*exposure*max(s.g,0.)*(.85+.3*hash(UV*221.+phase));
  // Reynolds retention equation, then normalized Gaussian smoothing on the valid chart.
  raw-=max(0.,raw-max(s.g,0.)*.32)*.1;
  float sum=0.;float weights=0.;vec2 d=vec2(1./221.);
  for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 q=UV+vec2(float(x),float(y))*d;float w=(x==0?2.:1.)*(y==0?2.:1.)*step(.9,texture(surface_map,q).b);sum+=texture(previous_map,q).r*w;weights+=w;}
  float smooth_value=sum/max(weights,1.);
  COLOR=vec4(max(0.,raw+.2*(smooth_value-value)),0.,0.,1.);
 }
}
