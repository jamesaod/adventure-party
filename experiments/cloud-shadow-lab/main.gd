extends Control
var mask_view:SubViewport
var cloud_view:SubViewport
var mask_material:ShaderMaterial
var cloud_material:ShaderMaterial
var land_materials:Array[ShaderMaterial]=[]
var sun:DirectionalLight3D
var coverage:=0.5
var cloud_size:=64.0
var elevation:=55.0
var wind:=2.0
var drift:=Vector2.ZERO
var weather_origin:=Vector2.ZERO
var pattern_offset:=Vector3(3.17,1.43,7.91)
var pattern_random:=RandomNumberGenerator.new()
var pending:=true
var wait_time:=0.0
var status:Label
var moving:=true
var auto_test:=false
func heading(parent:Node,text:String,size:int=20)->Label:
 var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);parent.add_child(label);return label
func slider(parent:Node,title:String,minimum:float,maximum:float,value:float,callback:Callable)->void:
 var row:=HBoxContainer.new();parent.add_child(row)
 var label:=heading(row,title,16);label.custom_minimum_size.x=180
 var control:=HSlider.new();control.min_value=minimum;control.max_value=maximum;control.value=value;control.step=1.;control.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(control)
 var amount:=heading(row,str(int(value)),16);amount.custom_minimum_size.x=55
 control.value_changed.connect(func(v):amount.text=str(int(v));callback.call(v);pending=true;wait_time=.18)
func render_view(shader_path:String,dimensions:Vector2i)->SubViewport:
 var viewport:=SubViewport.new();viewport.size=dimensions;viewport.disable_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;add_child(viewport)
 var rect:=ColorRect.new();rect.size=dimensions
 var material:=ShaderMaterial.new();material.shader=load(shader_path);rect.material=material;viewport.add_child(rect)
 return viewport
func land_material(color:Color,is_ground:bool=false)->ShaderMaterial:
 var material:=ShaderMaterial.new();material.shader=load("res://land.gdshader");material.set_shader_parameter("cloud_mask",mask_view.get_texture());material.set_shader_parameter("tint",color);material.set_shader_parameter("ground",is_ground);land_materials.append(material);return material
