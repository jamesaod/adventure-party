extends SceneTree
const Rules=preload("res://meadow_rules.gd")
var grass_mesh:MeshInstance3D
var props_count:int=0
var world:Node3D
var camera:Camera3D
var yaw:float=0.55
var pitch:float=0.72
var zoom:float=39.0
var target:=Vector3.ZERO
var dragging:bool=false
var terrain_material:ShaderMaterial
var water_material:ShaderMaterial
func _initialize()->void:call_deferred("start")
func river(z:float)->float:return sin(z*.19)*3.0+sin(z*.41)*.65
func elevation(x:float,z:float)->float:
 var d:float=abs(x-river(z))
 var land:float=smoothstep(2.0,4.6,d)
 return -.16+land*(.9+1.2*pow(.5+.5*sin(x*.23+z*.12),2.0)+.75*pow(.5+.5*cos(z*.32-x*.14),3.0))
func start()->void:
 root.title="Moebius-inspired terrain • standalone art lab"
 root.size=Vector2i(1280,800)
 world=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("eae4cd");world.add_child(env)
 terrain_material=ShaderMaterial.new();terrain_material.shader=load("res://land.gdshader");terrain_material.set_shader_parameter("grass_density",Rules.GRASS_DENSITY)
 water_material=ShaderMaterial.new();water_material.shader=terrain_material.shader;water_material.set_shader_parameter("water",true)
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var step:float=.3
 for iz in range(120):
  for ix in range(120):
   var x:float=-18.+ix*step;var z:float=-18.+iz*step
   for offset in [Vector2(0,0),Vector2(0,step),Vector2(step,0),Vector2(step,0),Vector2(0,step),Vector2(step,step)]:
    var px:float=x+offset.x;var pz:float=z+offset.y
    surface.set_normal(Vector3(elevation(px-.05,pz)-elevation(px+.05,pz),.1,elevation(px,pz-.05)-elevation(px,pz+.05)).normalized())
    surface.add_vertex(Vector3(px,elevation(px,pz),pz))
 surface.index()
 var terrain:=MeshInstance3D.new();terrain.mesh=surface.commit();terrain.material_override=terrain_material;world.add_child(terrain)
 var stream:=SurfaceTool.new();stream.begin(Mesh.PRIMITIVE_TRIANGLES)
 for iz in range(240):
  var z:float=-18.+iz*.15
  var a:=Vector3(river(z)-2.04,-.01,z);var b:=Vector3(river(z)+2.04,-.01,z)
  var c:=Vector3(river(z+.15)-2.04,-.01,z+.15);var d:=Vector3(river(z+.15)+2.04,-.01,z+.15)
  for v in [a,c,b,b,c,d]:stream.add_vertex(v)
 stream.generate_normals();stream.index()
 var water:=MeshInstance3D.new();water.mesh=stream.commit();water.material_override=water_material;world.add_child(water)
 populate_meadow()
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.far=200;world.add_child(camera);camera.current=true;update_camera()
 var canvas:=CanvasLayer.new();root.add_child(canvas)
 var box:=VBoxContainer.new();box.position=Vector2(24,22);canvas.add_child(box)
 var title:=Label.new();title.text="A RIVER IN INK";title.add_theme_font_size_override("font_size",26);title.add_theme_color_override("font_color",Color("263c45"));box.add_child(title)
 var info:=Label.new();info.text="MOEBIUS-INSPIRED • STANDALONE STUDY\nRight-drag to orbit · Wheel to zoom · WASD to pan · R to reset";info.add_theme_color_override("font_color",Color("354d55"));box.add_child(info)
 var slider:=HSlider.new();slider.min_value=0;slider.max_value=1;slider.step=.05;slider.value=.7;slider.custom_minimum_size=Vector2(300,26);box.add_child(slider)
 slider.value_changed.connect(func(value):terrain_material.set_shader_parameter("ink",value);water_material.set_shader_parameter("ink",value))
 var caption:=Label.new();caption.text="Ink strength   —   flat color to selective grass ink";caption.add_theme_color_override("font_color",Color("354d55"));box.add_child(caption)
 var density:=HSlider.new();density.min_value=.08;density.max_value=.5;density.step=.02;density.value=Rules.GRASS_DENSITY;box.add_child(density)
 density.value_changed.connect(func(value):terrain_material.set_shader_parameter("grass_density",value))
 var density_label:=Label.new();density_label.text="Grass-mark density • sparse by design";density_label.add_theme_color_override("font_color",Color("354d55"));box.add_child(density_label)
 root.connect("window_input",input_event)
 if "--test" in OS.get_cmdline_user_args():
  await process_frame;await process_frame
  await RenderingServer.frame_post_draw
  var image:Image=root.get_texture().get_image();image.save_png("res://preview.png")
  assert(terrain.mesh.get_surface_count()==1 and water.mesh.get_surface_count()==1)
  assert(elevation(river(0),0)<-.01 and elevation(10,0)>0)
  assert(props_count>20 and grass_mesh.mesh.get_surface_count()==1)
  var original_size:float=camera.size
  zoom=20.;yaw+=.8;update_camera();assert(camera.size==20. and props_count>20)
  zoom=original_size;yaw-=.8;update_camera()
  print("MOEBIUS_LAB_PASS • seeded meadow, props, path, stream and camera");quit()
