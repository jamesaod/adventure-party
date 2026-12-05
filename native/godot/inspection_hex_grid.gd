extends Node3D
## One cached terrain-following mesh; screen derivatives keep lines half a pixel wide.
var held:=false
var line_width:=0.5
var edges: Array[Vector3]=[]
func prepare(view: Node3D,cells: Array) -> void:
 var vertices:=PackedVector3Array();var uv:=PackedVector2Array()
 var radius:=1.5/sqrt(3.0)
 for cell in cells:
  var center: Vector3=preload("res://movement_rules.gd").world(cell)
  for edge in 6:
   var a:=Vector3(cos(deg_to_rad(30+edge*60))*radius,0,sin(deg_to_rad(30+edge*60))*radius)
   var b:=Vector3(cos(deg_to_rad(30+(edge+1)*60))*radius,0,sin(deg_to_rad(30+(edge+1)*60))*radius)
   edges.append(center+a)
   for triangle in [[Vector3.ZERO,a/2,b/2],[a/2,a,(a+b)/2],[b/2,(a+b)/2,b],[a/2,(a+b)/2,b/2]]:
    for local in triangle:
     var p: Vector3=view.grounded_position(center+local)
     if view.controller.field.get("id")=="outdoor-field":
      var water:=preload("res://outdoor_field.gd").sample(p.x,p.z)
      if water.y>0.002:p.y=maxf(p.y,(water.y-water.x)*preload("res://render_scale.gd").AUTHORED_TO_WORLD)
     vertices.append(p+Vector3.UP*0.005);uv.append(Vector2(local.x,local.z))
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var instance:=MeshInstance3D.new();instance.mesh=mesh;instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var material:=ShaderMaterial.new();material.shader=load("res://inspection_hex_grid.gdshader");material.set_shader_parameter("line_width",line_width);material.render_priority=10
 instance.material_override=material;add_child(instance);visible=false
func set_held(value: bool) -> void:
 held=value;visible=value
func _process(_delta: float) -> void:
 var pressed:=Input.is_physical_key_pressed(KEY_F1) and DisplayServer.window_is_focused()
 if held!=pressed:set_held(pressed)
