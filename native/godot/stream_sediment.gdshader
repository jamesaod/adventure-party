shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D channel : filter_linear, repeat_disable;
uniform vec4 stream_bounds;
uniform float water_level;
uniform float vertical_scale;
varying vec3 position_world;
varying vec2 life_seed;
void vertex(){
 life_seed=INSTANCE_CUSTOM.rg;
 float size=length(MODEL_MATRIX[0].xyz);
 position_world=MODEL_MATRIX[3].xyz+(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y)*size;
 VERTEX=(VIEW_MATRIX*vec4(position_world,1.)).xyz;NORMAL=vec3(0.,0.,1.);
}
void fragment(){
 vec4 water=texture(channel,(position_world.xz-stream_bounds.xy)/stream_bounds.zw);
 float surface=(water_level-water.b*.0015+.005)*vertical_scale;
 // Clip the entire billboard fragment, not just the particle's center.
 if(water.g<=.001||position_world.y>=surface-.002)discard;
 vec2 q=(UV-.5)*2.;float radius=length(q);
 float soft=1.-smoothstep(.15,1.,radius);
 float fade=smoothstep(0.,.10,life_seed.x)*(1.-smoothstep(.35,1.,life_seed.x));
 ALBEDO=vec3(.065,.043,.023)*0.67;ROUGHNESS=1.;SPECULAR=0.;
 vec4 ground=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,texture(scene_depth,SCREEN_UV).r,1.);
 ground.xyz/=ground.w;
 float contact_softness=smoothstep(0.,.05,VERTEX.z-ground.z);
 ALPHA=soft*fade*.22*smoothstep(0.,.025,surface-position_world.y)*contact_softness;
}