func _ready()->void:
 auto_test="--verify" in OS.get_cmdline_user_args()
 pattern_random.randomize()
 var bytes:=FileAccess.get_file_as_bytes("res://density.bin");assert(bytes.size()==64*64*64*3)
 var slices:Array[Image]=[]
 for z in 64:slices.append(Image.create_from_data(64,64,false,Image.FORMAT_RGB8,bytes.slice(z*64*64*3,(z+1)*64*64*3)))
 var volume:=ImageTexture3D.new();assert(volume.create(Image.FORMAT_RGB8,64,64,64,false,slices)==OK)
 mask_view=render_view("res://mask.gdshader",Vector2i(256,256));mask_material=mask_view.get_child(0).material
 cloud_view=render_view("res://cloud_preview.gdshader",Vector2i(480,300));cloud_material=cloud_view.get_child(0).material
 for material in [mask_material,cloud_material]:material.set_shader_parameter("density_volume",volume)
 var background:=ColorRect.new();background.color=Color("111c29");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,20)
 add_child(margin)
 var layout:=VBoxContainer.new();layout.add_theme_constant_override("separation",12);margin.add_child(layout)
 heading(layout,"CLOUD SHADOW LAB  /  Perlin–Worley",26)
 heading(layout,"A standalone experiment — cloud volume → sunlight transmission → landscape",16)
 var columns:=HBoxContainer.new();columns.size_flags_vertical=Control.SIZE_EXPAND_FILL;columns.add_theme_constant_override("separation",18);layout.add_child(columns)
 var left:=VBoxContainer.new();left.custom_minimum_size.x=440;columns.add_child(left)
 heading(left,"Cloud volume • fixed inspection view",18)
 var preview:=TextureRect.new();preview.texture=cloud_view.get_texture();preview.custom_minimum_size=Vector2(440,250);preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;left.add_child(preview)
 heading(left,"Cached sunlight map • white = sun, dark = shade",16)
 var mask:=TextureRect.new();mask.texture=mask_view.get_texture();mask.custom_minimum_size=Vector2(220,220);mask.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;mask.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;left.add_child(mask)
 var right:=VBoxContainer.new();right.size_flags_horizontal=Control.SIZE_EXPAND_FILL;columns.add_child(right)
 heading(right,"Moving shadows • shared by ground and objects",18)
 var container:=SubViewportContainer.new();container.stretch=true;container.size_flags_vertical=Control.SIZE_EXPAND_FILL;right.add_child(container)
 var view:=SubViewport.new();view.size=Vector2i(900,600);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;view.msaa_3d=Viewport.MSAA_4X;container.add_child(view)
 var scene:=Node3D.new();view.add_child(scene)
 var environment:=WorldEnvironment.new();var settings:=Environment.new();settings.background_mode=Environment.BG_COLOR;settings.background_color=Color("8fa8bc");settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;settings.ambient_light_color=Color("a9bdd3");settings.ambient_light_energy=.45;settings.tonemap_mode=Environment.TONE_MAPPER_FILMIC;environment.environment=settings;scene.add_child(environment)
 sun=DirectionalLight3D.new();sun.light_energy=2.;sun.shadow_enabled=true;scene.add_child(sun)
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=78.;scene.add_child(camera);camera.position=Vector3(40,55,48);camera.look_at(Vector3.ZERO)
 var ground:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(82,82);plane.subdivide_width=80;plane.subdivide_depth=80;ground.mesh=plane;ground.material_override=land_material(Color("7d9650"),true);scene.add_child(ground)
 var random:=RandomNumberGenerator.new();random.seed=73471
 var stone=land_material(Color("a99e8a"));var leaf=land_material(Color("47693c"));var trunk=land_material(Color("69513b"))
 for i in 24:
  var x:=random.randf_range(-33,33);var z:=random.randf_range(-33,33);var ground_y:=.65*sin(x*.12)*cos(z*.09)
  var rock:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radial_segments=16;sphere.rings=8;rock.mesh=sphere;rock.material_override=stone if i<12 else leaf
  rock.scale=Vector3(2.5,2. if i<12 else 4.,2.5);rock.position=Vector3(x,ground_y+(1. if i<12 else 4.),z);scene.add_child(rock)
  if i>=12:
   var tree:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=.3;cylinder.bottom_radius=.5;cylinder.height=4.;tree.mesh=cylinder;tree.material_override=trunk;tree.position=Vector3(x,ground_y+2.,z);scene.add_child(tree)
 slider(layout,"Cloud coverage (%)",0,100,50,func(v):coverage=v/100.)
 var size_row:=HBoxContainer.new();layout.add_child(size_row);heading(size_row,"Cloud pattern scale",16).custom_minimum_size.x=180
 var choice:=OptionButton.new();choice.add_item("Small • 32 world units");choice.add_item("Medium • 64 world units");choice.add_item("Large • 128 world units");choice.select(1);size_row.add_child(choice);choice.item_selected.connect(func(i):cloud_size=[32.,64.,128.][i];pending=true)
 slider(layout,"Sun elevation (degrees)",25,80,55,func(v):elevation=v)
 slider(layout,"Wind speed",0,8,2,func(v):wind=v)
 var pause_button:=Button.new();pause_button.text="Pause shadow drift";pause_button.toggle_mode=true;layout.add_child(pause_button);pause_button.toggled.connect(func(on):moving=not on)
 var new_weather:=Button.new();new_weather.text="New weather pattern";size_row.add_child(new_weather)
 new_weather.pressed.connect(func():pattern_offset=Vector3(pattern_random.randf_range(-200.,200.),pattern_random.randf_range(0.,20.),pattern_random.randf_range(-200.,200.));weather_origin=Vector2.ZERO;drift=Vector2.ZERO;pending=true)
 status=heading(layout,"Preparing cloud volume and sunlight map…",14)
 rebuild()
 if auto_test:call_deferred("verify")
