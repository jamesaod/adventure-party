shader_type spatial;
uniform sampler2D complexion : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 skin_color : source_color;
uniform vec3 eyes : source_color;
uniform vec4 lip_color : source_color = vec4(0.);
varying vec3 rest;
void vertex(){ rest=vec3(UV.x,UV2); }
void fragment(){
	// UV islands vary with each export. COLOR stores normalized bind-space landmarks.
	vec3 tex=texture(complexion,UV).rgb;
	float mask=smoothstep(.22,.55,tex.r)*smoothstep(.18,.31,tex.g);
	vec3 pigment=tex;
	tex=mix(tex,textureLod(complexion,UV,3.).rgb,.4*mask);
	vec2 eye=vec2(COLOR.g-.171,COLOR.b-.552);
	float iris=(1.-smoothstep(.022,.035,length(eye)))*COLOR.a;
	iris*=smoothstep(.010,.035,tex.r)*(1.-smoothstep(.20,.34,tex.r));
	float white=(1.-smoothstep(.70,1.12,length(eye/vec2(.09,.042))))*(1.-smoothstep(1.1,1.75,tex.r/max(tex.g,.01)))*COLOR.a;
	vec3 ratio=skin_color/vec3(.81,.452,.335);
	vec3 face=tex*mix(ratio,vec3(1.),white);
	vec3 rose=tex*mix(ratio,vec3(.92,.81,.77),.29+.27*skin_color.r);
	// Erin's unfiltered red/green ratio rises from ~1.9 on skin to 2.6–3.3
	// on both lips. Follow the upward turn of her smile at the corners.
	vec2 delta=vec2(COLOR.g,COLOR.b-.192-.016*smoothstep(.04,.14,COLOR.g));
	float region=COLOR.a*(1.-smoothstep(.88,1.08,length(delta/vec2(.161,.056))));
	float red_green=pigment.r/max(pigment.g,.01);
	float feather=min(.21,.42*fwidth(red_green));
	float coverage=region*smoothstep(2.10-feather,2.56+feather,red_green);
	// The smile has a small unpigmented break along the closed seam.
	float seam=1.-smoothstep(.62,1.18,length(vec2(COLOR.g/.034,(COLOR.b-.191)/.010)));
	coverage=max(coverage,COLOR.a*seam);
	vec3 dyed=lip_color.rgb*(pigment.r/.434)*(1.-.26*seam)*mix(.62,1.,sqrt(skin_color.r));
	// Natural uses the source pigment. Avoid amplifying tiny blue-channel
	// variations into islands of skin on the lower lip.
	float lip=coverage*.60;
	float skin=smoothstep(.10,.36,pigment.r)*(1.-max(white,lip));
	face=mix(face,skin_color*vec3(.94,.905,.89),.39*skin);
	face=mix(face,rose,lip);
	face=mix(face,dyed,coverage*lip_color.a);
	face=mix(face,eyes*(.25+tex.r*4.),iris*.62);
	vec3 torso=skin_color*texture(grain,rest.xy*5.).rgb;
	ALBEDO=mix(torso,face,smoothstep(.16,1.,COLOR.r));
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=smoothstep(.16,1.,COLOR.r);
	ROUGHNESS=.69;
	SPECULAR=.27;
}
