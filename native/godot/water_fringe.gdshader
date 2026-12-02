shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D channel : filter_linear, repeat_disable;
varying vec2 world_point;
void vertex(){world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;}
void fragment(){
 if(texture(channel,(world_point+64.0)/128.0).g<0.002)discard;
 float d=abs(UV.x*2.0-1.0);
 float phase=dot(world_point,vec2(7.0,3.0))-TIME*0.35;
 float band=0.35+0.15*sin(TIME*0.8+dot(world_point,vec2(1.7,-0.8)));
 float aa=max(fwidth(d),0.06);
 float fringe=1.0-smoothstep(0.12,0.12+aa,abs(d-band));
 float broken=smoothstep(0.18,0.72,abs(sin(phase)));
 ALBEDO=pow(vec3(0.48,0.53,0.50),vec3(2.2));
 ALPHA=fringe*broken*0.3;
}
