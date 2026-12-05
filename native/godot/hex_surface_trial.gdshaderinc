uniform bool hex_trial=false;
uniform sampler2D hex_weights : filter_linear, repeat_disable;
vec4 hex_surface(vec2 p){
 vec2 uv=(p-vec2(-15.0,7.7942286)+12.0)/24.0;
 if(any(lessThan(uv,vec2(0.0)))||any(greaterThan(uv,vec2(1.0))))return vec4(1.0,0.0,0.0,0.0);
 return texture(hex_weights,uv);
}

float hex_bare(vec2 p){
 vec4 weights=hex_surface(p);
 return clamp((weights.g+weights.b)*weights.a,0.0,1.0);
}
