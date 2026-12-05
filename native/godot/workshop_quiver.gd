extends Node3D
# Original browser sampler supplies physical-world poses. This node renders them.
var frames:Array=[]
var arrows:Array=[]
var body:Node3D
var marker:MeshInstance3D
var palm:MeshInstance3D
var owner_actor:Node3D
var settings:Dictionary={}
var source_settings:Dictionary={}
var bundle_parent:=Transform3D.IDENTITY
var bundle_transform:=Transform3D.IDENTITY
var offsets:Array=[]
var offset_key:=""
var strings:Array=[]
var rest_strings:Array=[]
var bow_meshes:Array=[]
func setup(data:Dictionary,target:Node3D):
 owner_actor=target;frames=data.frames
 settings=data.arrows.duplicate(true);source_settings=settings.duplicate(true)
 if target.equipment.has("main"):
  for mesh in target.equipment.main.root.find_children("*","MeshInstance3D",true,false):
   if mesh.name.begins_with("NativeBowRestString") or mesh.name.begins_with("ProceduralBowString"):rest_strings.append(mesh);mesh.visible=false
   if mesh.mesh is ArrayMesh and mesh.mesh.get_blend_shape_count()>0:bow_meshes.append(mesh)
 for i in 2:
  var line:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=.0018;cylinder.bottom_radius=.0018;cylinder.height=1;cylinder.radial_segments=6;line.mesh=cylinder
  var material:=StandardMaterial3D.new();material.albedo_color=Color("d8c49d");material.roughness=1;line.material_override=material;add_child(line);strings.append(line)
 for i in 31:
  var arrow=preload("res://projectile_visual.gd").create();add_child(arrow);arrows.append(arrow)
 if data.has("body"):
  var scene=preload("res://workshop_assets.gd").load_scene(data.body.file,data.body.sha256)
  if scene!=null:body=scene.instantiate();add_child(body)
 marker=make_marker(0.012,Color("50eeff"));palm=make_marker(0.008,Color("ffcc44"))
 var mesh:=ImmediateMesh.new();var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("50eeff");material.no_depth_test=true
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,material)
 for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:mesh.surface_add_vertex(axis*-0.04);mesh.surface_add_vertex(axis*0.04)
 mesh.surface_end();var cross:=MeshInstance3D.new();cross.mesh=mesh;marker.add_child(cross)
func make_marker(radius:float,color:Color)->MeshInstance3D:
 var item:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=radius;sphere.height=radius*2;sphere.radial_segments=12;sphere.rings=8;item.mesh=sphere
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=color;material.no_depth_test=true;item.material_override=material;add_child(item);return item
static func matrix(v:Array)->Transform3D:
 return Transform3D(Basis(Vector3(v[0],v[1],v[2]),Vector3(v[4],v[5],v[6]),Vector3(v[8],v[9],v[10])),Vector3(v[12],v[13],v[14]))
func pose(a:Variant,b:Variant,t:float)->Transform3D:
 var first:=matrix(a)
 return first.interpolate_with(matrix(b),t) if b is Array else first
func sample(time:float,show_pickup:bool,show_palm:bool):
 if frames.is_empty() or not is_instance_valid(owner_actor):return
 var index:=clampi(int(floor(time*60)),0,frames.size()-1);var next:=mini(index+1,frames.size()-1)
 var a:Dictionary=frames[index];var b:Dictionary=frames[next];var t:=clampf((time-float(a.t))*60,0,1)
 var physical:=owner_actor.global_transform*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*preload("res://render_scale.gd").AUTHORED_TO_WORLD),Vector3.ZERO)
 for i in mini(strings.size(),a.get("strings",[]).size()):strings[i].global_transform=physical*pose(a.strings[i],b.strings[i],t)
 for mesh in bow_meshes:
  if is_instance_valid(mesh):mesh.set_blend_shape_value(0,lerpf(a.get("bend",0),b.get("bend",0),t))
 preload("res://workshop_lighting.gd").apply(self)
 bundle_parent=physical*pose(a.root,b.root,t)
 var p:Array=settings.position;var r:Array=settings.rotation
 bundle_transform=bundle_parent*Transform3D(Basis.from_euler(Vector3(deg_to_rad(r[0]),deg_to_rad(r[1]),deg_to_rad(r[2])),EULER_ORDER_XYZ),Vector3(p[0],p[1],p[2]))
 var key:=str(settings.count)+":"+str(settings.spacingPercent)
 if key!=offset_key:
  offset_key=key;offsets=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"quiver-offsets","count":settings.count,"spacing":settings.spacingPercent})))
 var visible_count:=maxi(0,int(settings.count)-(0 if a.phase=="released" else 1))
 for i in arrows.size():
  var first:Variant=a.arrow if i==0 else a.spares[i-1] if i-1<a.spares.size() else null
  var second:Variant=b.arrow if i==0 else b.spares[i-1] if i-1<b.spares.size() else null
  arrows[i].visible=first is Array
  if first is Array:
   var transform:=pose(first,second,t)
   # Shared native mesh origin is its tip; source group origin is the nock.
   transform.origin+=transform.basis.y;arrows[i].global_transform=physical*transform
  if i>0:
   arrows[i].visible=i<=visible_count
   if arrows[i].visible:
    var offset:Array=offsets[i-1];var nock:Vector3=bundle_transform*Vector3(offset[0],offset[1],offset[2])
    var scale:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
    var basis:=bundle_transform.basis.orthonormalized()*Basis(Vector3.RIGHT,PI)*Basis.from_scale(Vector3(float(settings.widthPercent)/100,.8,float(settings.widthPercent)/100)*scale)
    arrows[i].global_transform=Transform3D(basis,nock+basis.y)
  elif a.phase=="quiver" and first is Array:
   var source_bundle:Transform3D=physical*pose(a.marker,b.marker,t)
   arrows[i].global_transform=bundle_transform*source_bundle.affine_inverse()*arrows[i].global_transform
 if is_instance_valid(body) and a.body is Array:body.global_transform=physical*pose(a.body,b.body,t)
 marker.visible=show_pickup;palm.visible=show_palm
 for record in [[marker,"marker"],[palm,"palm"]]:
  var transform:=pose(a[record[1]],b[record[1]],t);transform.basis=transform.basis.orthonormalized();record[0].global_transform=physical*transform
 marker.global_position=bundle_transform.origin
func _exit_tree():
 for mesh in rest_strings:
  if is_instance_valid(mesh):mesh.visible=true
 for mesh in bow_meshes:
  if is_instance_valid(mesh):mesh.set_blend_shape_value(0,0)
