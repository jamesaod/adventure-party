extends RefCounted
# A render-only rounded join. Both source parts stay in their own rest space.
var panels=[]
var size3
func volume(f):
 var layers:Array[Image]=[]
 for z in size3.z:
  layers.append(Image.create_from_data(size3.x,size3.y,false,Image.FORMAT_RH,f.get_buffer(size3.x*size3.y*2)))
 var tex=ImageTexture3D.new()
 var err=tex.create(Image.FORMAT_RH,size3.x,size3.y,size3.z,false,layers)
 assert(err==OK)
 return tex
func attach(nodes,folder,label,sex):
 var f=FileAccess.open(folder+"/Finish/"+label+".sdf",FileAccess.READ)
 size3=Vector3i(f.get_32(),f.get_32(),f.get_32())
 var step=f.get_float()
 var first=f.get_buffer(12).to_vector3_array()[0]
 var sh=Shader.new()
 sh.code=FileAccess.get_file_as_string(folder+"/yoke.gdshader")
 for s in [1,-1]:
  var pivot=f.get_buffer(12).to_vector3_array()[0]
  var mat=ShaderMaterial.new()
  mat.shader=sh
  var offset=pivot-Vector3(0,.044,0)
  var box=MeshInstance3D.new()
  box.mesh=BoxMesh.new()
  box.mesh.size=Vector3(.27,.36,.386)
  box.position=offset
  box.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  box.material_override=mat
  nodes.Chest.add_child(box)
  mat.set_shader_parameter("body_map",volume(f))
  mat.set_shader_parameter("arm_map",volume(f))
  mat.set_shader_parameter("pivot",pivot)
  mat.set_shader_parameter("corner",first-Vector3.ONE*step*.5)
  mat.set_shader_parameter("span",Vector3(size3)*step)
  mat.set_shader_parameter("offset",offset)
  mat.set_shader_parameter("inner",.077 if sex else .067)
  mat.set_shader_parameter("width",.062 if sex else .052)
  panels.append([mat,nodes["Sleeve "+str(s)]])
  var cuff=nodes["Forearm "+str(s)]
  cuff.material_override=cuff.material_override.duplicate()
  cuff.material_override.set_shader_parameter("turned",true)
 assert(f.get_position()==f.get_length())
 f.close()
func sync(nodes):
 for pair in panels:
  pair[0].set_shader_parameter("arm",pair[1].transform.affine_inverse()*nodes.Chest.transform)
