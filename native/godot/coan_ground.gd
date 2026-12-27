extends Node3D
# Decorative only. All groves share one draw batch per ground asset.
const FERN_RADIUS_SCALE=0.67
const SHOW_FOREST_FLOOR=false
const Field=preload("res://outdoor_field.gd")
const Road=preload("res://bridge_road.gd")
const UNIT=preload("res://render_scale.gd").AUTHORED_TO_WORLD

func populate(forest:Node3D,season:String):
 var batches={"Fern":[],"Blueberry":[],"Forest-floor":[]}
 var trunks=forest.get_children()
 for tree in trunks:
  var rng=RandomNumberGenerator.new()
  rng.seed=73149+int(tree.get_meta("treegen_index"))
  var origin:Vector3=tree.position
  origin.y=0
  # Squaring a uniform radius draw concentrates clumps near the roots.
  for i in 32:
   var angle=rng.randf()*TAU
   var radius=.38+4.12*pow(rng.randf(),2.)
   var tuft=origin+Vector3(cos(angle),0,sin(angle))*radius
   if trunks.any(func(t):return t!=tree and Vector2(t.position.x-tuft.x,t.position.z-tuft.z).length_squared()<radius*radius):continue
   if Road.contains(tuft.x,tuft.z,.32) or not Field.dry_tree_site(tuft.x,tuft.z):continue
   if SHOW_FOREST_FLOOR and i%2==0 and radius<1.95 and not Road.contains(tuft.x,tuft.z,1.2):
    place(batches,"Forest-floor",tuft,angle,1.62)
   if i%3==0:
    place(batches,"Blueberry",tuft,angle,rng.randf_range(.95,1.42))
   else:
    # Keep the original random draws so nearby blueberry placements stay stable.
    var fern_site=origin.lerp(tuft,FERN_RADIUS_SCALE)
    var valid=not Road.contains(fern_site.x,fern_site.z,.32) and Field.dry_tree_site(fern_site.x,fern_site.z)
    for k in 3:
     var scale_factor=rng.randf_range(.62,1.02)
     if valid:place(batches,"Fern",fern_site,angle+k*TAU/3.,scale_factor)
 for key in batches:
  var transforms:Array=batches[key]
  if transforms.is_empty():continue
  var source=load("res://coan_ground/"+key+".glb").instantiate()
  var part=source.find_children("*","MeshInstance3D",true,false)[0]
  var mm=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=part.mesh
  mm.instance_count=transforms.size()
  for i in transforms.size():mm.set_instance_transform(i,transforms[i])
  var layer=MultiMeshInstance3D.new()
  layer.name=key
  layer.multimesh=mm
  var material=part.get_active_material(0).duplicate()
  material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if key=="Forest-floor":
   var floor_mat=ShaderMaterial.new()
   floor_mat.shader=preload("res://forest_floor.gdshader")
   floor_mat.set_shader_parameter("litter",material.albedo_texture)
   floor_mat.set_shader_parameter("tint",Color(.56,.47,.31,.72))
   material=floor_mat
   layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  else:
   material.albedo_color={"Summer":Color(.40,.48,.34),"Fall":Color(.57,.42,.24),"Winter":Color(.38,.32,.25)}[season]
   if key=="Fern":
    var tint:Color=material.albedo_color
    material.albedo_color=Color(tint.r*.90,tint.g*.90,tint.b*.90,tint.a)
   material.normal_scale=.45
   material.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
   material.alpha_antialiasing_edge=.42
   material.metallic_specular=.08
  layer.material_override=material
  add_child(layer)
  source.free()

func place(batches:Dictionary,key:String,offset:Vector3,yaw:float,factor:float):
 var p=position+offset
 var floor_patch=key=="Forest-floor"
 offset.y=Field.elevation(p.x,p.z)-position.y+(.008 if floor_patch else -.009)
 batches[key].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*UNIT*factor),offset))
