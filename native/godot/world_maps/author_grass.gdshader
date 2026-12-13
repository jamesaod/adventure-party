shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "source_material.gdshaderinc"
#include "type_a_material.gdshaderinc"
uniform vec3 terrain_min=vec3(-5.366,-.08,-.866);
uniform vec3 terrain_extent=vec3(9.232,2.48,3.031);
varying vec3 root_position;
varying vec3 ground_normal;
void vertex(){
 root_position=MODEL_MATRIX[3].xyz;
 ground_normal=normalize(INSTANCE_CUSTOM.rgb*2.-1.);
}
void fragment(){
 vec3 p=vec3(root_position.x,-root_position.z,root_position.y);
 vec3 n=vec3(ground_normal.x,-ground_normal.z,ground_normal.y);
 vec3 g=(root_position-terrain_min)/max(terrain_extent,vec3(.0001));
 g=vec3(g.x,1.-g.z,g.y);
 TypeAResult turf=type_a_material(p,g,n,vec3(0.,0.,1.),true);
 ALBEDO=turf.color;
 ROUGHNESS=turf.roughness;
 SPECULAR=0.;
 vec3 face=FRONT_FACING?NORMAL:-NORMAL;
 vec3 up=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
 NORMAL=normalize(mix(face,up,.8));
}
