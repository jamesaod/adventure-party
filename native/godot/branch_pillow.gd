extends Node3D
const ROOT="res://generated/branch-pillow/"
var cap:=MeshInstance3D.new()
var meshes:Array[ArrayMesh]=[]
var level:=3
var caption:=Label.new()
func prepare(outdoor:Node3D)->void:
 name="BranchForkPrototype";position=Vector3(-9,0,0)
 var wood:=StandardMaterial3D.new();wood.albedo_texture=load("res://treegen_test/winter/bark-color.png");wood.roughness=.9
 var segments=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"fixture.json"))
 for s in segments:
  var a:=Vector3(s.a[0],s.a[1],s.a[2]);var b:=Vector3(s.b[0],s.b[1],s.b[2])
  var cylinder:=CylinderMesh.new();cylinder.top_radius=s.r1;cylinder.bottom_radius=s.r0;cylinder.height=a.distance_to(b);cylinder.radial_segments=24;cylinder.rings=8
  var branch:=MeshInstance3D.new();branch.mesh=cylinder;branch.material_override=wood;add_child(branch)
  branch.position=(a+b)*.5;branch.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
 var manifest=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
 for row in manifest:
  var data=FileAccess.get_file_as_bytes(ROOT+row.file).to_float32_array();var p:=PackedVector3Array();var n:=PackedVector3Array()
  for i in range(0,data.size(),6):p.append(Vector3(data[i],data[i+1],data[i+2]));n.append(Vector3(data[i+3],data[i+4],data[i+5]))
  var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=p;arrays[Mesh.ARRAY_NORMAL]=n
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);meshes.append(mesh)
 var material:=ShaderMaterial.new();material.shader=load("res://branch_pillow.gdshader");cap.material_override=material;add_child(cap)
 var canvas:=CanvasLayer.new();add_child(canvas);canvas.add_child(caption);caption.position=Vector2(16,50);caption.add_theme_font_size_override("font_size",16)
 var buttons:=HBoxContainer.new();canvas.add_child(buttons);buttons.position=Vector2(16,76)
 for i in 5:
  var button:=Button.new();button.text=["Bare","Dusting","Light","Medium","Deep"][i];button.pressed.connect(set_level.bind(i));buttons.add_child(button)
 set_level(level)
 var battle=outdoor.get_parent();battle.combat_camera.manual();battle.camera.size=12.
 var target:Vector3=global_position+Vector3(0,1.,0);battle.camera.global_position=target+Vector3(0,12,14);battle.camera.look_at(target)
func set_level(value:int)->void:
 level=clampi(value,0,4);cap.visible=level>0
 if level>0:cap.mesh=meshes[level-1]
 caption.text="BRANCH / FORK SHAPE TEST — keys 1–5: bare → deep | stage "+str(level)+" | wheel: zoom"
func _input(event:InputEvent)->void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_5:
  set_level(event.keycode-KEY_1);get_viewport().set_input_as_handled()
