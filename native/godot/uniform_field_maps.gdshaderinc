#include "res://meadow_tint.gdshaderinc"
#include "res://world_maps/grass_pbr.gdshaderinc"
uniform sampler2D combat_grass_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float grass_specular=.01;
uniform bool bank_height_dissolve=true;

// Shared 6 ft patches, 12 in clusters and fine grass tips.
float ground_height_dissolve(vec2 p,float coverage){
 float reach=grass_variation_noise(p/.9+vec2(17.,31.));
 coverage=clamp(coverage+(reach-.5)*.85*4.*coverage*(1.-coverage),0.,1.);
 float blades=grass_layer_height(p/3.);
 float tips=grass_variation_noise(p/.035+vec2(3.,7.));
 return grass_dissolve_select(coverage,p/.15,(.4-blades)*.48+(tips-.5)*.17);
}

// Soil occupancy is independent of moisture. One world unit spans 80 inches.
float stream_soil_mask(vec2 p,vec2 state,float moisture){
 if(!bank_height_dissolve)return moisture;
 if(state.g>0. || state.r>=.15)return 1.;
 if(state.r<=.004)return 0.;
 return ground_height_dissolve(p,smoothstep(.005,.115,state.r));
}

uniform sampler2D tree_wear_map : filter_linear,repeat_disable,hint_default_black;
