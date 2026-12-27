shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D second_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D third_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform int kind;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	// Only the outward faces have a finish code. This keeps runoff off indoor walls.
	bool facade=COLOR.a<0.72;
	float code=round(COLOR.a*8.);
	float finish=facade?mod(code,3.):0.;
	vec4 t=texture(relief,UV);
	vec3 tint=COLOR.rgb;
	vec3 n=normalize(NORMAL);
	vec3 world_normal=mat3(INV_VIEW_MATRIX)*n;
	vec2 plane=abs(world_normal.y)>.7?wp.xz:vec2(dot(wp.xz,world_normal.zx*vec2(1.,-1.)),wp.y);
	vec4 w=texture(weather,plane/8.72);
	vec4 small=texture(weather,plane/2.73+vec2(.37,.19));
	float dirt=w.r*.63+small.a*.37;
	if(finish>.5){
		t=texture(second_map,UV);
		if(kind==0 && finish>1.5){t=texture(third_map,UV);}
		if(kind==1 && finish>1.5){
			// Edges of flaked limewash over an earlier course of red brick.
			float exposed=smoothstep(.68,.76,.72*w.a+.17*small.b+.11*t.a);
			t=mix(t,texture(third_map,UV),exposed);
			tint=mix(tint,vec3(.58,.34,.225),exposed);
		}
	}
	vec3 x=dFdx(VERTEX),y=dFdy(VERTEX);
	vec2 a=dFdx(UV),b=dFdy(UV);
	vec3 p=cross(y,n),q=cross(n,x);
	vec3 u=p*a.x+q*b.x,v=p*a.y+q*b.y;
	float k=inversesqrt(max(1e-15,max(dot(u,u),dot(v,v))));
	NORMAL=normalize(n+0.89*k*((t.g*2.-1.)*u+(t.b*2.-1.)*v));
	vec3 col=tint*t.r;
	float wet=0.;
	if(kind==4 || (kind==7 && COLOR.a>.9)){
		// Dark damp hollows and moss settle preferentially along recessed joints.
		wet=smoothstep(.53,.83,dirt+.13*w.b);
		float moss=smoothstep(.56,.79,w.a*.68+small.b*.32+.19*t.a)*(.25+.75*t.a);
		col*=1.02-.19*dirt-.27*wet;
		col=mix(col,vec3(.235,.173,.112),.36*smoothstep(.56,.84,.68*w.r+.32*small.b));
		col=mix(col,vec3(.218,.235,.108)*(.57+small.r),moss*.77);
	}else if(facade){
		float low=1.-smoothstep(.11,1.19,wp.y+.68*(.5-w.a)+.36*(.5-small.g));
		float height=mod(wp.y,3.18);
		float runoff=smoothstep(.28,.85,w.g*.49+small.g*.28+dirt*.23);
		float shadow=smoothstep(2.46,3.17,height);
		float streak=code>2.5?smoothstep(.0,.88,height)*runoff:0.;
		if(kind==0 || kind==5){
			col=mix(col,vec3(.36,.315,.25),.48*t.a);
		}else{
			col=mix(col,vec3(.42,.335,.225),.27*t.a);
		}
		float grime=.32*low+.26*shadow*runoff+.37*streak+.21*dirt+.12*runoff;
		col*=vec3(1.055)-grime*vec3(.94,1.,1.05);
		float moss=low*smoothstep(.38,.75,.49*small.b+.51*w.a+.17*t.a);
		col=mix(col,vec3(.225,.237,.108)*(.56+small.r),moss*.74);
	}else if(kind==2){
		col*=1.04-dirt*.23;
		col=mix(col,vec3(.31,.29,.15),.48*smoothstep(.68,.85,w.a*.6+small.b*.4+.11*t.a));
	}else if(kind==3){
		col=mix(col,vec3(.49,.406,.315),.36*smoothstep(.53,.85,dirt*.59+w.g*.41));
		col*=1.-.19*(1.-smoothstep(.0,.67,wp.y));
	}else if(kind==0 || kind==5){
		float base=1.-smoothstep(.12,1.04,wp.y+.55*(.5-w.a));
		col*=1.-.15*dirt-.29*base;
		col=mix(col,vec3(.22,.228,.127),.54*base*smoothstep(.39,.78,.49*small.b+.51*w.a+.17*t.a));
	}
	ALBEDO=pow(max(col,vec3(.001)),vec3(2.16));
	ROUGHNESS=.9-.42*wet;
	SPECULAR=.23+.08*wet;
}
