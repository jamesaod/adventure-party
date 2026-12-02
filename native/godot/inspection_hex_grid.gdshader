shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
uniform float line_width=0.5;
void fragment(){
 vec2 p=abs(UV);
 float distance_to_edge=0.75-max(p.x,dot(p,vec2(0.5,0.8660254038)));
 float pixel=max(length(vec2(dFdx(distance_to_edge),dFdy(distance_to_edge))),0.00001);
 // Each neighboring hex contributes its own half of the shared line.
 float coverage=clamp(line_width*0.5+0.5-distance_to_edge/pixel,0.0,1.0);
 if(coverage<=0.0)discard;
 ALBEDO=vec3(0.08,0.13,0.16);ALPHA=coverage*0.8;
}
