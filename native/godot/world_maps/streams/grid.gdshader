shader_type spatial;
render_mode unshaded;
uniform vec3 display_color=vec3(.32,.36,.38);
uniform bool stream_enabled=false;
uniform sampler2D stream_channel:filter_linear,repeat_disable;
uniform vec4 stream_bounds=vec4(0,0,1,1);
varying vec2 world_xz;
void vertex(){world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 uv=(world_xz-stream_bounds.xy)/stream_bounds.zw;
 if(stream_enabled && all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.))) && texture(stream_channel,uv).r>.0001)discard;
 ALBEDO=mix(display_color/12.92,pow((display_color+vec3(.055))/1.055,vec3(2.4)),step(vec3(.04045),display_color));ROUGHNESS=1.;
}
