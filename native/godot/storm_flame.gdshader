shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

float hash(vec2 p) {
    vec3 q = fract(p.xyx*vec3(.1031,.103,.0973));
    q += dot(q, q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
    vec2 i=floor(p), t=fract(p);
    t=t*t*(3.-2.*t);
    return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),
               mix(hash(i+vec2(0,1)),hash(i+1.),t.x),t.y);
}

void fragment() {
    float y=UV.y;
    vec2 flow=vec2(UV.x*7.,y*2.1-TIME*2.65);
    flow.x+=(noise(flow*.83)-.5)*1.45*y;
    float tongue=noise(flow)*.56+noise(flow*2.25)*.30+noise(flow*4.5)*.14;
    float edge=1.-smoothstep(.52,1.,abs(UV.x*2.-1.));
    float heat=(tongue+.08)*edge-y*.94;
    vec3 coal=vec3(1.15,.053,.002);
    ALBEDO=mix(coal,vec3(2.7,.65,.028),smoothstep(.0,.33,heat));
    ALBEDO+=vec3(.8,1.,.31)*smoothstep(.26,.64,heat);
    ALPHA=smoothstep(-.08,.17,heat)*smoothstep(.0,.11,y);
}
