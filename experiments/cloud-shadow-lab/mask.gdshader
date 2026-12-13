shader_type canvas_item;
#include "res://density.gdshaderinc"
void fragment(){float t=sunlight_at(vec3((UV.x-0.5)*128.0+weather_origin.x,0.0,(UV.y-0.5)*128.0+weather_origin.y));COLOR=vec4(vec3(t),1.0);}
