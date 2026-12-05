extends Node3D
const ROOT="res://generated/snow-methods/"
const NAMES=["A NVIDIA: exposure + displacement","B Fearing: deposition + redistribution","C Hinks/Museth: volumetric buildup","D Reynolds: persistent surface map"]
var method:=0
var stage:=2
var views:Array[MeshInstance3D]=[]
var baked:Array=[]
var surface_materials:Array[ShaderMaterial]=[]
var sky:SubViewport
var maps:Array[SubViewport]=[]
var update_materials:Array[ShaderMaterial]=[]
var current_map:=0
var caption:=Label.new()
var busy:=false
var shelter:MeshInstance3D
var shelter_visible:MeshInstance3D
var fixture:Node3D
var depth_steps=[0.,.03,.08,.16]
var pending_stage:=-1
var phase:=0.
var status:Label
func read_mesh(file:String)->ArrayMesh:
 var data=FileAccess.get_file_as_bytes(ROOT+file+".bin").to_float32_array()
 var p:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array()
 for i in range(0,data.size(),8):p.append(Vector3(data[i],data[i+1],data[i+2]));n.append(Vector3(data[i+3],data[i+4],data[i+5]));uv.append(Vector2(data[i+6],data[i+7]))
 var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=p;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_TEX_UV]=uv
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return mesh
func prepare(outdoor:Node3D)->void:
 name="SnowMethods";position=Vector3(-9,0,0);fixture=Node3D.new();add_child(fixture)
 var wood:=MeshInstance3D.new();wood.mesh=read_mesh("wood");fixture.add_child(wood)
 var bark:=StandardMaterial3D.new();bark.albedo_texture=load("res://treegen_test/winter/bark-color.png");bark.uv1_triplanar=true;bark.uv1_scale=Vector3.ONE*2.;bark.roughness=.9;wood.material_override=bark
 var image:=Image.create_from_data(221,221,false,Image.FORMAT_RGBAF,FileAccess.get_file_as_bytes(ROOT+"surface.rgba.bin"))
 var atlas:=ImageTexture.create_from_image(image)
 sky=SubViewport.new();sky.size=Vector2i(512,512);sky.own_world_3d=true;sky.render_target_update_mode=SubViewport.UPDATE_ONCE;add_child(sky)
 var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color.BLACK;sky.add_child(environment)
 var depth_material:=ShaderMaterial.new();depth_material.shader=load("res://snow_methods_depth.gdshader")
 var occluder:=MeshInstance3D.new();occluder.mesh=wood.mesh;occluder.material_override=depth_material;sky.add_child(occluder)
 shelter=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(.65,.06,1.2);shelter.mesh=box;shelter.position=Vector3(-.8,1.9,0);shelter.material_override=depth_material;shelter.visible=false;sky.add_child(shelter)
 shelter_visible=MeshInstance3D.new();shelter_visible.mesh=box;shelter_visible.position=shelter.position;var grey:=StandardMaterial3D.new();grey.albedo_color=Color(.2,.25,.3);shelter_visible.material_override=grey;shelter_visible.visible=false;fixture.add_child(shelter_visible)
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=5.5;sky.add_child(camera);camera.position=Vector3(0,5,0);camera.look_at(Vector3.ZERO,Vector3.FORWARD)
 var zero:=Image.create(221,221,false,Image.FORMAT_RGBAF);zero.fill(Color(0,0,0,1));var empty:=ImageTexture.create_from_image(zero)
 for i in 2:
  var viewport:=SubViewport.new();viewport.size=Vector2i(221,221);viewport.disable_3d=true;viewport.use_hdr_2d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(viewport);maps.append(viewport)
  var rect:=ColorRect.new();rect.size=Vector2(221,221);viewport.add_child(rect)
  var mat:=ShaderMaterial.new();mat.shader=load("res://snow_methods_accumulate.gdshader");mat.set_shader_parameter("surface_map",atlas);mat.set_shader_parameter("sky_map",sky.get_texture());mat.set_shader_parameter("previous_map",empty);rect.material=mat;update_materials.append(mat)
 for i in 4:
  var snow:=MeshInstance3D.new();fixture.add_child(snow);views.append(snow)
  if i==0 or i==3:
   snow.mesh=read_mesh("surface");var mat:=ShaderMaterial.new();mat.shader=load("res://snow_methods_surface.gdshader");mat.set_shader_parameter("surface_map",atlas);mat.set_shader_parameter("sky_map",sky.get_texture());mat.set_shader_parameter("history_map",empty);mat.set_shader_parameter("persistent",i==3);snow.material_override=mat;surface_materials.append(mat)
  else:
   var meshes:Array=[]
   for j in 3:meshes.append(read_mesh(("fearing-" if i==1 else "hinks-")+str(j)))
   baked.append(meshes);snow.mesh=meshes[1];var mat:=ShaderMaterial.new();mat.shader=load("res://branch_pillow.gdshader");snow.material_override=mat
 var canvas:=CanvasLayer.new();add_child(canvas);canvas.add_child(caption);caption.position=Vector2(16,48);caption.add_theme_font_size_override("font_size",16)
 var rows:=VBoxContainer.new();canvas.add_child(rows);rows.position=Vector2(16,74)
 var methods:=HBoxContainer.new();rows.add_child(methods)
 for i in 4:
  var button:=Button.new();button.text=["A NVIDIA","B Fearing","C Hinks/Museth","D Reynolds"][i];button.pressed.connect(select.bind(i));methods.add_child(button)
 var stages:=HBoxContainer.new();rows.add_child(stages)
 for i in 4:
  var button:=Button.new();button.text=["Bare","Light","Medium","Heavy"][i];button.pressed.connect(set_stage.bind(i));stages.add_child(button)
 var controls:=HBoxContainer.new();rows.add_child(controls)
 var block:=Button.new();block.text="Shelter A/D";block.toggle_mode=true;block.toggled.connect(set_shelter);controls.add_child(block)
 var advance:=Button.new();advance.text="D: +1 cm";advance.pressed.connect(func():advance_history(.01));controls.add_child(advance)
 var yaw:=Button.new();yaw.text="Rotate view";yaw.pressed.connect(rotate_view);controls.add_child(yaw)
 status=Label.new();rows.add_child(status);status.text="A/B/D: 3/8/16 cm input; C: 540/1440/2880 packages. Wheel zooms."
 select(0)
 var battle=outdoor.get_parent();battle.combat_camera.manual();battle.camera.size=10.;battle.camera.near=.05;battle.camera.far=100.
 var target:Vector3=global_position+Vector3(0,1.,0);battle.camera.global_position=target+Vector3(0,12,14);battle.camera.look_at(target)
 await RenderingServer.frame_post_draw
 await set_stage(2)
