extends Node3D
const CENTER=Vector3(-15,0,7.7942286)
const Field=preload("res://outdoor_field.gd")
var gpu=preload("res://fresh_grass_gpu.gd").new()
var material:ShaderMaterial
var last_state:=-1
var density:=1.0
# Diagnostic override; -1 retains normal camera-driven selection.
var profile_lod_override:=-1
var frozen:=false
var season_mix:=0.0
func blade_mesh(segments:int)->ArrayMesh:
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var uvs:=PackedVector2Array();var indices:=PackedInt32Array()
 for i in segments:
  for side in 2:
   vertices.append(Vector3(side*0.01,float(i)/segments,0));normals.append(Vector3.UP);uvs.append(Vector2(side,float(i)/segments))
 vertices.append(Vector3(0,1,0));normals.append(Vector3.UP);uvs.append(Vector2(0.5,1))
 for i in segments:
  var a:=i*2;var b:=a+1;var c:=a+2
  if i==segments-1:indices.append_array(PackedInt32Array([a,c,b]))
  else:indices.append_array(PackedInt32Array([a,c,b,b,c,c+1]))
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func prepare(clearance:Texture2D)->void:
 material=ShaderMaterial.new();material.shader=load("res://fresh_grass.gdshader");material.set_shader_parameter("unit_clearance",clearance)
 var map:=Image.create(256,256,false,Image.FORMAT_RGBAF)
 for y in 256:
  for x in 256:
   var p:=Vector2(-27+(x+0.5)*24/256.0,-4.2057714+(y+0.5)*24/256.0)
   var water:=Field.sample(p.x,p.y);var bare:=Field.wear_at(p.x,p.y)
   var grow:=0.0 if bare>0.35 or water.x>0.025 or water.y>0.001 else 1.0
   var height:=0.8+0.2*sin(p.x*0.35+p.y*0.21)
   map.set_pixel(x,y,Color(Field.elevation(p.x,p.y),grow,height,1))
 RenderingServer.call_on_render_thread(gpu.initialize.bind(get_world_3d().scenario,map,blade_mesh(7),blade_mesh(3),material))
 visibility_changed.connect(func():last_state=-1)
func _process(_delta:float)->void:
 if not gpu.ready:return
 var camera:=get_viewport().get_camera_3d()
 if camera==null:return
 var pixels:=get_viewport().get_visible_rect().size.y
 var height_px:=0.225*pixels/maxf(camera.size,0.01)
 var lod:=0 if height_px>14 else 1
 if profile_lod_override>=0:lod=profile_lod_override
 material.set_shader_parameter("lod_blend",clampf((20-height_px)/6.0,0,1))
 material.set_shader_parameter("freeze_wind",frozen);material.set_shader_parameter("season_mix",season_mix)
 if get_parent().get("wind_intensity")!=null:material.set_shader_parameter("wind_strength",get_parent().wind_intensity)
 var retain:=density*clampf(height_px/12.0,0.2,1.0)
 var state:=hash([camera.global_transform,camera.get_camera_projection(),retain,lod,is_visible_in_tree()])
 if state==last_state:return
 last_state=state
 var vp:Projection=camera.get_camera_projection()*Projection(camera.global_transform.affine_inverse())
 var matrix:=PackedFloat32Array()
 for col in 4:
  for row in 4:matrix.append(vp[col][row])
 RenderingServer.call_on_render_thread(gpu.dispatch.bind(matrix,retain,lod,is_visible_in_tree()))
func _exit_tree()->void:
 RenderingServer.call_on_render_thread(gpu.release)
