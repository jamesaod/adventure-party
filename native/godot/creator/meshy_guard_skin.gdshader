shader_type spatial;
uniform sampler2D complexion : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 skin_color : source_color;
uniform vec3 eyes : source_color;
uniform vec4 lip_color : source_color = vec4(0.);
varying vec3 bind_position;
void vertex(){ bind_position=vec3(UV.x,UV2); }
void fragment(){
	vec3 pigment=texture(complexion,UV).rgb;
	vec3 tex=pigment;
	float mask=smoothstep(.22,.55,tex.r)*smoothstep(.18,.31,tex.g);
	tex=mix(tex,textureLod(complexion,UV,3.).rgb,.38*mask);
	vec2 q=vec2(128.+46.5+(COLOR.g-.18)*190.,54.+(COLOR.b-.547)*190.);
	vec2 eye=vec2(abs(q.x-128.)-46.5,q.y-(54.));
	float iris=1.-smoothstep(5.0,7.0,length(eye));
	iris*=smoothstep(0.014,0.039,tex.r)*(1.-smoothstep(.21,.38,tex.r));
	// Derive lip coverage from the rose pigment in the undyed atlas.
	// The falloff excludes unrelated features, including at lower mip levels.
	float mouth=1.-smoothstep(.86,1.22,length(vec2(COLOR.g/.37,(COLOR.b-.21)/.077)));
	float lip=COLOR.a*mouth*smoothstep(.76,1.05,tex.b/max(tex.g,.01))*smoothstep(2.5,4.4,tex.r/max(tex.g,.01));
	float white=(1.-smoothstep(.75,1.15,length(eye/vec2(19.,7.))))*(1.-smoothstep(1.1,1.75,tex.r/max(tex.g,.01)));
	vec3 ratio=skin_color/(vec3(.84,.43,.278));
	vec3 face=tex*mix(ratio,vec3(1.),white);
	vec3 rose=tex*mix(ratio,vec3(.87,.88,.83),.29+.27*skin_color.r);
	// Scaleguard's warm lip pigment has little blue. Separate it from
	// complexion before smoothing using the measured red/green transition.
	vec2 delta=vec2(COLOR.g,COLOR.b-.164-.013*smoothstep(.05,.14,COLOR.g));
	float region=COLOR.a*(1.-smoothstep(.88,1.10,length(delta/vec2(.158,.065))));
	float red_green=pigment.r/max(pigment.g,.01);
	float feather=min(.51,.42*fwidth(red_green));
	float coverage=region*smoothstep(2.65-feather,3.74+feather,red_green);
	vec3 dyed=lip_color.rgb*(pigment.r/.438)*mix(.62,1.,sqrt(skin_color.r));
	// Desaturate baked-in light and shadow only on skin. Leave the
	// selected iris, lips and dark features at their own values.
	float skin=smoothstep(.13,.38,tex.r)*(1.-max(white,lip));
	face=mix(face,skin_color*vec3(.94,.905,.89),.28*skin);
	face=mix(face,rose,lip);
	face=mix(face,dyed,coverage*lip_color.a);
	face=mix(face,eyes*(.25+tex.r*4.),iris*COLOR.a*.32);
	float neck=1.-smoothstep(.25,1.,COLOR.r);
	vec3 torso=vec3(.98)*skin_color*texture(grain,bind_position.xy*5.).rgb;
	ALBEDO=mix(face,torso,neck);
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=(1.-neck);
	ROUGHNESS=.69;
	SPECULAR=.27;
}
