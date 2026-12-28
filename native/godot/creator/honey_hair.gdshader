shader_type spatial;
render_mode cull_disabled;
uniform sampler2D honey : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform bool rigid_cut=true;
uniform vec2 swing;
uniform bool tucked=false;
uniform bool waves=false;
uniform bool austria=false;
uniform bool faceted_study=false;
uniform bool erin=false;
uniform sampler2D body_surface : filter_linear, repeat_disable;
uniform mat4 to_chest=mat4(1.);
uniform mat4 to_head=mat4(1.);
uniform float collar;
varying vec3 lock_position;
void vertex(){
	lock_position=VERTEX;
	if(tucked){
		float crown=smoothstep(-.02,.07,VERTEX.y);
		VERTEX.xz*=1.-(erin ? .12*smoothstep(-.09,.015,VERTEX.z) : .16)*crown;
		VERTEX.y=min(VERTEX.y,.069+.12*max(0.,VERTEX.y-.069));
	}
	if(!rigid_cut){
		float weight=smoothstep(.062,.125,-VERTEX.y);
		VERTEX.x+=weight*.023*swing.y;
		VERTEX.z-=weight*.014*swing.x;
		// The longer cut falls behind the shoulders. Follow the moving torso
		// and keep the thickness of each lock over the collar and cloak.
		if(waves && collar>0.){
			vec3 p=(to_chest*vec4(VERTEX,1.)).xyz;
			float low=smoothstep(.095,.192,-VERTEX.y);
			float side=smoothstep(.03,.13,abs(p.x));
			float fall=1.-smoothstep(1.515,1.640,p.y);
			float limit=collar-.035*side-.013+max(0.,swing.x)*.035;
			float thickness=clamp(-VERTEX.z-.068,0.,.08);
			p.z-=smoothstep(.046,.115,-VERTEX.y)*fall*max(0.,p.z+limit+.66*thickness);
			// Let the tips fall when a forward lean lifts the nape.
			float lift=max(0.,p.y-1.516);
			p.y-=low*(.021+.83*lift);
			p.z-=low*max(0.,p.z+limit+.5*thickness);
			VERTEX=(to_head*vec4(p,1.)).xyz;
		}
	}
	if(erin && !rigid_cut && collar>0. && lock_position.y<-.065){
		vec3 p=(to_chest*vec4(VERTEX,1.)).xyz;
		float rear=1.-smoothstep(-.041,.016,lock_position.z);
		float end_weight=smoothstep(.062,.141,-lock_position.y);
		// Let the back fall along the chest axis as the neck pitches forward.
		float fall=1.708+lock_position.y*1.08;
		p.y-=rear*end_weight*clamp(p.y-fall,0.,.067);
		vec2 sample_uv=(p.xy-vec2(-.19,1.30))/vec2(.38,.31);
		vec2 body=textureLod(body_surface,sample_uv,0.).rg;
		float drape=smoothstep(1.595,1.66,p.y);
		float extra=max(0.,collar-.139);
		float bz=min(p.z,body.r-.009-extra+.22*min(0.,lock_position.z+.041));
		float fz=max(p.z,body.g+.006+extra);
		float goal=mix(fz,bz,rear);
		p.z=mix(p.z,goal,end_weight*(1.-drape));
		VERTEX=(to_head*vec4(p,1.)).xyz;
	}
}
void fragment(){
	// Liv's fine atlas grain becomes conspicuous when stretching its narrow range.
	// Use a slightly wider footprint up close, retaining automatic distance filtering.
	vec3 color=texture(honey,UV).rgb;
	if(waves){
		float footprint=length(fwidth(UV)*vec2(textureSize(honey,0)));
		float close_weight=1.-smoothstep(1.,3.,footprint);
		color=mix(color,textureLod(honey,UV,.95).rgb,.8*close_weight);
	}
	// Let the actual lock planes catch light without adding geometry.
	// Clamp very sharp edges and leave fine triangles soft at combat size.
	vec3 plane=cross(dFdx(VERTEX),dFdy(VERTEX));
	plane*=inversesqrt(max(dot(plane,plane),1e-18));
	float align=dot(plane,NORMAL);
	float strength=smoothstep(.35,.84,abs(align))*(1.-smoothstep(.0015,.004,length(fwidth(VERTEX))));
	NORMAL=normalize(mix(NORMAL,plane*sign(align),.64*strength));
	// Use only the map's linear luminance. The selected dye owns the hue.
	float light=dot(color,vec3(.2126,.7152,.0722));
	if (!austria) {
		// Align each map's bright locks with the dye. Liv's waves have
		// a narrower range, while the Guard bob has a long highlight tail.
		float value=light/.425;
		if(waves || faceted_study){
			float anchor=erin ? .055 : (waves ? .064 : .030);
			float contrast=erin ? .94 : (waves ? 2.85 : 1.12);
			float level=pow(max(light/anchor,.0001),contrast);
			// Roll off the brightest planes without clipping them to a flat band.
			float excess=max(level-1.,0.);
			value=min(level,1.)+.42*excess/(.42+excess);
		}
		float high=smoothstep(.17,.56,value*.425);
		float brightness=dot(tint,vec3(.2126,.7152,.0722));
		// Deepen the selected hue between locks and soften it at the crest.
		float peak=max(max(tint.r,tint.g),max(tint.b,.0001));
		vec3 low=mix(tint,tint*tint/peak,.42*smoothstep(.10,.40,brightness));
		ALBEDO=mix(low,mix(tint,vec3(brightness),.30),high)*value;
	} else {
		// Keep the male Austrian sweep's existing response.
		ALBEDO=tint*clamp(pow(max(light/.10049,.0001),.65),.34,1.78);
	}
	// A small value difference between adjoining planes, stable as
	// the character rotates. Use rest positions so swing cannot flicker.
	vec3 facet=cross(dFdx(lock_position),dFdy(lock_position));
	facet*=inversesqrt(max(dot(facet,facet),1e-18));
	float side=FRONT_FACING ? 1. : -1.;
	ALBEDO*=1.+strength*(.045+.22*side*dot(facet,vec3(.52,-.77,.37)));
	ROUGHNESS=faceted_study ? .78 : .69;
	SPECULAR=faceted_study ? .12 : (waves ? .34 : .21);
}
