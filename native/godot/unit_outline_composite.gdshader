shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D silhouettes : filter_linear;
uniform sampler2D cover_depth : filter_nearest;
uniform vec2 pixels=vec2(1.0);
void vertex(){POSITION=vec4(VERTEX.xy,1.0,1.0);}
vec4 outline_sample(vec2 uv){vec4 p=texture(silhouettes,uv);if(p.b>.4&&p.b<.6)p.a=0.;return p;}
void fragment(){
 vec2 uv=SCREEN_UV;vec4 center=outline_sample(uv);
 float coverage=0.0;vec4 edge=vec4(0.0);

 // Original silhouette dilation: twelve directions, half a screen pixel.
 for(int i=0;i<12;i++){
  float a=float(i)*0.5235987756;vec4 p=outline_sample(uv+vec2(cos(a),sin(a))*pixels);
  if(p.a>coverage){coverage=p.a;edge=p;}
 }
 float ring=max(0.0,coverage-center.a);
 if(ring<0.001)discard;
 vec2 size=vec2(textureSize(silhouettes,0));
 vec4 reference=edge;
 for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++){
  vec4 p=texelFetch(silhouettes,clamp(ivec2(uv*size)+ivec2(x,y),ivec2(0),ivec2(size)-ivec2(1)),0);
  if(p.b>.4&&p.b<.6)p.a=0.;
  if(p.a>reference.a)reference=p;
 }
 vec3 encoded=reference.rgb;
 float depth=encoded.r+encoded.g/255.0;
 vec4 cover=texture(cover_depth,uv);
 float front=cover.r+cover.g/255.0;
 bool hidden=cover.a>0.5 && front>depth+0.00005;
 // Only registered walls/trees may reveal an otherwise occluded unit.
 // Snow, terrain and grass must not expose the hidden body silhouette.
 if(!hidden)discard; // Visible actors need no extra silhouette border.
 ALBEDO=hidden?(encoded.b>0.5?vec3(1.0,0.3412,0.3412):vec3(0.349,0.6667,1.0)):vec3(0.01176,0.01569,0.01961);
 ALPHA=ring*(hidden?0.88:0.85);
}
