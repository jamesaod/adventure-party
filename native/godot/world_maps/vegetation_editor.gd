extends Node3D
## Placement adapter; rendering comes from unchanged combat resources.
var editor
var catalog:Array=[]
var records:Array=[]
var instances:Array=[]
var scenes:Dictionary={}
var helper=preload("res://tree_materials.gd").new()
var selected_index=-1
var asset:OptionButton
var operation:OptionButton
var rotation_box:SpinBox
var scale_box:SpinBox
var info:Label
var cursor:MeshInstance3D
func _ready():
 name="PlacedVegetation"
 catalog=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/vegetation_catalog.json"))
 cursor=MeshInstance3D.new();add_child(cursor)
 var m=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(1,.8,.1);cursor.material_override=m;cursor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func build_ui(parent):
 var title=Label.new();title.text="Original combat trees";parent.add_child(title)
 asset=OptionButton.new();asset.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(asset)
 for entry in catalog:asset.add_item(entry.label)
 operation=OptionButton.new();parent.add_child(operation)
 for label in ["Place tree","Select tree","Remove tree"]:operation.add_item(label)
 editor.add_button(parent,"Use tree tool",func():editor.set_tool(9))
 var row=HBoxContainer.new();parent.add_child(row)
 rotation_box=SpinBox.new();rotation_box.min_value=0;rotation_box.max_value=360;rotation_box.step=15;rotation_box.suffix="deg";row.add_child(rotation_box)
 scale_box=SpinBox.new();scale_box.min_value=.25;scale_box.max_value=2;scale_box.step=.05;scale_box.value=1;scale_box.suffix="x size";row.add_child(scale_box)
 editor.add_button(parent,"Apply size / rotation to selected",apply_selected)
 editor.add_button(parent,"Remove selected tree",remove_selected)
 editor.add_button(parent,"Done",func():editor.set_tool(0))
 info=Label.new();info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(info)
 info.text="Use tree tool, then click terrain. Shift-click removes a tree. Esc exits. Undo/Redo and saved maps include trees."
func entry_for(id):
 for entry in catalog:
  if entry.id==id:return entry
 return {}
func valid(data)->bool:
 if not data is Array or data.size()>2000:return false
 for r in data:
  if not r is Dictionary or not r.has_all(["asset","x","z","yaw","scale"]):return false
  if not r.asset is String or entry_for(r.asset).is_empty():return false
  for key in ["x","z","yaw","scale"]:
   if not (r[key] is float or r[key] is int) or not is_finite(float(r[key])):return false
  if absf(r.x)>128 or absf(r.z)>128 or r.scale<.25 or r.scale>2:return false
 return true
func data():return records.duplicate(true)
func make_instance(record):
 var entry=entry_for(record.asset)
 if not scenes.has(entry.path):scenes[entry.path]=load(entry.path)
 if not scenes[entry.path] is PackedScene:return null
 var tree=scenes[entry.path].instantiate();add_child(tree)
 tree.set_meta("tree_asset",entry.path);tree.set_meta("species",entry.species);tree.set_meta("season",entry.season)
 for child in tree.find_children("*","MeshInstance3D",true,false):helper.prepare(child,entry.species,entry.season=="Winter")
 # Combat silhouette occluders are unused by the editor camera.
 for child in tree.find_children("OutlineCover","MeshInstance3D",true,false):child.get_parent().remove_child(child);child.free()
 var triangles=0
 for child in tree.find_children("*","MeshInstance3D",true,false):
  for surface in child.mesh.get_surface_count():
   var count=child.mesh.surface_get_array_index_len(surface)
   if count==0:count=child.mesh.surface_get_array_len(surface)
   triangles+=int(count/3)
 tree.set_meta("triangles",triangles)
 update_transform(tree,record)
 return tree
func update_transform(tree,record):
 var entry=entry_for(record.asset)
 tree.scale=Vector3.ONE*entry.scale*record.scale;tree.rotation.y=deg_to_rad(record.yaw)
 var p=Vector3(record.x,0,record.z);var c=editor.gen.from_world(p)
 p.y=editor.gen.height(c,p);tree.position=p;tree.visible=editor.gen.cells.has(editor.gen.key(c)) and editor.inside_map(c)
 var height=0.0
 for child in tree.find_children("*","MeshInstance3D",true,false):
  var box=tree.global_transform.affine_inverse()*child.global_transform*child.get_aabb();height=maxf(height,box.end.y*tree.scale.y)
 for child in tree.find_children("*","MeshInstance3D",true,false):
  child.set_instance_shader_parameter("wind_origin",p);child.set_instance_shader_parameter("wind_height",height);child.extra_cull_margin=maxf(.8,height*.05)
 tree.set_meta("height",height)
