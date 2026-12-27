shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool masonry=false;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec4 t=texture(relief,UV);
 vec3 n=normalize(NORMAL);
 vec3 x=dFdx(VERTEX),y=dFdy(VERTEX);
 vec2 a=dFdx(UV),b=dFdy(UV);
 vec3 p=cross(y,n),q=cross(n,x);
 vec3 u=p*a.x+q*b.x,v=p*a.y+q*b.y;
 float k=inversesqrt(max(1e-15,max(dot(u,u),dot(v,v))));
 NORMAL=normalize(n+0.92*k*((t.g*2.-1.)*u+(t.b*2.-1.)*v));
 vec3 col=COLOR.rgb*t.r;
 if(masonry)col=mix(col,vec3(.44,.394,.32),.39*t.a);
 float damp=smoothstep(.0,1.1,wp.y+.15*sin(wp.x*5.+wp.z*2.));
 col*=mix(.79,1.,mix(damp,1.,abs(n.y)*.18));
 ALBEDO=pow(max(col,vec3(.001)),vec3(2.16));
 ROUGHNESS=.88;
 SPECULAR=.23;
}
