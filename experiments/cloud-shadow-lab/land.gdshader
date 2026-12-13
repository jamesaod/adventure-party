shader_type spatial;
uniform sampler2D cloud_mask : filter_linear, repeat_disable;
uniform vec3 sun_direction=vec3(.4,.8,.3);
uniform vec2 drift=vec2(0.);
uniform vec3 tint : source_color=vec3(.36,.48,.23);
uniform bool ground=false;
varying vec3 world_position;
void vertex(){if(ground)VERTEX.y=0.65*sin(VERTEX.x*.12)*cos(VERTEX.z*.09);world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float mottling=1.;
 ALBEDO=tint*mottling;ROUGHNESS=.85;
}
void light(){
 float transmission=texture(cloud_mask,(world_position.xz-sun_direction.xz*world_position.y/max(sun_direction.y,.15))/128.+.5+drift).r;
 DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*ATTENUATION*max(dot(NORMAL,LIGHT),0.)*(LIGHT_IS_DIRECTIONAL?transmission:1.)/3.14159265;
}
