shader_type spatial;
render_mode cull_disabled;
uniform bool turned=false;
varying vec3 cloth;
varying float seam;
void vertex(){
 cloth=COLOR.g>.5 ? vec3(UV,0.0) : VERTEX;
 seam=COLOR.r;
}
void fragment(){
 vec2 warp=vec2(cloth.x+.67*cloth.z,cloth.y+.4*cloth.z);
 float fleck=fract(sin(dot(floor(warp*560.0),vec2(13.61,73.15)))*753.351);
 float weft=sin(warp.x*1361.)*sin(warp.y*1477.);
 float edge=1.-smoothstep(.002,.008,seam);
 ALBEDO=vec3(.755,.633,.458)*(.91+.14*fleck+.033*weft-.095*edge);
 ROUGHNESS=.88;
 if(!FRONT_FACING){ NORMAL=-NORMAL; if(!turned){ALBEDO*=.52;} else {EMISSION=ALBEDO*vec3(.32,.30,.27);}; }
}