func place_at(p:Vector3)->bool:
 if not is_finite(p.x) or not editor.inside_map(editor.gen.from_world(p)) or not editor.gen.cells.has(editor.gen.key(editor.gen.from_world(p))):return false
 if records.size()>=2000:return false
 var r={"asset":catalog[asset.selected].id,"x":p.x,"z":p.z,"yaw":rotation_box.value,"scale":scale_box.value}
 editor.snapshot()
 var tree=make_instance(r)
 if tree==null:return false
 records.append(r);instances.append(tree);select_index(records.size()-1)
 editor.status.text="Placed "+catalog[asset.selected].label
 return true
func restore(value):
 if not valid(value):return
 if records==value:reground();return
 for tree in instances:remove_child(tree);tree.free()
 instances.clear();records=value.duplicate(true);selected_index=-1
 for r in records:instances.append(make_instance(r))
func reground():
 for i in instances.size():update_transform(instances[i],records[i])
func select_index(index):
 selected_index=index
 if index<0:info.text="No tree selected.";return
 var r=records[index];rotation_box.value=r.yaw;scale_box.value=r.scale
 for i in catalog.size():
  if catalog[i].id==r.asset:asset.select(i);break
 info.text=entry_for(r.asset).label+" selected - %.1f ft tall"%(float(instances[index].get_meta("height"))/.15)
func apply_selected():
 if selected_index<0:return
 editor.snapshot();records[selected_index].yaw=rotation_box.value;records[selected_index].scale=scale_box.value
 update_transform(instances[selected_index],records[selected_index]);select_index(selected_index)
func remove_selected():
 if selected_index<0:return
 editor.snapshot();var tree=instances[selected_index];remove_child(tree);tree.free();instances.remove_at(selected_index);records.remove_at(selected_index);select_index(-1)
func hit(screen):
 var origin=editor.camera.project_ray_origin(screen);var direction=editor.camera.project_ray_normal(screen);var nearest=INF;var result=-1
 for i in instances.size():
  if not instances[i].visible:continue
  for mesh in instances[i].find_children("*","MeshInstance3D",true,false):
   var inverse=mesh.global_transform.affine_inverse();var point=mesh.get_aabb().intersects_ray(inverse*origin,inverse.basis*direction)
   if point!=null:
    var distance=origin.distance_to(mesh.global_transform*point)
    if distance<nearest:nearest=distance;result=i
 return result
func handle(event):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   if event.shift_pressed or operation.selected==2:select_index(hit(event.position));remove_selected()
   elif operation.selected==1:select_index(hit(event.position))
   else:place_at(editor.texture_paint.point(event.position))
  get_viewport().set_input_as_handled()
func _process(_delta):
 if not editor.camera:return
 cursor.visible=editor.mode==9 and not editor.video_settings.is_open() and get_viewport().gui_get_hovered_control()==null
 if not cursor.visible:return
 var p=editor.texture_paint.point(get_viewport().get_mouse_position())
 if not is_finite(p.x):cursor.hide();return
 var mesh=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
 for i in 33:mesh.surface_add_vertex(p+Vector3(cos(i*TAU/32.)*.3,.03,sin(i*TAU/32.)*.3))
 mesh.surface_end();cursor.mesh=mesh
func export_into(root):
 var group=Node3D.new();group.name="Vegetation";root.add_child(group);group.owner=root
 for tree in instances:
  if not tree.visible:continue
  # Trees animate through their shared wind shaders; bake static mesh instances.
  # Avoid duplicating imported scene roots and their internal import ownership.
  var meshes=tree.find_children("*","MeshInstance3D",true,false)
  if tree is MeshInstance3D:meshes.push_front(tree)
  var tree_root=Node3D.new();tree_root.name=tree.name;group.add_child(tree_root);tree_root.owner=root
  for source in meshes:
   var copy=MeshInstance3D.new();copy.mesh=source.mesh;copy.material_override=source.material_override
   copy.cast_shadow=source.cast_shadow;copy.extra_cull_margin=source.extra_cull_margin
   tree_root.add_child(copy);copy.owner=root;copy.transform=global_transform.affine_inverse()*source.global_transform
   for surface in source.mesh.get_surface_count():copy.set_surface_override_material(surface,source.get_surface_override_material(surface))
   for uniform in ["wind_origin","wind_height"]:copy.set_instance_shader_parameter(uniform,source.get_instance_shader_parameter(uniform))
 root.set_meta("vegetation",data())
func own(node,root):
 node.owner=root
 for child in node.get_children():own(child,root)

func triangles()->int:
 var count=0
 for tree in instances:
  if tree.visible:count+=int(tree.get_meta("triangles",0))
 return count
