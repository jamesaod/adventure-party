extends Node3D
const Field=preload("res://outdoor_field.gd")
const Road=preload("res://bridge_road.gd")
const Unit=preload("res://render_scale.gd").AUTHORED_TO_WORLD
var focus:=Vector3.ZERO

func prepare(field:Dictionary,ground:ShaderMaterial,sorrel:=false):
 var folder="res://sorrel/" if sorrel else "res://dandelion/"
 var atlas=folder+("shrub_sorrel_01" if sorrel else "textures/dandelion_01")
 var source=load(folder+"rosettes.glb").instantiate()
 var meshes=source.find_children("*","MeshInstance3D",true,false)
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://dandelion/flower.gdshader")
 mat.set_shader_parameter("diffuse_map",load(atlas+"_diff_1k.jpg"))
 mat.set_shader_parameter("mask_map",load(atlas+"_alpha_1k.png" if sorrel else folder+"alpha.png"))
 mat.set_shader_parameter("normal_tex",load(atlas+"_nor_gl_1k.jpg"))
 mat.set_shader_parameter("arm",load(atlas+"_arm_1k.jpg"))
 mat.set_shader_parameter("sorrel",sorrel)
 var wear=ground.get_shader_parameter("wear_map").get_image()
 var rng=RandomNumberGenerator.new()
 rng.seed=173802 if sorrel else 173801
 var groups:Dictionary={}
 var nearest:=INF
 for cell in field.cells:
  if rng.randf()>(.014 if sorrel else .036):continue
  var center:Vector3=preload("res://movement_rules.gd").world(Vector2i(cell[0],cell[1]))
  if field.trees.any(func(tree):return Vector2(tree.x-center.x,tree.z-center.z).length()<3.):continue
  for i in (rng.randi_range(3,6) if sorrel else rng.randi_range(4,9)):
   var pos=center+Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(.08,1.15)
   if Road.contains(pos.x,pos.z,.27) or not Field.dry_tree_site(pos.x,pos.z):continue
   if wear.get_pixel(int((pos.x+64)*8),int((pos.z+64)*8)).g>.04:continue
   pos.y=Field.elevation(pos.x,pos.z)-.002
   var variant=rng.randi_range(0,2) if sorrel else rng.randi_range(0,1) if i<3 else rng.randi_range(0,4)
   if variant<2 and pos.length_squared()<nearest:
    nearest=pos.length_squared()
    focus=pos
   var key=Vector3i(floori(pos.x/26.),variant,floori(pos.z/26.))
   if not groups.has(key):groups[key]=[]
   var size=Unit*rng.randf_range(1.45,2.1)*(4.0 if sorrel else 1.0)
   groups[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),pos))
 for key in groups:
  var batch=MultiMesh.new()
  batch.transform_format=MultiMesh.TRANSFORM_3D
  batch.mesh=meshes[key.y].mesh
  batch.instance_count=groups[key].size()
  for i in batch.instance_count:batch.set_instance_transform(i,groups[key][i])
  var layer=MultiMeshInstance3D.new()
  layer.multimesh=batch
  layer.material_override=mat
  layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(layer)
 source.free()
