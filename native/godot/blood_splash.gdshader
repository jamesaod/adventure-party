shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never,diffuse_lambert_wrap;
varying vec4 effect;
void vertex(){
 effect=INSTANCE_CUSTOM;
 vec4 p=VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.);
 vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
 vec2 pixel=2./(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE);
 size=max(size,pixel*vec2(9.,5.));
 vec2 q=VERTEX.xy*size;
 float c=cos(effect.a),s=sin(effect.a);p.xy+=vec2(c*q.x-s*q.y,s*q.x+c*q.y);
 VERTEX=p.xyz;NORMAL=vec3(0.,0.,1.);POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
 vec2 q=UV;float t=effect.g;float coverage=0.;
 vec2 d=(q-.5)*vec2(1.,1.25);
 coverage=(1.-smoothstep(.30,.5,length(d)))*(1.-smoothstep(.75,1.,t));
 if(coverage<.01)discard;
 ALBEDO=vec3(.16,.003,.006);ROUGHNESS=.65;SPECULAR=.12;ALPHA=coverage*effect.b;
}
