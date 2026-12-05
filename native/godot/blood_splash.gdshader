shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never,diffuse_lambert_wrap;
varying vec4 effect;
void vertex(){
 effect=INSTANCE_CUSTOM;
 vec4 p=VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.);
 vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
 vec2 pixel=2./(vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE);
 size=max(size,pixel*(effect.r>.5?vec2(16.,8.):vec2(6.,3.)));
 vec2 q=VERTEX.xy*size;
 float c=cos(effect.a),s=sin(effect.a);p.xy+=vec2(c*q.x-s*q.y,s*q.x+c*q.y);
 VERTEX=p.xyz;NORMAL=vec3(0.,0.,1.);POSITION=PROJECTION_MATRIX*p;
}
void fragment(){
 vec2 q=UV;float t=effect.g;float coverage=0.;
 if(effect.r>.5){
  // Animated liquid fingers widen, stretch and fragment; no baked lighting.
  float reach=mix(.35,1.,smoothstep(0.,.4,t));
  for(int i=0;i<5;i++){
   float k=float(i)-2.;float x=q.x;
   float line=.5+k*.12*x+sin(x*8.+k*2.+t*5.)*.065*x;
   float width=(.09*(1.-x)+.014)*(1.-.55*t);
   float ligament=1.-smoothstep(width,width+.015,abs(q.y-line));
   ligament*=1.-smoothstep(reach*(.8+.15*sin(k*2.))-.12,reach*(.8+.15*sin(k*2.)),x);
   ligament*=smoothstep(0.,.06,x);
   float breakup=mix(1.,smoothstep(-.25,.3,sin(x*35.+k*3.-t*12.)),smoothstep(.4,.9,t));
   coverage=max(coverage,ligament*breakup);
  }
  coverage*=1.-smoothstep(.65,1.,t);
 }else{
  vec2 d=(q-.5)*vec2(1.,1.25);
  coverage=(1.-smoothstep(.30,.5,length(d)))*(1.-smoothstep(.75,1.,t));
 }
 if(coverage<.01)discard;
 ALBEDO=vec3(.24,.008,.012);ROUGHNESS=.35;SPECULAR=.25;ALPHA=coverage*effect.b;
}
