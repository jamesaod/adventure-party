shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never;
uniform sampler2D channel : filter_linear, repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying vec3 position_world;
varying float age;
void vertex(){
 age=INSTANCE_CUSTOM.r;
 float size=length(MODEL_MATRIX[0].xyz);
 position_world=MODEL_MATRIX[3].xyz+(INV_VIEW_MATRIX[0].xyz*VERTEX.x*.65+INV_VIEW_MATRIX[1].xyz*VERTEX.y*1.5)*size;
 VERTEX=(VIEW_MATRIX*vec4(position_world,1.)).xyz;NORMAL=vec3(0.,0.,1.);
}
void fragment(){
 vec4 water=texture(channel,(position_world.xz-stream_bounds.xy)/stream_bounds.zw);
 float surface=(water_level-water.b*.0015+.005)*vertical_scale;
 if(water.g<=.001||position_world.y<surface)discard;
 float radius=length((UV-.5)*2.);
 float edge=max(fwidth(radius),.08);
 ALBEDO=vec3(.24,.34,.39);ROUGHNESS=.4;SPECULAR=.25;
 ALPHA=(1.-smoothstep(.2,1.+edge,radius))*(1.-smoothstep(.6,1.,age))*.72;
}
