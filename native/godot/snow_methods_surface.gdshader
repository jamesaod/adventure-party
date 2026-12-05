shader_type spatial;
render_mode cull_disabled;
global uniform vec3 snow_ambient_irradiance;
global uniform float snow_light_normalization;
uniform sampler2D sky_map:source_color,filter_nearest,repeat_disable;
uniform sampler2D surface_map:filter_linear,repeat_disable;
uniform sampler2D history_map:filter_linear,repeat_disable;
uniform float snow_depth=.08;
uniform bool persistent=false;
varying float thickness;
float hash(vec3 p){return fract(sin(dot(p,vec3(12.9898,78.233,45.164)))*43758.5453);}
float noise(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
vec2 chart(vec2 uv){return (uv*220.+.5)/221.;}
vec4 surface(vec2 uv){return texture(surface_map,chart(uv));}
vec3 base_point(vec2 uv){return vec3((uv.x-.5)*5.5,surface(uv).r,(uv.y-.5)*5.5);}
vec3 base_normal(vec2 uv){vec2 d=vec2(1./221.,0.);vec3 p=base_point(uv);vec3 a=base_point(uv+d),b=base_point(uv-d),c=base_point(uv+d.yx),e=base_point(uv-d.yx);if(surface(uv+d).b<.9)a=p;if(surface(uv-d).b<.9)b=p;if(surface(uv+d.yx).b<.9)c=p;if(surface(uv-d.yx).b<.9)e=p;return normalize(cross(c-e,a-b)+vec3(0,1e-8,0));}
float amount(vec2 uv){if(surface(uv).b<.9)return 0.;if(persistent)return texture(history_map,chart(uv)).r;vec4 s=surface(uv);float exposure=0.;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)exposure+=step(texture(sky_map,uv+vec2(float(x),float(y))/512.).r*4.,s.r+.009)/9.;vec3 p=base_point(uv);float jitter=.57*noise(p*8.)+.28*noise(p*16.)+.15*noise(p*32.);return snow_depth*exposure*clamp(s.g+(jitter-.5)*.22,0.,1.);}
vec3 displaced(vec2 uv){return base_point(uv)+base_normal(uv)*amount(uv);}
void vertex(){thickness=amount(UV);VERTEX+=NORMAL*(thickness+.0005);vec2 d=vec2(1./221.,0.);if(surface(UV+d).b>.9&&surface(UV-d).b>.9&&surface(UV+d.yx).b>.9&&surface(UV-d.yx).b>.9)NORMAL=normalize(cross(displaced(UV+d.yx)-displaced(UV-d.yx),displaced(UV+d)-displaced(UV-d)));}
void fragment(){if(thickness<.001)discard;ALBEDO=vec3(.902,.916,.930)/snow_light_normalization;ROUGHNESS=.94;SPECULAR=.2;IRRADIANCE=vec4(snow_ambient_irradiance,1.);}
