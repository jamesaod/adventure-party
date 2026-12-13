shader_type canvas_item;
#include "res://density.gdshaderinc"
void fragment(){
 vec2 screen=(UV-0.5)*vec2(1.65,-1.0);
 vec3 origin=vec3(0.0,18.0,-65.0);
 vec3 forward=normalize(vec3(0.0,0.24,1.0));
 vec3 right=vec3(1.,0.,0.);vec3 up=normalize(cross(forward,right));
 vec3 ray=normalize(forward+right*screen.x+up*screen.y);
 vec3 sky=mix(vec3(.58,.73,.86),vec3(.18,.37,.61),clamp(ray.y*1.6,0.,1.));
 vec3 color=vec3(0.);float transmission=1.;
 for(int i=0;i<80;i++){
  vec3 p=origin+ray*(float(i)*1.8)+vec3(weather_origin.x,0.,weather_origin.y);
  float d=density_at(p);
  if(d>.001){
   float light_depth=0.;
   for(int j=0;j<6;j++)light_depth+=density_at(p+normalize(sun_direction)*(float(j)+.5)*4.)*4.;
   float direct=exp(-light_depth*.13);
   vec3 lighting=vec3(.28,.34,.43)+vec3(.82,.77,.66)*direct;
   float a=1.-exp(-d*1.8*.13);
   color+=transmission*a*lighting;transmission*=1.-a;
  }
  if(transmission<.01)break;
 }
 COLOR=vec4(color+transmission*sky,1.);
}
