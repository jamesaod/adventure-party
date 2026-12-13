shader_type spatial;
uniform vec3 display_color=vec3(.23,.26,.27);
uniform bool stream_enabled=false;
uniform sampler2D stream_channel:filter_linear,repeat_disable;
uniform vec4 stream_bounds=vec4(0,0,1,1);
uniform vec2 board_size=vec2(12.,10.);
varying vec2 world_xz;
bool on_board(vec2 p){
 float r=round(p.y/1.299038105676);float q=round(p.x/1.5-r*.5);
 float nearest=1e20;vec2 best=vec2(q,r);
 for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){
  vec2 c=vec2(q+float(x),r+float(y));vec2 center=vec2((c.x+c.y*.5)*1.5,c.y*1.299038105676);
  float d=dot(p-center,p-center);if(d<nearest){nearest=d;best=c;}
 }
 float col=best.x+floor(best.y/2.);
 return col>=-floor(board_size.x/2.)&&col<board_size.x-floor(board_size.x/2.)&&best.y>=-floor(board_size.y/2.)&&best.y<board_size.y-floor(board_size.y/2.);
}
void vertex(){world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 uv=(world_xz-stream_bounds.xy)/stream_bounds.zw;
 if(stream_enabled && on_board(world_xz) && all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.))) && texture(stream_channel,uv).r>.0001)discard;
 ALBEDO=mix(display_color/12.92,pow((display_color+vec3(.055))/1.055,vec3(2.4)),step(vec3(.04045),display_color));ROUGHNESS=1.;
}
