shader_type canvas_item;
#include "res://cloud_density.gdshaderinc"
void fragment(){float transmission=sunlight_at(vec3((UV.x-.5)*256.+weather_origin.x,0.,(UV.y-.5)*256.+weather_origin.y));COLOR=vec4(vec3(transmission),1.);}
