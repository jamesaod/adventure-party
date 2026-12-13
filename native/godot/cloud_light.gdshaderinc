// Godot 4.6 Burley/GGX direct-light equations, with shared solar transmission.
// Native ambient, normal maps, AO, shadows, skinning and material fragment code remain.
global uniform sampler2D combat_cloud_mask;
global uniform sampler2D combat_cloud_dfg;
global uniform vec2 combat_cloud_drift;
global uniform vec3 combat_cloud_sun;
global uniform bool combat_cloud_enabled;
varying vec3 cloud_world_position;
varying vec3 cloud_sun_view;
varying float cloud_material_specular;
float cloud_fresnel(float value){float m=1.-value;return m*m*m*m*m;}
void light(){
 float transmission=1.;
 if(combat_cloud_enabled&&LIGHT_IS_DIRECTIONAL&&dot(LIGHT,cloud_sun_view)>.99){
  vec2 ground=cloud_world_position.xz-combat_cloud_sun.xz*cloud_world_position.y/max(combat_cloud_sun.y,.12);
  transmission=texture(combat_cloud_mask,ground/256.+.5+combat_cloud_drift).r;
 }
 float attenuation=ATTENUATION*transmission;
 float nl=dot(NORMAL,LIGHT),cl=max(nl,0.),cv=max(dot(NORMAL,VIEW),.0001);
 vec3 halfway=normalize(VIEW+LIGHT);float lh=clamp(dot(LIGHT,halfway),0.,1.);
 float diffuse=cl/PI;
#ifdef CLOUD_WRAP
 diffuse=max(0.,(nl+ROUGHNESS)/((1.+ROUGHNESS)*(1.+ROUGHNESS)))/PI;
#elif defined(CLOUD_BURLEY)
 float fd90=2.*lh*lh*ROUGHNESS-.5;
 diffuse*= (1.+fd90*cloud_fresnel(cv))*(1.+fd90*cloud_fresnel(cl));
#endif
 if(METALLIC<1.)DIFFUSE_LIGHT+=LIGHT_COLOR*(vec3(diffuse)+(vec3(1./PI)-diffuse)*BACKLIGHT)*attenuation;
#ifndef CLOUD_NO_SPECULAR
 if(ROUGHNESS>0.){
  float nh=clamp(dot(NORMAL,halfway),0.,1.);float a=ROUGHNESS*ROUGHNESS;
  float k=a/max(1.-nh*nh+(nh*a)*(nh*a),.000001);float d=k*k/PI;
  float g=.5/max(mix(2.*cl*cv,cl+cv,a),.000001);
  vec3 f0=mix(vec3(.16*cloud_material_specular*cloud_material_specular),ALBEDO,METALLIC);
  float f90=clamp(dot(f0,vec3(16.5)),METALLIC,1.);
  vec3 fresnel=f0+(f90-f0)*cloud_fresnel(lh);
  vec3 energy=vec3(1.)+f0*(1./max(texture(combat_cloud_dfg,vec2(cv,ROUGHNESS)).r,.0001)-1.);
  SPECULAR_LIGHT+=energy*cl*d*g*fresnel*LIGHT_COLOR*attenuation*SPECULAR_AMOUNT;
 }
#endif
}
