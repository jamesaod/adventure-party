extends RefCounted
# Each profile stores a shared outfit ID. The matching cut follows body swaps.
const KEYS=["EverydayLinen","WorkLinen"]
static var sources={}
static var textures={}
static func read(path,key):
 var file=FileAccess.open(path+key+".bin",FileAccess.READ)
 var mesh=ArrayMesh.new()
 for i in 2:
  var n=file.get_32()
  var count=file.get_32()
  var a=[]
  a.resize(Mesh.ARRAY_MAX)
  a[Mesh.ARRAY_VERTEX]=file.get_buffer(12*n).to_vector3_array()
  a[Mesh.ARRAY_NORMAL]=file.get_buffer(12*n).to_vector3_array()
  if not i:
   a[Mesh.ARRAY_TANGENT]=file.get_buffer(16*n).to_float32_array()
   a[Mesh.ARRAY_COLOR]=file.get_buffer(16*n).to_color_array()
   a[Mesh.ARRAY_TEX_UV]=file.get_buffer(8*n).to_vector2_array()
   a[Mesh.ARRAY_TEX_UV2]=file.get_buffer(8*n).to_vector2_array()
  a[Mesh.ARRAY_BONES]=file.get_buffer(16*n).to_int32_array()
  a[Mesh.ARRAY_WEIGHTS]=file.get_buffer(16*n).to_float32_array()
  a[Mesh.ARRAY_INDEX]=file.get_buffer(4*count).to_int32_array()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  mesh.surface_set_name(i,"LinenSkin" if i else "EverydayFlax")
 file.close()
 return mesh

static func install(c,path="res://creator/"):
 var m=ShaderMaterial.new()
 var shader=Shader.new()
 shader.code=FileAccess.get_file_as_string(path+"EverydayShader.bin")
 m.shader=shader
 for tag in ["Weave","Fold"]:
  if not textures.has(tag):
   var img=Image.new()
   img.load_png_from_buffer(FileAccess.get_file_as_bytes(path+"Everyday"+tag+".bin"))
   img.generate_mipmaps()
   textures[tag]=ImageTexture.create_from_image(img)
  m.set_shader_parameter("flax" if tag=="Weave" else "creases",textures[tag])
 var ivory=Color("dfcdaa")
 m.set_shader_parameter("dye",ivory)
 var swatch=StandardMaterial3D.new()
 swatch.albedo_color=ivory
 var dye_keys=[]
 for key in KEYS:
  c.spec.maleParts.append(key)
  c.spec.slots.Torso.insert(c.spec.slots.Torso.size()-4,key)
  c.spec.labels[key]="Everyday linen" if key==KEYS[0] else "Work shirt · rolled"
  c.spec[key.to_lower()]={"Torso":key,"Gloves":"Hands","Legs":"ScaleGuardLeggings","Boots":"ScaleGuardBoots","Sword":"","Shield":"","Pouches":"","Cape":"","Tassets":"","Helmet":"","Armor":"","Belt":"","Tabard":""}
  var id=key+".Flax"
  c.surfaces[id]=[swatch,ivory]
  dye_keys.append(id)
  for sex in 2:
   var base=c.variants[sex].BaseTorso
   var item=MeshInstance3D.new()
   var name=key+str(sex)
   if not sources.has(name):sources[name]=read(path,name)
   item.name="Part_"+("Male" if sex else "")+key
   item.mesh=sources[name]
   item.skin=base.skin.duplicate()
   for idx in 32:item.skin.add_named_bind("Hips",base.skin.get_bind_pose(1))
   item.visible=false
   base.get_parent().add_child(item)
   item.skeleton=NodePath("..")
   item.set_surface_override_material(0,m)
   item.set_surface_override_material(1,c.surfaces["Head.face"][0])
   c.variants[sex][key]=item
   if not sex:c.parts[key]=item
   follow(item,base.get_parent())
 c.spec.channels.append(["Everyday linen",dye_keys])
 return m

static func follow(item,rig):
 var left=rig.find_bone("UpperLeg_L")
 var right=rig.find_bone("UpperLeg_R")
 var shin_l=rig.find_bone("LowerLeg_L")
 var shin_r=rig.find_bone("LowerLeg_R")
 var pelvis=rig.find_bone("Hips")
 var chain=[left,right,shin_l,shin_r]
 rig.skeleton_updated.connect(func():fit_hem(item,rig,pelvis,chain))

# Support the continuous skirt across both legs. Translate each arc in pelvis space
# using the projected knee and calf travel, so the centre never splits at a stride.
static func fit_hem(item,rig,pelvis,legs):
 if not is_instance_valid(item) or not item.visible:return
 var skin=item.skin
 var bind=skin.get_bind_pose(1)
 var inv=(rig.get_bone_global_pose(pelvis)*bind).affine_inverse()
 var transforms=[]
 for i in 4:
  var idx=[44,39,45,40][i]
  transforms.append(inv*rig.get_bone_global_pose(legs[i])*skin.get_bind_pose(idx))
 for k in 2:
  var y=.28 if k else .544
  var base=Vector3(.114,y,-.02)
  var l=transforms[k*2]*base-base
  base.x=-base.x
  var r=transforms[k*2+1]*base-base
  for i in 16:
   var t=i*TAU/16.
   var x=sin(t)
   var z=cos(t)
   var movement=r.lerp(l,smoothstep(-.59,.59,x))
   var edge=l if (l.z-r.z)*z>0 else r
   var leading=smoothstep(.04,.76,absf(z))
   var along=movement.lerp(edge,leading*.95)
   var lateral=movement.x*.85
   var length=clampf(along.y*.49,-.052,.24)
   var offset=Vector3(lateral,length,along.z*.95)
   skin.set_bind_pose(49+k*16+i,bind*Transform3D(Basis.IDENTITY,offset))
