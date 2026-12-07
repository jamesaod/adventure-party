shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D channel : filter_linear, repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying vec3 world;
varying vec2 fade_strength;
void vertex(){
 fade_strength=INSTANCE_CUSTOM.rb;
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 vec4 water=texture(channel,(world.xz-stream_bounds.xy)/stream_bounds.zw);
 // Submerged streambed elevation; no camera-facing shadow cards.
 world.y=-water.r*vertical_scale+.003;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world,1.)).xyz;
}
void fragment(){
 vec4 water=texture(channel,(world.xz-stream_bounds.xy)/stream_bounds.zw);
 float surface=(water_level-water.b*.0015+.005)*vertical_scale;
 if(water.g<=.003||world.y>=surface-.002)discard;
 float radius=length((UV-.5)*2.);
 float soft=1.-smoothstep(.10,1.,radius);
 float fade=smoothstep(0.,.10,fade_strength.x)*(1.-smoothstep(.35,1.,fade_strength.x));
 ALBEDO=vec3(0.);
 ALPHA=soft*soft*fade*fade_strength.y*.12;
}
