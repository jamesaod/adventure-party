shader_type canvas_item;
render_mode unshaded,blend_disabled;
#include "source_material.gdshaderinc"
uniform vec2 bounds_min=vec2(-3.);
uniform vec2 bounds_extent=vec2(6.);
uniform int channel=0;
uniform vec3 stone=vec3(.2445042133,.2065543234,.1833566576);
uniform vec3 moss_tint=vec3(.1233240217,.061420083,.0279999841);
void fragment(){
 StoneResult s=source_stone(bounds_min+UV*bounds_extent,stone,moss_tint);
 COLOR=channel==0?vec4(s.color,s.roughness):vec4(floor(s.height*1024.)/1024.,s.moss,fract(s.height*1024.),1.);
}
