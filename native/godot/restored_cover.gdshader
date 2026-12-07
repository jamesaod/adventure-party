shader_type spatial;
varying float trail_pressure;
#include "res://grass_trail.gdshaderinc"
render_mode cull_disabled, diffuse_burley;
uniform bool freeze_wind=false;
uniform float grass_height=1.0;
uniform sampler2D unit_clearance : filter_linear, repeat_disable;
#include "res://snow_surface.gdshaderinc"
varying vec2 ground_root;
uniform float wind = 0.16;
varying vec3 tint;
void vertex() {
    ground_root=MODEL_MATRIX[3].xz;
    vec4 trail=texture(unit_clearance,(ground_root+64.0)/128.0);float clear=trail.r;trail_pressure=trail.g;
    VERTEX.y*=grass_height*(1.0-clear);
    VERTEX=grass_trail_bend(VERTEX,MODEL_MATRIX,trail);
    float clock=freeze_wind?0.0:TIME;
    vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz / 0.4921259843;
    float h = max(VERTEX.y,0.0);
    float phase = MODEL_MATRIX[3].x*0.71+MODEL_MATRIX[3].z*0.43;
    float wave = sin(world.x*0.65+world.z*0.48+clock*1.7);
    float gust = sin(world.x*0.19-world.z*0.27+clock*0.8);
    float bend = (0.35+wave*0.45+gust*0.3)*wind*h*h;
    float flutter = sin(clock*5.0+phase+VERTEX.y*8.0)*wind*0.035*h;
    vec3 offset = vec3(bend+flutter,-abs(bend)*0.14,bend*0.42);
    VERTEX += (inverse(MODEL_MATRIX)*vec4(offset*0.4921259843,0.0)).xyz;
    NORMAL = normalize(NORMAL+vec3(-bend*0.3,0.0,-bend*0.15));
    tint = INSTANCE_CUSTOM.rgb;
}
void fragment() {
    if (!FRONT_FACING) NORMAL = -NORMAL;
    float ribs = 0.94+0.06*cos(UV.x*80.0+sin(UV.y*14.0));
    float vein = exp(-abs(UV.x-0.5)*80.0);
    float edge = smoothstep(0.36,0.5,abs(UV.x-0.5));
    vec3 color = tint * ribs * mix(0.68,1.1,smoothstep(0.0,0.6,UV.y));
    color = mix(color,color*1.18,vein*0.4);
    color = mix(color,vec3(0.23,0.16,0.055),edge*0.1);
    float tag = UV2.x;
    if (tag > 1.5 && tag < 2.5) color = vec3(0.23,0.15,0.065)*mix(0.7,1.25,UV.y);
    if (tag > 2.5 && tag < 3.5) color = vec3(0.73,0.72,0.59)*ribs;
    if (tag > 3.5 && tag < 4.5) color = vec3(0.19,0.045,0.32)*mix(0.7,1.5,UV.y);
    if (tag > 4.5) color = vec3(0.66,0.41,0.025)*ribs;
    ALBEDO = mix(color,vec3(0.78,0.83,0.88),snow_cover_at(ground_root)*0.85);
    BACKLIGHT = color*0.6;
    ALBEDO*=1.0-trail_pressure*.22;ROUGHNESS = mix(0.6,0.83,edge);
    SPECULAR = 0.3;
}
