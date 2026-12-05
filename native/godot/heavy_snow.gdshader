shader_type spatial;
render_mode skip_vertex_transform,cull_disabled,depth_draw_never,diffuse_lambert_wrap,specular_disabled;
global uniform float weather_wind;
uniform vec3 anchor=vec3(0.0);
uniform float extent=12.0;
uniform float storm_clock=0.0;
uniform float strength=1.0;
uniform float pixels_per_unit=100.0;
uniform bool blizzard=false;
varying float opacity;
varying float powder;
float hash(float n){return fract(sin(n*127.1+311.7)*43758.5453);}
void vertex(){
 float id=float(INSTANCE_ID);float r=hash(id+1.0);float q=hash(id+131.0);
 powder=step(.91,r);
 float height=mix(5.0,9.0,q);float speed=mix(.45,1.15,r);
 float y=mod(q*height-storm_clock*speed,height);
 vec2 seed=vec2(hash(id+19.0),hash(id+71.0))*extent*2.0;
 vec2 drift=vec2(.8,.35)*storm_clock*weather_wind*(blizzard?1.7:.8);
 vec2 flutter=vec2(sin(storm_clock*(.6+r)+id),cos(storm_clock*(.8+q)+id))*.2;
 vec2 xy=anchor.xz+mod(seed+drift+flutter-anchor.xz+extent,extent*2.0)-extent;
 float edge=1.0-smoothstep(.8,1.0,max(abs(xy.x-anchor.x),abs(xy.y-anchor.z))/extent);
 float gust=.7+.3*sin(storm_clock*.65+xy.x*.18+xy.y*.12);
 y=mix(y,.12+q*.65,powder);
 vec3 center=vec3(xy.x,y,xy.y);
 float size=max(mix(.018,.055,q),mix(2.0,4.0,q)/max(pixels_per_unit,1.0));
 size=mix(size,mix(.3,.8,q),powder);
 opacity=mix(.65,.055*weather_wind*gust,powder)*edge*smoothstep(0.0,.12,y);
 opacity*=step(hash(id+311.0),clamp(strength*(blizzard?.85:.5),0.0,1.0));
 vec4 view=VIEW_MATRIX*vec4(center,1.0);
 view.xy+=VERTEX.xy*size*vec2(mix(1.,3.,powder),1.);
 VERTEX=view.xyz;NORMAL=vec3(0.,0.,1.);POSITION=PROJECTION_MATRIX*view;
}
void fragment(){
 vec2 p=UV*2.-1.;float a=exp(-dot(p,p)*mix(5.,3.,powder));
 a*=1.-smoothstep(.7,1.,length(p));
 ALBEDO=vec3(.9,.95,1.);ROUGHNESS=1.;ALPHA=a*opacity;
}