func select(value:int)->void:
 method=value
 for i in 4:views[i].visible=(i==value and stage>0)
 caption.text=NAMES[method]+" | prototype only"
 if method==2:caption.text+=" | package dose, not equal-mass comparison"
func rotate_view()->void:
 var battle=get_parent().get_parent();battle.combat_camera.manual();var target:Vector3=global_position+Vector3(0,1.,0);var offset:Vector3=battle.camera.global_position-target;battle.camera.global_position=target+offset.rotated(Vector3.UP,PI/4);battle.camera.look_at(target)
func set_shelter(value:bool)->void:
 shelter.visible=value;shelter_visible.visible=value;sky.render_target_update_mode=SubViewport.UPDATE_ONCE
func tick_history(deposit:float,clear:bool=false)->void:
 var dest:=1-current_map;var mat=update_materials[dest]
 mat.set_shader_parameter("previous_map",maps[current_map].get_texture());mat.set_shader_parameter("deposit",deposit);mat.set_shader_parameter("clear_map",clear);mat.set_shader_parameter("phase",phase);phase+=1.
 maps[dest].render_target_update_mode=SubViewport.UPDATE_ONCE
 await RenderingServer.frame_post_draw
 current_map=dest;surface_materials[1].set_shader_parameter("history_map",maps[current_map].get_texture())
func advance_history(depth:float)->void:
 if busy:return
 busy=true;status.text="Updating D history..."
 for i in 8:await tick_history(depth/8.)
 busy=false;status.text="D retains deposits when shelter changes; B/C use baked stages."
func set_stage(value:int)->void:
 if busy:
  pending_stage=value;return
 busy=true;stage=value;select(method);surface_materials[0].set_shader_parameter("snow_depth",depth_steps[stage])
 if stage>0:
  views[1].mesh=baked[0][stage-1];views[2].mesh=baked[1][stage-1]
 await tick_history(0.,true)
 for i in 20:await tick_history(depth_steps[stage]/20.)
 busy=false
 if pending_stage>=0:
  var next:=pending_stage;pending_stage=-1;set_stage(next)
func _input(event:InputEvent)->void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_4:
  select(event.keycode-KEY_1);get_viewport().set_input_as_handled()
