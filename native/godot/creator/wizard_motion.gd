extends RefCounted
var mats=[]
var swing=Vector3.ZERO
var speed=Vector3.ZERO
var previous=Vector3.ZERO
func setup(c):
	var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform mat4 head_space;
uniform mat4 to_actor;
uniform mat4 to_chest;
uniform vec3 swing;
uniform vec4 dye:source_color;
uniform bool beard;
varying vec3 fiber_pos;
void vertex(){
	vec3 p=(to_actor*vec4(VERTEX,1.)).xyz;
	vec3 rest=(head_space*vec4(p,1.)).xyz;
	fiber_pos=rest;
	vec3 chest=(to_chest*vec4(p,1.)).xyz;
	float free=1.-smoothstep(1.365,1.615,rest.y);
	vec3 root=vec3(rest.x,1.61,rest.z);
	vec3 hanging=(inverse(head_space)*vec4(root,1.)).xyz;
	hanging.y+=rest.y-1.61;
	p=mix(p,hanging,.55*free)+swing*free;
	chest=(to_chest*vec4(p,1.)).xyz;
	float cover=1.-smoothstep(1.525,1.615,chest.y);
	if(beard || rest.z>.035){
		float front=.237-.083*smoothstep(1.39,1.55,chest.y)-.26*abs(chest.x);
		chest.z+=cover*max(0.,front-chest.z)*.92;
	}else{
		chest.z=mix(chest.z,min(chest.z,-.217+.14*abs(chest.x)),cover);
	}
	VERTEX=(inverse(to_actor)*inverse(to_chest)*vec4(chest,1.)).xyz;
}
void fragment(){
	float phase=340.*(fiber_pos.x+.23*fiber_pos.z)+1.5*sin(37.*fiber_pos.y);
	float fine=1.-smoothstep(.65,3.,fwidth(phase));
	ALBEDO=dye.rgb*(.94+.095*fine*sin(phase));
	ROUGHNESS=beard ? .72 : .61;
	SPECULAR=.31;
}"""
	for obj in [c.parts.SageBeard,c.parts.SageWaves]:
		for i in obj.mesh.get_surface_count():
			var mat=ShaderMaterial.new()
			mat.shader=shader
			mat.set_shader_parameter("dye",obj.mesh.surface_get_material(i).albedo_color)
			mat.set_shader_parameter("beard",obj==c.parts.SageBeard)
			obj.set_surface_override_material(i,mat)
			mats.append(mat)
func update(c,dt):
	if not c.parts.SageBeard.visible and not c.parts.SageWaves.visible:
		previous=Vector3.ZERO
		return
	if mats.is_empty():setup(c)
	var sk=c.parts.Head.get_parent()
	var local=c.actor.global_transform.affine_inverse()*sk.global_transform
	var frames=[]
	for name in ["Head","Spine_03"]:
		var id=sk.find_bone(name)
		frames.append(local*sk.get_bone_global_rest(id)*sk.get_bone_global_pose(id).affine_inverse()*local.affine_inverse())
	var pivot=frames[0].affine_inverse()*Vector3(0,1.61,.098)
	if previous==Vector3.ZERO:previous=pivot
	var wind=[.004,0.,.009,.024,.044,0.][c.pose.selected]
	var force=(previous-pivot).limit_length(.024)*1.6-Vector3.BACK*wind
	previous=pivot
	for i in 5:
		var h=minf(dt,.06)/5.
		speed+=((force-swing)*126.-speed*15.)*h
		swing+=speed*h
	for mat in mats:
		mat.set_shader_parameter("head_space",frames[0])
		mat.set_shader_parameter("to_chest",frames[1])
		mat.set_shader_parameter("to_actor",local)
		mat.set_shader_parameter("swing",swing)