func rebuild()->void:
 var angle:=deg_to_rad(elevation);var direction:=Vector3(cos(angle)*.65,sin(angle),cos(angle)*.76).normalized()
 for material in [mask_material,cloud_material]:
  material.set_shader_parameter("weather_origin",weather_origin);material.set_shader_parameter("pattern_offset",pattern_offset)
  material.set_shader_parameter("coverage",coverage);material.set_shader_parameter("cloud_size",cloud_size);material.set_shader_parameter("sun_direction",direction)
 for material in land_materials:material.set_shader_parameter("sun_direction",direction)
 sun.position=direction*60.;sun.look_at(Vector3.ZERO)
 mask_view.render_target_update_mode=SubViewport.UPDATE_ONCE;cloud_view.render_target_update_mode=SubViewport.UPDATE_ONCE
 pending=false
 status.text="Warped multi-scale cloud density • rolling 256² sunlight cache • New weather pattern changes the formation"
func _process(delta:float)->void:
 if pending:
  wait_time-=delta
  if wait_time<=0.:rebuild()
 if moving:
  drift+=Vector2(.8,.6)*wind*delta/128.;
  if maxf(absf(drift.x),absf(drift.y))>.10:
   weather_origin+=drift*128.;drift=Vector2.ZERO;rebuild()
  for material in land_materials:material.set_shader_parameter("drift",drift)
func settle()->void:
 for i in 5:await get_tree().process_frame;await RenderingServer.frame_post_draw
func mean_mask()->float:
 var picture:=mask_view.get_texture().get_image();var sum:=0.
 for y in range(0,256,4):
  for x in range(0,256,4):sum+=picture.get_pixel(x,y).r
 return sum/4096.
func verify()->void:
 moving=false
 coverage=0.;rebuild();await settle();var clear:=mean_mask()
 coverage=.5;rebuild();await settle();var broken:=mean_mask()
 coverage=1.;rebuild();await settle();var overcast:=mean_mask()
 print("CLOUD_MASK_MEANS ",clear," ",broken," ",overcast)
 assert(clear>.99 and broken<.95 and broken>.05 and overcast<broken)
 coverage=.39;rebuild();await settle()
 var first:=mask_view.get_texture().get_image()
 var repetition:=0.
 for y in range(0,256,4):
  for x in range(0,128,4):repetition+=absf(first.get_pixel(x,y).r-first.get_pixel(x+128,y).r)
 repetition/=2048.
 assert(repetition>.03,"Cloud map still repeats at half-map spacing")
 weather_origin=Vector2(8.,0.);rebuild();await settle()
 var shifted:=mask_view.get_texture().get_image();var continuity:=0.
 for y in range(0,256,8):
  for x in range(0,224,8):continuity+=absf(first.get_pixel(x+16,y).r-shifted.get_pixel(x,y).r)
 continuity/=896.
 assert(continuity<.015,"Rolling cache changed the cloud field")
 weather_origin=Vector2.ZERO;pattern_offset+=Vector3(13.1,2.7,8.3);rebuild();await settle()
 var other:=mask_view.get_texture().get_image();var variation:=0.
 for y in range(0,256,8):
  for x in range(0,256,8):variation+=absf(first.get_pixel(x,y).r-other.get_pixel(x,y).r)
 assert(variation/1024.>.03,"New weather did not change the formation")
 pattern_offset=Vector3(3.17,1.43,7.91);coverage=.5;rebuild();await settle()
 print("CLOUD_VARIATION_PASS repetition_difference=",repetition," rolling_error=",continuity," new_pattern_difference=",variation/1024.)
 get_viewport().get_texture().get_image().save_png("user://cloud-shadow-lab.png")
 mask_view.get_texture().get_image().save_png("user://cloud-shadow-mask.png")
 print("CLOUD_LAB_PASS volume upload, shader compilation, clear/broken/overcast transmission, screenshot")
 get_tree().quit()