func update_camera()->void:
 terrain_material.set_shader_parameter("view_size",zoom)
 if grass_mesh:grass_mesh.transparency=smoothstep(38.,62.,zoom)
 camera.size=zoom;camera.position=target+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*55.;camera.look_at(target)
func input_event(event:InputEvent)->void:
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_RIGHT:dragging=event.pressed
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=max(12.,zoom-2.)
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=min(65.,zoom+2.)
 if event is InputEventMouseMotion and dragging:yaw-=event.relative.x*.006;pitch=clamp(pitch+event.relative.y*.004,.25,1.3)
 if event is InputEventKey and event.pressed:
  if event.keycode==KEY_R:yaw=.55;pitch=.72;zoom=39.;target=Vector3.ZERO
  if event.keycode==KEY_W:target.z-=1
  if event.keycode==KEY_S:target.z+=1
  if event.keycode==KEY_A:target.x-=1
  if event.keycode==KEY_D:target.x+=1
 update_camera()

func flat_material(color:Color)->StandardMaterial3D:
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;return mat
func populate_meadow()->void:
 var rng:=RandomNumberGenerator.new();rng.seed=Rules.SEED
 var blades:=SurfaceTool.new();blades.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(Rules.TUFT_CANDIDATES):
  var x:float=rng.randf_range(-17.,17.);var z:float=rng.randf_range(-17.,17.)
  var d:float=abs(x-river(z));var path:float=abs(Rules.path_offset(x,z,river(z)))
  if d<3.5 or path<.8:continue
  var band:float=.5+.5*sin(elevation(x,z)*12.+sin(z*.7)*1.3)
  if rng.randf()>band*.24:continue
  for j in range(rng.randi_range(2,5)):
   var px:float=x+j*.065;var height:float=rng.randf_range(.09,.22)
   var a:=Vector3(px,elevation(px,z)+.018,z)
   var b:Vector3=a+Vector3(.02,height*.6,.015)
   var c:Vector3=a+Vector3(.065,height,.025)
   var w:=Vector3(.008,0,0)
   for vertex in [a-w,b-w,a+w,a+w,b-w,b+w,b-w,c,b+w]:blades.add_vertex(vertex)
 blades.index();grass_mesh=MeshInstance3D.new();grass_mesh.mesh=blades.commit();grass_mesh.material_override=flat_material(Rules.INK_COLOR);world.add_child(grass_mesh)
 for cluster in range(Rules.ROCK_CLUSTERS+Rules.SHRUB_CLUSTERS):
  var z:float=rng.randf_range(-15.,15.);var side:float=-1. if cluster%2==0 else 1.
  var x:float=river(z)+side*rng.randf_range(5.,13.)
  if abs(Rules.path_offset(x,z,river(z)))<1.1:x+=side*1.5
  var shrub:bool=cluster>=Rules.ROCK_CLUSTERS
  for j in range(rng.randi_range(3,5)):
   var px:float=x+rng.randf_range(-.7,.7);var pz:float=z+rng.randf_range(-.7,.7)
   var mesh:=SphereMesh.new();mesh.radial_segments=9 if shrub else 6;mesh.rings=4 if shrub else 2
   var rock:=MeshInstance3D.new();rock.mesh=mesh
   var size:float=rng.randf_range(.35,.85);rock.scale=Vector3(size,size*rng.randf_range(.7,1.3),size*.75)
   rock.position=Vector3(px,elevation(px,pz)+size*.35,pz);rock.rotation.y=rng.randf()*TAU
   rock.material_override=flat_material(Color(.34+rng.randf()*.12,.53+rng.randf()*.12,.28) if shrub else Color(.54,.55,.49))
   world.add_child(rock);props_count+=1
   var shadow_surface:=SurfaceTool.new();shadow_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
   for segment in range(14):
    for angle in [-1.,float(segment)*TAU/14.,float(segment+1)*TAU/14.]:
     var sx:float=px if angle<0 else px+cos(angle)*size*.65
     var sz:float=pz if angle<0 else pz+sin(angle)*size*.52
     shadow_surface.add_vertex(Vector3(sx,elevation(sx,sz)+.012,sz))
   var contact:=MeshInstance3D.new();contact.mesh=shadow_surface.commit();contact.material_override=flat_material(Color("638b64"));world.add_child(contact)
   # Sparse facet edges: rock outlines, or leaf-like broken shrub strokes.
   var arrays:=mesh.get_mesh_arrays();var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
   var lines:=SurfaceTool.new();lines.begin(Mesh.PRIMITIVE_LINES)
   for k in range(0,indices.size(),3):
    if k%9!=0:continue
    for index in [indices[k],indices[k+1]]:lines.add_vertex(vertices[index]*1.006)
   var edge:=MeshInstance3D.new();edge.mesh=lines.commit();edge.material_override=flat_material(Rules.INK_COLOR);rock.add_child(edge)
