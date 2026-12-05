shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never,diffuse_lambert_wrap,specular_disabled;
global uniform float snow_clock;
global uniform float weather_wind;
uniform int snowfall_style = 2;
varying float alive;
varying float opacity;
varying float angle;
void vertex(){
 float age=snow_clock-INSTANCE_CUSTOM.r;
 float life=INSTANCE_CUSTOM.g;
 alive=step(0.0,age)*(1.0-step(life,age))*INSTANCE_CUSTOM.a;
 vec3 center=MODEL_MATRIX[3].xyz;
 float remaining=max(0.0,life-age);
 float r=fract(sin(INSTANCE_CUSTOM.b*31.73+1.0)*43758.5453);
 float q=fract(sin(INSTANCE_CUSTOM.b*17.19+3.0)*43758.5453);
 float progress=clamp(age/max(life,0.001),0.0,1.0);
 opacity=0.85;angle=0.0;float scale=1.0;
 center.y+=remaining*(snowfall_style==0?0.65:mix(0.38,0.85,q));
 if(snowfall_style!=0){
  if(snowfall_style==1 && r>0.42)alive=0.0;
  float gust=snowfall_style==3?1.0:0.0;
  float envelope=sin(progress*3.14159265);
  center.xz+=vec2(sin(age*(0.7+r)+INSTANCE_CUSTOM.b),cos(age*(0.5+q)+INSTANCE_CUSTOM.b*2.0))*(0.035+gust*0.10)*envelope;
  center.xz+=vec2(0.15,0.07)*gust*weather_wind*remaining;
  center.xz+=vec2(0.12,0.045)*gust*weather_wind*sin(snow_clock*0.65+center.x*0.12)*envelope;
  scale=mix(0.40,1.15,q);if(r>0.94)scale=1.65;
  scale*=0.85+0.15*cos(age*(1.0+q)+INSTANCE_CUSTOM.b);
  angle=INSTANCE_CUSTOM.b+age*mix(-1.5,1.5,r);
  opacity=mix(0.45,0.85,r)*smoothstep(0.0,0.08,progress);
 }
 center.xz+=vec2(0.075,0.035)*weather_wind*remaining+vec2(sin(age*1.7+INSTANCE_CUSTOM.b),cos(age*1.1+INSTANCE_CUSTOM.b))*0.03*sin(clamp(age/life,0.0,1.0)*3.14159265);
 vec4 view=VIEW_MATRIX*vec4(center,1.0);view.xy+=VERTEX.xy*scale;
 VERTEX=view.xyz;NORMAL=vec3(0.0,0.0,1.0);
 POSITION=PROJECTION_MATRIX*view;
}
void fragment(){if(alive<0.5)discard;vec2 uv=UV-0.5; if(snowfall_style!=0){uv=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*uv;uv.y*=1.3;}float a=1.0-smoothstep(0.2,0.5,length(uv));ALBEDO=vec3(0.88,0.93,1.0);ROUGHNESS=1.0;ALPHA=a*opacity;}
