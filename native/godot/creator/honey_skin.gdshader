shader_type spatial;
uniform sampler2D complexion : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 skin_color : source_color;
uniform bool austria=false;
uniform bool liv=false;
uniform bool crown=false;
uniform bool chiseled=false;
uniform vec3 eyes : source_color;
uniform vec4 lip_color : source_color = vec4(0.);
varying vec3 bind_position;
void vertex(){ bind_position=vec3(austria ? (COLOR.r-.5)*.25 : UV.x,UV2); }
void fragment(){
	vec3 tex=texture(complexion,UV).rgb;
	vec2 q=UV*256.0;
	vec2 eye=vec2(abs(q.x-128.)-46.5,q.y-(liv ? 48. : 54.));
	if(austria)eye=vec2(abs(q.x-128.)-47.5,q.y-55.);
	if(crown)eye=vec2(abs(q.x-128.)-47.,q.y-59.);
	if(chiseled)eye=vec2(abs(q.x-128.)-48.,q.y-55.);
	float iris=1.-smoothstep(5.0,7.0,length(eye));
	iris*=smoothstep(0.014,0.039,tex.r)*(1.-smoothstep(.21,.38,tex.r));
	// Derive lip coverage from the rose pigment in the undyed atlas.
	// The falloff excludes unrelated features, including at lower mip levels.
	float mouth=1.-smoothstep(.86,1.22,length((q-vec2(128.,137.))/vec2(36.,18.)));
	float lip=mouth*smoothstep(.76,1.05,tex.b/max(tex.g,.01))*smoothstep(2.5,4.4,tex.r/max(tex.g,.01));
	if(austria){
		mouth=1.-smoothstep(.86,1.22,length((q-vec2(128.,136.))/vec2(36.,18.)));
		lip=mouth*smoothstep(.64,.90,tex.b/max(tex.g,.01))*smoothstep(2.5,4.4,tex.r/max(tex.g,.01));
	}
	if(liv){
		mouth=1.-smoothstep(.90,1.18,length((q-vec2(128.,132.))/vec2(37.,16.)));
		lip=mouth*smoothstep(2.38,3.25,tex.r/max(tex.g,.008))*smoothstep(.48,.67,tex.b/max(tex.g,.008));
	}
	if(crown || chiseled){
		mouth=1.-smoothstep(.78,1.16,length((q-vec2(128.,141.))/vec2(39.,15.)));
		lip=mouth*smoothstep(1.95,2.8,tex.r/max(tex.g,.01))*smoothstep(.53,.74,tex.b/max(tex.g,.01));
	}
	float white=(1.-smoothstep(.75,1.15,length(eye/vec2(19.,7.))))*(1.-smoothstep(1.1,1.75,tex.r/max(tex.g,.01)));
	vec3 ratio=skin_color/(liv ? vec3(.58,.318,.225) : vec3(.93,.447,.32));
	if(austria)ratio=skin_color/vec3(.64,.336,.227);
	if(crown)ratio=skin_color/vec3(.66,.35,.24);
	if(chiseled)ratio=skin_color/vec3(.72,.40,.265);
	vec3 face=tex*mix(ratio,vec3(1.),white);
	vec3 rose=tex*mix(ratio,liv ? vec3(1.46,1.34,1.48) : vec3(.87,.88,.83),.29+.27*skin_color.r);
	// Keep the folds and highlights from the original red channel inside the same mask.
	vec3 dyed=lip_color.rgb*(tex.r/(liv ? .20 : .56))*mix(.55,1.,sqrt(skin_color.r));
	rose=mix(rose,dyed,.96*lip_color.a);
	// Desaturate baked-in light and shadow only on skin. Leave the
	// selected iris, lips and dark features at their own values.
	float skin=smoothstep(.13,.38,tex.r)*(1.-max(white,lip));
	face=mix(face,skin_color*vec3(.94,.905,.89),.28*skin);
	face=mix(face,rose,lip);
	face=mix(face,eyes*(.25+tex.r*4.),iris);
	float neck=1.-smoothstep(1.550,1.61,bind_position.y);
	vec3 torso=skin_color*texture(grain,bind_position.xy*5.).rgb;
	if(austria){
		neck=1.-smoothstep(1.578,1.625,bind_position.y);
		neck=max(neck,(1.-smoothstep(1.614,1.645,bind_position.y))*(1.-smoothstep(.040,.064,bind_position.z)));
	}
	if(liv){
		// Fade to the common body finish over the scalp and nape.
		float nape=1.-smoothstep(-.026,.028,bind_position.z);
		float scalp_top=smoothstep(1.777,1.816,bind_position.y);
		neck=max(neck,max(nape,scalp_top));
		neck=max(neck,1.-smoothstep(1.567,1.612,bind_position.y));
	}
	ALBEDO=mix(face,torso,neck);
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=(liv ? .45 : .58)*(1.-neck);
	ROUGHNESS=.69;
	SPECULAR=.27;
}
