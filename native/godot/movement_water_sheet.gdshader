shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform sampler2D channel : filter_linear,repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying vec3 world_position;
varying float phase;
varying float seed;
void vertex(){
 phase=INSTANCE_CUSTOM.r;seed=INSTANCE_CUSTOM.g;
 float angle=(UV.x-.5)*2.65;
 float edge=pow(max(0.,sin(UV.x*3.14159)),.65);
 float irregular=.82+.12*sin(UV.x*23.+seed*17.)+.06*sin(UV.x*51.+seed*31.);
 float rise=sin(min(1.,phase/.7)*3.14159)*.9+.08;
 float radius=1.+phase*.8+UV.y*.35;
 VERTEX=vec3(sin(angle)*radius,UV.y*edge*irregular*rise,cos(angle)*radius);
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec4 water=texture(channel,(world_position.xz-stream_bounds.xy)/stream_bounds.zw);
 world_position.y+=(water_level-water.b*.0015+.005)*vertical_scale-MODEL_MATRIX[3].y+.003;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world_position,1.)).xyz;
 NORMAL=normalize(vec3(sin(angle),.4,cos(angle)));
}
void fragment(){
 vec4 water=texture(channel,(world_position.xz-stream_bounds.xy)/stream_bounds.zw);
 if(water.g<=.003)discard;
 float ends=smoothstep(0.,.12,UV.x)*(1.-smoothstep(.88,1.,UV.x));
 float breakup=.5+.5*sin(UV.x*42.+seed*50.)*sin(UV.y*19.+seed*13.);
 float holes=1.-smoothstep(.40,.85,phase)*smoothstep(.38,.62,breakup);
 float lip=smoothstep(.72,.95,UV.y);
 float fade=smoothstep(0.,.07,phase)*(1.-smoothstep(.55,1.,phase));
 ALBEDO=mix(vec3(.065,.13,.16),vec3(.25,.36,.39),lip);
 ROUGHNESS=.3;SPECULAR=.35;
 ALPHA=ends*holes*fade*mix(.25,.55,lip);
}
