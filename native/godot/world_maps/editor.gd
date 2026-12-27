extends Node3D
signal test_combat_requested(package)
signal return_requested
var baking=false
const Generator=preload("res://world_maps/terrain_generator.gd")
const PreviousGenerator=preload("res://world_maps/terrain_previous.gd")
var map_width=12
var map_length=10
var width_box:SpinBox
var length_box:SpinBox
var ground:MeshInstance3D
var grid:MeshInstance3D
var show_hex_outlines=true
var lighting:Node3D
var grass_coverage=preload("res://world_maps/grass_coverage.gd").new()
var grass_density:OptionButton
var grass_detail:OptionButton
var grass_scale:SpinBox
var grass_info:Label
var simple_grass=preload("res://world_maps/simple_grass_field.gd").new()
var combat_grass=preload("res://world_maps/combat_grass_field.gd").new()
var author_grass=preload("res://world_maps/author_grass_field.gd").new()
var simple_grass_toggle:CheckBox
var generator_index=0
var gen=Generator.new()
var chunks:Dictionary={}
var meta:Dictionary={}
var pending:Array[Vector2i]=[]
var build_thread:Thread
var build_job
var build_revision=0
var build_requested=false
var build_due=0
var build_result={}
var build_apply_keys=[]
var applied_revision=0
var build_main_max_ms=0.
var build_discarded=0

var material:ShaderMaterial
var camera:Camera3D
var focus:=Vector3(0,1,0)
var yaw:float=2.*PI/3.
const ISOMETRIC_PITCH=0.6154797087
var pitch:float=ISOMETRIC_PITCH
var orbit:=false
var panning:=false
var painting:=false
var last_painted:=Vector2i(999,999)
var selected:=Vector2i(999,999)
var ramp_from:=Vector2i(999,999)
var mode:int=0
var paint_height:=2.4
var status:Label
var stats:Label
var fps:Label
var seed_box:SpinBox
var size: HSlider
var tool:OptionButton
var elevation:HBoxContainer
var vegetation=preload("res://world_maps/vegetation_editor.gd").new()
const Library=preload("res://world_maps/material_library.gd")
var stack=preload("res://world_maps/terrain_layers.gd").new()
var texture_paint=preload("res://world_maps/texture_paint.gd").new()
var trails=preload("res://world_maps/trails/trail_editor.gd").new()
var streams=preload("res://world_maps/streams/stream_editor.gd").new()
var stream_width:HBoxContainer
var stream_depth:HBoxContainer
var stream_controls:VBoxContainer
var selection:MeshInstance3D
var dialog:FileDialog
var dialog_action:=""
var undo_stack:Array=[]
var redo_stack:Array=[]
var total_ms:=0.
var last_build_ms:=0.
var editing:=false
var elapsed:=0.
var material_cache_busy=false
var material_cache_enabled=false
var material_cache_key=""
var material_cache_min=Vector3.ZERO
var material_cache_max=Vector3.ZERO
var material_cache_owner=0
var material_cache_palette=-1
var palette_index=0
const PALETTES=[
 [Vector4(.2445042133,.2065543234,.1833566576,1.),Vector4(.1233240217,.061420083,.0279999841,1.),Vector4(.1466145962,.2082217783,.0145597644,1.)],
 [Vector4(.748045743,.673236966,.714677691,1.),Vector4(.366280794,.304892510,.194785446,1.),Vector4(.284242243,.236544549,.067460798,1.)]
]
func apply_palette(index:int):
 palette_index=index
 if material and material.shader==load("res://world_maps/terrain.gdshader"):
  for i in range(3):material.set_shader_parameter(["stone_color","moss_color","grass_color"][i],PALETTES[index][i])
  update_material_bounds()

var editor_sections=[]
var editor_tabs=[]
var ground_settings=preload("res://world_maps/ground_texture_controls.gd").new()
var texture_style=6
var texture_style_choice:OptionButton
var style_textures={}
var video_settings
func _ready():
 vegetation.editor=self;add_child(vegetation)
 streams.editor=self;add_child(streams)
 trails.editor=self;add_child(trails)
 stack.editor=self
 texture_paint.editor=self;add_child(texture_paint)
 video_settings=preload("res://world_maps/video_settings.gd").new();video_settings.editor=self;add_child(video_settings)
 add_child(grass_coverage)
 add_child(simple_grass)
 add_child(author_grass)
 add_child(combat_grass)
 combat_grass.visible=false
 configure_material(0)
 DisplayServer.window_set_title("Native Hex Terrain - Combat Grass Transfer")
 lighting=preload("res://daylight.gd").new();add_child(lighting)
 get_viewport().msaa_3d=preload("res://combat_hud.gd").msaa_preference
 var floor_mesh=MeshInstance3D.new();var plane=PlaneMesh.new();plane.size=Vector2(120,120);floor_mesh.mesh=plane;floor_mesh.position.y=-.085;var fm=StandardMaterial3D.new();fm.albedo_color=Color(.23,.26,.27);streams.floor_material=ShaderMaterial.new();streams.floor_material.shader=load("res://world_maps/streams/floor.gdshader");floor_mesh.material_override=streams.floor_material;add_child(floor_mesh)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=14;camera.h_offset=-2.4;camera.far=300;add_child(camera);camera.current=true;aim()
 selection=MeshInstance3D.new();add_child(selection)
 make_ui()
 initial_map()
 material_cache_enabled=true
 queue_all()
 fit_camera()
 # AA transitions compile on explicit selection, not through an unsolicited TAA round-trip.
 if OS.get_cmdline_user_args().has("--smoke"):
  if OS.get_cmdline_user_args().has("--previous"):configure_material(1)
  if OS.get_cmdline_user_args().has("--old-generator"):configure_generator(1)
  while not pending.is_empty() or material_cache_busy:await get_tree().process_frame
  await get_tree().create_timer(2.).timeout;await RenderingServer.frame_post_draw
  var filename="res://world_maps/old-generator-preview.png" if OS.get_cmdline_user_args().has("--old-generator") else ("res://world_maps/previous-preview.png" if OS.get_cmdline_user_args().has("--previous") else "res://world_maps/native-preview.png")
  get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(filename))
  print("NATIVE_EDITOR_PASS cells=",gen.cells.size()," triangles=",triangle_total()," build_ms=",last_build_ms)
  get_tree().quit()
func initial_map():
 gen.cells={}
 for c in map_coords():gen.cells[gen.key(c)]={"h":0.}
func add_button(box:Container,text:String,action:Callable):
 var b=Button.new();b.text=text;b.pressed.connect(action);box.add_child(b);return b
func make_ui():
 var layer=CanvasLayer.new();add_child(layer)
 var panel=PanelContainer.new();panel.position=Vector2(12,12);panel.custom_minimum_size=Vector2(340,0);layer.add_child(panel)
 var scroll=ScrollContainer.new();scroll.custom_minimum_size=Vector2(370,maxf(350,get_viewport().get_visible_rect().size.y-24));panel.add_child(scroll)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 get_viewport().size_changed.connect(func():scroll.custom_minimum_size.y=maxf(350,get_viewport().get_visible_rect().size.y-24))
 var box=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(box)
 var title=Label.new();title.text="NATIVE HEX TERRAIN";title.add_theme_font_size_override("font_size",23);box.add_child(title)
 fps=Label.new();box.add_child(fps);stats=Label.new();box.add_child(stats)
 var section_tabs=GridContainer.new();section_tabs.columns=2;box.add_child(section_tabs)
 for category in ["1 Landforms","2 Ground","3 Vegetation","4 Water"]:
  var tab=Button.new();tab.text=category;tab.toggle_mode=true;section_tabs.add_child(tab);editor_tabs.append(tab)
  var index=editor_tabs.size()-1;tab.pressed.connect(func():show_editor_section(index))
 var ground_section=VBoxContainer.new();ground_section.name="GroundTextures";box.add_child(ground_section)
 var vegetation_section=VBoxContainer.new();vegetation_section.name="Vegetation";box.add_child(vegetation_section)
 var land_section=VBoxContainer.new();land_section.name="Landforms";box.add_child(land_section)
 var water_section=VBoxContainer.new();water_section.name="WaterFeatures";box.add_child(water_section)
 editor_sections=[land_section,ground_section,vegetation_section,water_section]
 simple_grass_toggle=CheckBox.new();simple_grass_toggle.text="Show combat grass";simple_grass_toggle.button_pressed=combat_grass.visible
 simple_grass_toggle.toggled.connect(func(value):combat_grass.visible=value;combat_grass.rebuild(self))
 vegetation_section.add_child(simple_grass_toggle)
 vegetation.build_ui(vegetation_section)
 var outline_toggle=CheckBox.new();outline_toggle.name="HexOutlines";outline_toggle.text="Show hex outlines";outline_toggle.button_pressed=show_hex_outlines
 outline_toggle.toggled.connect(func(value):
  show_hex_outlines=value
  if is_instance_valid(grid):grid.visible=value
 )
 box.add_child(outline_toggle)
 texture_style_choice=OptionButton.new();texture_style_choice.name="TextureStyle"
 for item in Library.ITEMS.values():texture_style_choice.add_item("Base: "+item.title,item.style)
 ground_section.add_child(texture_style_choice);texture_style_choice.item_selected.connect(func(index):snapshot();set_texture_style(texture_style_choice.get_item_id(index),true))
 stack.build(ground_settings.section(ground_section,"Material library and layers",true))
 var old_tools=ground_settings.section(ground_section,"Legacy paint and variation")
 var legacy_switch=CheckBox.new();legacy_switch.text="Use legacy variation and paint";old_tools.add_child(legacy_switch)
 stack.legacy_switch=legacy_switch
 legacy_switch.toggled.connect(func(on):snapshot();stack.legacy=on;stack.selected=-1;stack.refresh();ground_settings.apply())
 stack.legacy_panel=VBoxContainer.new();old_tools.add_child(stack.legacy_panel);stack.legacy_panel.hide()
 texture_paint.build(stack.legacy_panel)
 add_button(old_tools,"Select legacy brush",func():stack.selected=-1;legacy_switch.button_pressed=true;stack.refresh();set_tool(8))
 trails.make_ui(ground_settings.section(ground_section,"Dirt trails"))
 ground_settings.editor=self;ground_settings.build(ground_section,stack.legacy_panel);ground_settings.apply();texture_style_choice.select(texture_style_choice.get_item_index(texture_style))
 grass_density=OptionButton.new()
 for text in ["Ground only","Sparse: 4 clumps / hex","Medium: 8 clumps / hex","Dense: 16 clumps / hex"]:grass_density.add_item(text)
 grass_density.select(0);grass_density.item_selected.connect(func(i):snapshot();grass_coverage.per_hex=[0,4,8,16][i];rebuild_grass());box.add_child(grass_density)
 grass_detail=OptionButton.new();grass_detail.add_item("Lower-poly: 32 triangles / clump");grass_detail.add_item("Original: 200 triangles / clump")
 grass_detail.item_selected.connect(func(i):snapshot();grass_coverage.set_original(i==1);update_grass_info());box.add_child(grass_detail)
 var scale_row=HBoxContainer.new();box.add_child(scale_row)
 var scale_text=Label.new();scale_text.text="Grass scale";scale_row.add_child(scale_text)
 grass_scale=SpinBox.new();grass_scale.min_value=.15;grass_scale.max_value=1.;grass_scale.step=.05;grass_scale.value=.5
 grass_scale.value_changed.connect(func(v):snapshot();grass_coverage.clump_scale=v;rebuild_grass());scale_row.add_child(grass_scale)
 grass_info=Label.new();box.add_child(grass_info)
 grass_density.hide();grass_detail.hide();scale_row.hide();grass_info.hide()
 var grass_views=HBoxContainer.new();box.add_child(grass_views)
 add_button(grass_views,"Combat distance",combat_distance)
 add_button(grass_views,"Fit whole map",fit_camera)
 var common_box=box;box=land_section
 var dimensions=Label.new();dimensions.text="Rectangle size (hexes): width x length";box.add_child(dimensions)
 var dimension_row=HBoxContainer.new();box.add_child(dimension_row)
 width_box=SpinBox.new();width_box.min_value=4;width_box.max_value=64;width_box.step=1;width_box.value=map_width;dimension_row.add_child(width_box)
 length_box=SpinBox.new();length_box.min_value=4;length_box.max_value=64;length_box.step=1;length_box.value=map_length;dimension_row.add_child(length_box)
 add_button(box,"Apply map size",resize_map)
 var resize_note=Label.new();resize_note.text="New ground is grass at level 0.\nShrinking trims outside terrain; Undo restores it.";box.add_child(resize_note)

 tool=OptionButton.new()
 for text in ["Select hex","Paint height / add hex","Raise (+2 ft 8 in)","Lower (-2 ft 8 in)","Reset to level 0","Ramp: low hex -> adjacent high hex","Stream: click downstream path","Trail: click path","Texture paint","Tree placement"]:tool.add_item(text)
 tool.item_selected.connect(set_tool);box.add_child(tool)
 stream_controls=VBoxContainer.new();water_section.add_child(stream_controls)
 add_button(stream_controls,"Place stream",func():set_tool(6))
 var stream_row=HBoxContainer.new();stream_controls.add_child(stream_row)
 var stream_label=Label.new();stream_label.text="Stream width";stream_row.add_child(stream_label)
 stream_width=preload("res://world_maps/distance_control.gd").new();stream_width.min_value=1.;stream_width.max_value=8.;stream_width.value=3.2;stream_row.add_child(stream_width)
 var depth_row=HBoxContainer.new();stream_controls.add_child(depth_row)
 var depth_label=Label.new();depth_label.text="Stream depth";depth_row.add_child(depth_label)
 stream_depth=preload("res://world_maps/distance_control.gd").new();stream_depth.min_value=.25;stream_depth.max_value=1.2;stream_depth.value=.65;depth_row.add_child(stream_depth)
 add_button(stream_controls,"Apply width / depth",streams.apply_settings)
 var stream_buttons=HBoxContainer.new();stream_controls.add_child(stream_buttons)
 add_button(stream_buttons,"Finish",streams.finish);add_button(stream_buttons,"Cancel",streams.cancel_draft)
 add_button(stream_controls,"Clear stream",streams.clear_stream)
 var label=Label.new();label.text="Paint / selected height";box.add_child(label)
 elevation=preload("res://world_maps/distance_control.gd").new();elevation.min_value=0.;elevation.max_value=12.;elevation.value=paint_height;elevation.value_changed.connect(func(v):paint_height=v);box.add_child(elevation)
 add_button(box,"Apply height to selected hex",func():
  if inside_map(selected):snapshot();gen.cells[gen.key(selected)]={"h":paint_height};queue_region(selected);mark_selection()
 )
 add_button(box,"Remove selected ramp",func():
  if gen.cells.has(gen.key(selected)):snapshot();gen.cells[gen.key(selected)].erase("ramp");queue_region(selected)
 )
 var row=HBoxContainer.new();common_box.add_child(row);add_button(row,"Undo",undo);add_button(row,"Redo",redo)
 var seed_label=Label.new();seed_label.text="Map seed";box.add_child(seed_label)
 seed_box=SpinBox.new();seed_box.min_value=0;seed_box.max_value=999999;seed_box.step=1;seed_box.value=gen.seed
 seed_box.value_changed.connect(func(v):snapshot();gen.seed=int(v);queue_all());box.add_child(seed_box)
 var size_label=Label.new();size_label.text="Rock size";box.add_child(size_label);size_label.hide()
 size=HSlider.new();size.min_value=.12;size.max_value=.45;size.step=.01;size.value=gen.rock_size
 size.drag_ended.connect(func(changed):if changed:snapshot();gen.rock_size=size.value;queue_all());box.add_child(size);size.hide()
 box=common_box
 row=HBoxContainer.new();box.add_child(row)
 add_button(row,"Save map",func():open_dialog("save"))
 add_button(row,"Load map",func():open_dialog("load"))
 add_button(box,"Bake for Combat",func():bake_for_combat(false))
 add_button(box,"Test in Combat",func():bake_for_combat(true))
 add_button(box,"Return to main menu",func():return_requested.emit())
 add_button(box,"Export Godot scene",func():open_dialog("export"))
 status=Label.new();status.custom_minimum_size.x=325;status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.text="Select a hex, or choose Paint to add terrain.";box.add_child(status)
 var help=Label.new();help.text="Left click/drag: chosen tool\nMiddle drag: pan\nRight drag: pan / wheel: zoom\n[ / ]: rotate 60 degrees\nWASD: pan | Ctrl+Z: undo";box.add_child(help)
 dialog=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.use_native_dialog=true;dialog.file_selected.connect(file_selected);add_child(dialog)
 show_editor_section(0)
func show_editor_section(index:int):
 for i in editor_sections.size():
  editor_sections[i].visible=i==index;editor_tabs[i].set_pressed_no_signal(i==index)
 if mode not in [[0,1,2,3,4,5],[0,7,8],[0,9],[0,6]][index]:set_tool(0)
func set_tool(index:int):
 stack.painting=false;texture_paint.end_stroke()
 if mode==6 and index!=6:streams.discard_draft()
 if mode==7 and index!=7:trails.discard_draft()
 trails.controls.visible=true
 if index==7:trails.controls.get_parent().show()
 mode=index;tool.select(index);stream_controls.visible=true
 if index in [7,8]:show_editor_section(1)
 if index==9:show_editor_section(2)
 if index==6:show_editor_section(3)
 painting=false;panning=false;orbit=false;ramp_from=Vector2i(999,999)
 status.text="Click terrain to use "+tool.get_item_text(index)
func map_data()->Dictionary:return {"terrain_stack":stack.data(),"vegetation":vegetation.data(),"texture_paint":texture_paint.data(),"ground_material":{"style":texture_style,"controls":ground_settings.values.duplicate()},"trails":trails.paths.duplicate(true),"stream":streams.recipe.duplicate(true),"simple_grass_enabled":simple_grass.enabled,"version":1,"layout":"offset_rows","map_width":map_width,"map_length":map_length,"cell_order":gen.cells.keys(),"seed":gen.seed,"rock_size":gen.rock_size,"cells":gen.cells.duplicate(true),"grass_coverage":{"per_hex":grass_coverage.per_hex,"original":grass_coverage.original,"scale":grass_coverage.clump_scale}}
func snapshot():
 undo_stack.append(map_data());if undo_stack.size()>50:undo_stack.pop_front()
 redo_stack.clear()
func restore(data:Dictionary):
 stack.painting=false
 var current_terrain=map_data();current_terrain.erase("trails");current_terrain.erase("ground_material");current_terrain.erase("texture_paint");current_terrain.erase("vegetation")
 stack.restore(data.get("terrain_stack",{}))
 current_terrain.erase("terrain_stack")
 texture_paint.restore(data.get("texture_paint",{}))
 var ground_data=data.get("ground_material",{})
 if ground_data is Dictionary and not ground_data.is_empty():
  ground_settings.load_values(ground_data.get("controls",{}));set_texture_style(int(ground_data.get("style",texture_style)))
 var incoming_terrain=data.duplicate(true);incoming_terrain.erase("terrain_stack");incoming_terrain.erase("trails");incoming_terrain.erase("ground_material");incoming_terrain.erase("texture_paint");incoming_terrain.erase("vegetation")
 vegetation.restore(data.get("vegetation",[]))
 if trails.same_recipe(current_terrain,incoming_terrain):
  trails.paths=data.get("trails",[]).duplicate(true);trails.discard_draft();trails.request()
  if not trails.paths.is_empty():trails.width_control.set_value_no_signal(trails.paths[-1].width)
  return
 trails.paths=data.get("trails",[]).duplicate(true);trails.discard_draft()
 if not trails.paths.is_empty():trails.width_control.set_value_no_signal(trails.paths[-1].width)
 streams.recipe=data.get("stream",{}).duplicate(true);streams.discard_draft();streams.request(streams.recipe)
 stream_width.set_value_no_signal(streams.recipe.get("settings",{}).get("width",3.2))
 stream_depth.set_value_no_signal(streams.recipe.get("settings",{}).get("depth",.65))
 simple_grass.enabled=false # Ground-only evaluation; saved maps must not restore plugin scatter.
 simple_grass_toggle.set_pressed_no_signal(combat_grass.visible)
 var grass=data.get("grass_coverage",{"per_hex":0,"original":false,"scale":.5})
 grass_coverage.per_hex=0;grass_coverage.original=bool(grass.original);grass_coverage.clump_scale=float(grass.scale)
 grass_density.select([0,4,8,16].find(grass_coverage.per_hex));grass_detail.select(1 if grass_coverage.original else 0);grass_scale.set_value_no_signal(grass_coverage.clump_scale)
 map_width=int(data.get("map_width",12));map_length=int(data.get("map_length",10))
 if not data.has("map_width"):
  for k in data.cells:
   var c=gen.coord(k);map_width=mini(64,maxi(map_width,2*(absi(c.x)+1)));map_length=mini(64,maxi(map_length,2*(absi(c.y)+1)))
 width_box.set_value_no_signal(map_width);length_box.set_value_no_signal(map_length)
 gen.cells={}
 for k in data.get("cell_order",data.cells.keys()):
  if data.cells.has(k):gen.cells[k]=data.cells[k].duplicate(true)
 gen.seed=int(data.seed);gen.rock_size=float(data.rock_size);seed_box.set_value_no_signal(gen.seed);size.set_value_no_signal(gen.rock_size);queue_all()
func undo():
 if mode==7:trails.undo_point();return
 if mode==6:streams.undo_point();return
 if undo_stack.is_empty():return
 redo_stack.append(map_data());restore(undo_stack.pop_back());status.text="Undone."
func redo():
 if mode==7:trails.redo_point();return
 if mode==6:streams.redo_point();return
 if redo_stack.is_empty():return
 undo_stack.append(map_data());restore(redo_stack.pop_back());status.text="Redone."
func queue_all():
 build_revision+=1
 build_requested=true
 build_due=Time.get_ticks_msec()+120
 build_result={};build_apply_keys.clear()
 if build_job:build_job.cancel()
 pending.clear()
 for k in gen.cells:pending.append(gen.coord(k))
 # Empty maps still need a completed revision for exports/tests.
 if pending.is_empty():pending.append(Vector2i(99999,99999))
 status.text="Updating terrain..."
func queue_region(_c:Vector2i):
 queue_all()
func service_build():
 var began=Time.get_ticks_usec()
 if build_thread and not build_thread.is_alive():
  var result=build_thread.wait_to_finish()
  build_thread=null;build_job=null
  if result.get("revision",-1)==build_revision and not result.get("cancelled",false):
   build_result=result;build_apply_keys=result.meshes.keys()
  else:build_discarded+=1
 if build_requested and build_thread==null and Time.get_ticks_msec()>=build_due:
  build_requested=false
  build_job=preload("res://world_maps/terrain_build_job.gd").new()
  build_job.revision=build_revision
  build_job.generator_script=Generator if generator_index==0 else PreviousGenerator
  build_job.cells=gen.cells.duplicate(true);build_job.seed=gen.seed;build_job.rock_size=gen.rock_size
  if generator_index==0:
   build_job.flush_cut=gen.flush_cut_enabled;build_job.support=gen.support_enabled
  build_thread=Thread.new()
  var error=build_thread.start(build_job.run)
  if error!=OK:
   status.text="Terrain worker failed to start."
   build_job=null;build_thread=null;pending.clear()
 if not build_result.is_empty():
  while not build_apply_keys.is_empty() and Time.get_ticks_usec()-began<4000:
   var k=build_apply_keys.pop_front()
   if not chunks.has(k):
    var chunk=MeshInstance3D.new();chunk.name="Hex_"+k.replace(",","_");add_child(chunk);chunks[k]=chunk
   chunks[k].mesh=build_result.meshes[k];chunks[k].material_override=material
   meta[k]=build_result.meta[k]
   pending.erase(gen.coord(k))
  if build_apply_keys.is_empty():
   for k in chunks.keys():
    if not gen.cells.has(k):chunks[k].queue_free();chunks.erase(k);meta.erase(k)
   # Transfer ownership only after the worker has exited; no shared mutable generator.
   gen=build_result.generator
   rebuild_ground();make_grid();mark_selection()
   if not build_result.edge.is_empty():
    preload("res://world_maps/cut_edge_mask.gd").apply(self,build_result.edge)
   else:material.set_shader_parameter("cut_edge_ready",false)
   last_build_ms=build_result.elapsed_ms
   applied_revision=build_result.revision
   vegetation.reground()
   build_result={}
   pending.clear()
   update_material_bounds()
   streams.terrain_changed()
   trails.request()
   rebuild_grass()
   status.text="Terrain ready."
 build_main_max_ms=maxf(build_main_max_ms,(Time.get_ticks_usec()-began)/1000.)
func _exit_tree():
 if build_job:build_job.cancel()
 if build_thread:
  build_thread.wait_to_finish()
  build_thread=null
func build_one(c:Vector2i):
 var start=Time.get_ticks_usec();var mesh=gen.build(c);var k=gen.key(c)
 if not chunks.has(k):
  var chunk=MeshInstance3D.new();chunk.name="Hex_"+k.replace(",","_");add_child(chunk);chunks[k]=chunk
 chunks[k].mesh=mesh;chunks[k].material_override=material
 meta[k]={"triangles":gen.triangle_count,"rocks":gen.accepted,"rejected":gen.rejected}
 total_ms+=(Time.get_ticks_usec()-start)/1000.
func triangle_total()->int:
 var total=ground.mesh.get_faces().size()/3 if ground and ground.mesh else 0
 for data in meta.values():total+=int(data.triangles)
 return total+vegetation.triangles()+streams.triangles+grass_coverage.triangles()+author_grass.count*4+combat_grass.triangles
func make_grid():
 if grid:remove_child(grid);grid.queue_free()
 var mesh=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINES)
 for c in map_coords():
  for e in range(6):
   var a=gen.corner(c,e);var b=gen.corner(c,(e+1)%6);a.y=.006;b.y=.006;mesh.surface_add_vertex(a);mesh.surface_add_vertex(b)
 mesh.surface_end()
 var obj=MeshInstance3D.new();obj.mesh=mesh;var mat=ShaderMaterial.new();mat.shader=load("res://world_maps/streams/grid.gdshader");obj.material_override=mat;add_child(obj);grid=obj;grid.visible=show_hex_outlines;streams.bind_materials(streams.size>0)
func mark_selection():
 if not inside_map(selected):selection.mesh=null;return
 var mesh=ImmediateMesh.new()
 # Both guides remain visible through terrain: blue at map datum, yellow on top.
 var base_mat=StandardMaterial3D.new()
 base_mat.albedo_color=Color(.12,.5,1.)
 base_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 base_mat.no_depth_test=true
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,base_mat)
 for edge in range(6):
  for corner_index in [edge,(edge+1)%6]:
   var p=gen.corner(selected,corner_index);p.y=.025;mesh.surface_add_vertex(p)
 mesh.surface_end()
 var top_mat=StandardMaterial3D.new()
 top_mat.albedo_color=Color(1.,.85,.1)
 top_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 top_mat.no_depth_test=true
 # At zero height the guides coincide; give the yellow surface guide priority.
 top_mat.render_priority=1
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,top_mat)
 for edge in range(6):
  var a=gen.corner(selected,edge);var b=gen.corner(selected,(edge+1)%6)
  for i in range(4):
   for t in [float(i)/4.,float(i+1)/4.]:
    var p=a.lerp(b,t);p.y=(gen.height(selected,p) if gen.cells.has(gen.key(selected)) else 0.)+.025;mesh.surface_add_vertex(p)
 mesh.surface_end()
 selection.material_override=null
 selection.mesh=mesh
func pick(screen:Vector2)->Vector2i:
 var origin=camera.project_ray_origin(screen);var direction=camera.project_ray_normal(screen);var best=INF;var result=Vector2i(999,999)
 for k in gen.cells:
  var c=gen.coord(k);var n=gen.normal(c);var p=gen.center(c);p.y=gen.height(c,p)
  var denom=n.dot(direction)
  if absf(denom)<.000001:continue
  var t=n.dot(p-origin)/denom
  if t>0 and t<best and gen.contains(c,origin+direction*t):best=t;result=c
 if best<INF:return result
 var t=-origin.y/direction.y
 return gen.from_world(origin+direction*t)
func apply_tool(c:Vector2i):
 if not inside_map(c):status.text="Outside the map. Increase its width or length to add ground here.";return
 selected=c;var k=gen.key(c)
 if mode==7:trails.add_point(c);mark_selection();return
 if mode==6:streams.add_point(c);mark_selection();return
 if mode==0:
  streams.ripple_at(gen.center(c))
  paint_height=float(gen.cells[k].h) if gen.cells.has(k) else 0.;elevation.set_value_no_signal(paint_height)
 elif mode==1:
  snapshot();gen.cells[k]={"h":paint_height};queue_region(c)
 elif mode==2 or mode==3:
  snapshot();gen.cells[k]={"h":clampf(float(gen.cells.get(k,{"h":0.}).h)+(.4 if mode==2 else -.4),0.,12.)};queue_region(c)
 elif mode==4:
  snapshot();gen.cells.erase(k)
  for other in gen.cells:
   if gen.cells[other].get("ramp","")==k:gen.cells[other].erase("ramp")
  queue_region(c)
 elif mode==5:
  if not gen.cells.has(k):snapshot();gen.cells[k]={"h":0.}
  if ramp_from.x==999:
   ramp_from=c;status.text="Now click an adjacent higher hex.";mark_selection();return
  var difference=c-ramp_from
  if not Generator.DIRS.has(difference):status.text="Ramp endpoint must share a hex edge.";return
  if float(gen.cells[k].h)<=float(gen.cells[gen.key(ramp_from)].h):status.text="Choose a higher endpoint.";return
  snapshot();gen.cells[gen.key(ramp_from)]["ramp"]=k;queue_region(ramp_from);ramp_from=Vector2i(999,999)
 mark_selection()
 status.text="Hex %s | changes regenerate locally"%k
func rotate_isometric(direction:int):
 yaw=wrapf(yaw+direction*PI/3.,0.,TAU);aim()
func aim():
 pitch=ISOMETRIC_PITCH
 camera.position=focus+Vector3(cos(yaw)*cos(pitch),sin(pitch),sin(yaw)*cos(pitch))*40.;camera.look_at(focus)
func fit_camera():
 var lo=Vector3(INF,INF,INF);var hi=-lo
 for c in map_coords():
  var p=gen.center(c);p.y=float(gen.cells.get(gen.key(c),{"h":0.}).h);lo=lo.min(p);hi=hi.max(p)
 focus=(lo+hi)/2.;camera.size=maxf(7.,(hi-lo).length()*1.12+2.);camera.h_offset=-camera.size*.18;aim()
func _process(delta):
 service_build()
 elapsed+=delta
 if elapsed>.5:
  elapsed=0.;var rate=Engine.get_frames_per_second()
  fps.text="%d FPS | %.1f ms/frame"%[rate,1000./maxf(rate,1)]
  stats.text="%d x %d map | %d triangles\nLast rebuild %.1f ms | %d queued"%[map_width,map_length,triangle_total(),last_build_ms,pending.size()]
 if camera==null or video_settings.is_open():return
 var p=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
 if p.length_squared()>0:focus+=p.rotated(Vector3.UP,-yaw-PI/2)*delta*7.;aim()
func _unhandled_input(event):
 if video_settings.is_open():return
 if mode==9 and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  vegetation.handle(event);return
 if mode==8 and (event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)):
  if stack.selected>=0:stack.handle(event)
  elif stack.legacy:texture_paint.handle(event)
  return
 if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed:
  if event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
   rotate_isometric(-1 if event.keycode==KEY_BRACKETLEFT else 1)
   get_viewport().set_input_as_handled();return
 if event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode==KEY_Z:undo();return
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
   panning=true;orbit=false;painting=false;get_viewport().set_input_as_handled()
  if event.button_index==MOUSE_BUTTON_MIDDLE and event.pressed:
   panning=true;orbit=false;painting=false;get_viewport().set_input_as_handled()
  if event.button_index==MOUSE_BUTTON_LEFT:
   painting=event.pressed
   if painting:last_painted=pick(event.position);apply_tool(last_painted)
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:camera.size=maxf(3.,camera.size*.9)
  if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:camera.size=minf(70.,camera.size*1.1)
 if event is InputEventMouseMotion:
  if painting and mode in [1,2,3,4]:
   var c=pick(event.position)
   if c!=last_painted:last_painted=c;apply_tool(c)
func open_dialog(action:String):
 dialog_action=action;dialog.current_dir=ProjectSettings.globalize_path("user://maps")
 DirAccess.make_dir_recursive_absolute(dialog.current_dir)
 dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE if action=="load" else FileDialog.FILE_MODE_SAVE_FILE
 dialog.filters=PackedStringArray(["*.tscn ; Godot scene"] if action=="export" else ["*.json ; Native terrain recipe"])
 dialog.current_file="terrain.tscn" if action=="export" else "map.json";dialog.popup_centered_ratio(.7)
func valid_stream(value)->bool:
 if not value is Dictionary:return false
 if value.is_empty():return true
 if not value.has_all(["points","settings"]) or not value.points is Array or value.points.size()<2 or value.points.size()>64:return false
 for p in value.points:
  if not p is Dictionary or not p.has_all(["x","y"]):return false
  for axis in ["x","y"]:
   if not (p[axis] is float or p[axis] is int) or not is_finite(float(p[axis])) or absf(float(p[axis]))>64.:return false
 var settings=value.settings
 if not settings is Dictionary or not settings.has("enabled") or not settings.enabled is bool:return false
 for spec in [["width",1.,8.],["depth",.25,1.2],["level",-.6,-.02],["speed",0.,2.],["ripple",0.,1.]]:
  if not settings.has(spec[0]):return false
  var v=settings[spec[0]]
  if not (v is float or v is int) or not is_finite(float(v)) or v<spec[1] or v>spec[2]:return false
 return true
func valid_data(data)->bool:
 if not data is Dictionary or not data.has_all(["version","cells","seed","rock_size"]):return false
 if data.has("terrain_stack") and not stack.valid(data.terrain_stack):return false
 if data.has("vegetation") and not vegetation.valid(data.vegetation):return false
 if data.has("trails") and not trails.valid(data.trails):return false
 if data.has("stream") and not valid_stream(data.stream):return false
 if int(data.version)!=1 or not data.cells is Dictionary or data.cells.size()>4096:return false
 if data.has("grass_coverage"):
  var grass=data.grass_coverage
  if not grass is Dictionary or not grass.has_all(["per_hex","original","scale"]):return false
  if not (grass.per_hex is float or grass.per_hex is int) or not is_finite(float(grass.per_hex)):return false
  if float(grass.per_hex)!=int(grass.per_hex) or int(grass.per_hex) not in [0,4,8,16] or not grass.original is bool:return false
  if not (grass.scale is float or grass.scale is int) or not is_finite(float(grass.scale)) or grass.scale<.15 or grass.scale>1.:return false
 if data.has("map_width") or data.has("map_length"):
  if not data.has_all(["map_width","map_length"]):return false
  for name in ["map_width","map_length"]:
   if not (data[name] is float or data[name] is int):return false
   if not is_finite(float(data[name])) or float(data[name])!=int(data[name]) or int(data[name])<4 or int(data[name])>64:return false
 if data.has("cell_order"):
  if not data.cell_order is Array or data.cell_order.size()!=data.cells.size():return false
  var unique={}
  for key in data.cell_order:
   if not key is String or not data.cells.has(key) or unique.has(key):return false
   unique[key]=true
 if not is_finite(float(data.rock_size)) or float(data.rock_size)<.12 or float(data.rock_size)>.45:return false
 for k in data.cells:
  if not k is String or k.split(",").size()!=2:return false
  var c=gen.coord(k)
  if abs(c.x)>64 or abs(c.y)>64:return false
  var item=data.cells[k]
  if not item is Dictionary or not item.has("h") or not is_finite(float(item.h)) or float(item.h)<0 or float(item.h)>12:return false
  if item.has("ramp"):
   if not data.cells.has(item.ramp) or not Generator.DIRS.has(gen.coord(item.ramp)-c):return false
 return true
func file_selected(filename:String):
 if dialog_action=="save":
  var f=FileAccess.open(filename,FileAccess.WRITE)
  if f:f.store_string(JSON.stringify(map_data(),"\t"));status.text="Saved "+filename
 elif dialog_action=="load":
  var data=JSON.parse_string(FileAccess.get_file_as_string(filename))
  if not valid_data(data):status.text="Invalid terrain recipe.";return
  snapshot();restore(data);status.text="Loaded native recipe; rebuilding."
 else:
  if not pending.is_empty() or streams.busy or trails.busy:status.text="Wait for regeneration before exporting.";return
  var root=Node3D.new();root.name="ProceduralTerrain"
  var mat=material.duplicate(true);mat.shader=material.shader.duplicate();mat.shader.resource_path=""
  mat.shader.code=mat.shader.code.replace('#include "source_material.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/source_material.gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "type_a_material.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/type_a_material.gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "grass_pbr.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/grass_pbr.gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "trails/trail_material.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/trails/trail_material.gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "streams/water_depth.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/streams/water_depth.gdshaderinc"))
  for k in chunks:
   var mesh=MeshInstance3D.new();mesh.name=chunks[k].name;mesh.mesh=chunks[k].mesh;mesh.material_override=mat;root.add_child(mesh);mesh.owner=root
  if ground and ground.mesh:
   var ground_copy=MeshInstance3D.new();ground_copy.name="LevelZeroGrass";ground_copy.mesh=ground.mesh;ground_copy.material_override=mat;root.add_child(ground_copy);ground_copy.owner=root
  root.set_meta("map_width",map_width);root.set_meta("map_length",map_length);root.set_meta("layout","offset_rows")
  streams.export_into(root)
  grass_coverage.export_into(root)
  simple_grass.export_into(root)
  vegetation.export_into(root)
  var packed=PackedScene.new();var error=packed.pack(root)
  if error==OK:error=ResourceSaver.save(packed,filename)
  root.free();status.text="Exported Godot scene" if error==OK else "Export error "+str(error)



func configure_material(index:int):
 var states={}
 if material:
  for param in ["grass_enabled","gray_mode","filter_grid"]:
   states[param]=material.get_shader_parameter(param)
 material=ShaderMaterial.new()
 material.shader=load("res://world_maps/terrain.gdshader" if index==0 else "res://world_maps/material_previous.gdshader")
 if index==0:
  # Rock materials retain the author curves; ground uses copied combat simulator textures.
  var data=JSON.parse_string(FileAccess.get_file_as_string("res://world_maps/assets/author_curves.json"))
  var img=Image.create(257,2,false,Image.FORMAT_RGBAF)
  for row in range(2):
   for x in range(257):
    var v=data[row][x];img.set_pixel(x,row,Color(v[0],v[1],v[2],v[3]))
  material.set_shader_parameter("author_curves",ImageTexture.create_from_image(img))
  for i in range(3):material.set_shader_parameter(["stone_color","moss_color","grass_color"][i],PALETTES[palette_index][i])
 for param in states:
  if states[param]!=null:material.set_shader_parameter(param,states[param])
 for k in chunks:chunks[k].material_override=material
 if ground:ground.material_override=material
 update_material_bounds()
func update_material_bounds():
 if streams.is_inside_tree():streams.bind_materials(streams.size>0)
 if material:
  material.set_shader_parameter("combat_grass_texture",load("res://world_maps/assets/combat_grass/grass-short-v1.png"))
  material.set_shader_parameter("combat_soil_texture",load("res://world_maps/assets/combat_grass/dirt-path-v1.png"))
 apply_texture_style()
 if material:material.set_shader_parameter("source_geometry",generator_index==0)
 if material==null:return
 var lo=Vector3(INF,INF,INF);var hi=-lo
 for c in map_coords():
  for edge in range(6):
   var p=gen.corner(c,edge);p.y=gen.height(c,p) if gen.cells.has(gen.key(c)) else 0.;lo=lo.min(p);hi=hi.max(p)
 lo.y=-.08
 material.set_shader_parameter("terrain_min",lo)
 material.set_shader_parameter("terrain_extent",hi-lo)
 request_material_cache(lo,hi)

func configure_generator(index:int):
 var state=map_data()
 generator_index=index
 gen=Generator.new() if index==0 else PreviousGenerator.new()
 restore(state)

func inside_map(c:Vector2i)->bool:
 var col=c.x+floori(c.y/2.)
 return col>=-map_width/2 and col<map_width-map_width/2 and c.y>=-map_length/2 and c.y<map_length-map_length/2
func map_coords()->Array[Vector2i]:
 var result:Array[Vector2i]=[]
 for row in range(-map_length/2,map_length-map_length/2):
  for col in range(-map_width/2,map_width-map_width/2):result.append(Vector2i(col-floori(row/2.),row))
 return result
func resize_map():
 var w=int(width_box.value);var h=int(length_box.value)
 if w==map_width and h==map_length:return
 snapshot();map_width=w;map_length=h
 for k in gen.cells.keys():
  if not inside_map(gen.coord(k)):gen.cells.erase(k)
 for k in gen.cells:
  if gen.cells[k].has("ramp") and not gen.cells.has(gen.cells[k].ramp):gen.cells[k].erase("ramp")
 selected=Vector2i(999,999);ramp_from=selected
 queue_all();mark_selection();fit_camera()
 status.text="Map resized to %d x %d. New ground is level-0 grass."%[map_width,map_length]
func rebuild_ground():
 if not ground:ground=MeshInstance3D.new();ground.name="LevelZeroGrass";add_child(ground)
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var count=0
 for c in map_coords():
  if gen.cells.has(gen.key(c)):continue
  for edge in range(6):
   for p in [gen.center(c),gen.corner(c,edge),gen.corner(c,(edge+1)%6)]:
    st.set_normal(Vector3.UP);st.set_color(Color(.5,1.,.5,1.));st.set_uv(Vector2(p.x,p.z));st.set_uv2(Vector2.ZERO);st.add_vertex(p)
   count+=1
 ground.mesh=st.commit() if count else null;ground.material_override=material

func pan_screen(previous:Vector2,current:Vector2):
 # Intersect both screen rays with the focus plane: follows the pointer at every
 # zoom/yaw/pitch, rather than moving in fixed world axes or fixed pixel speed.
 var a=camera.project_ray_origin(previous);var ad=camera.project_ray_normal(previous)
 var b=camera.project_ray_origin(current);var bd=camera.project_ray_normal(current)
 if absf(ad.y)<.00001 or absf(bd.y)<.00001:return
 var pa=a+ad*((focus.y-a.y)/ad.y);var pb=b+bd*((focus.y-b.y)/bd.y)
 focus+=pa-pb;aim()
func _input(event):
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
  if not video_settings.is_open() and mode in [8,9]:set_tool(0)
  elif not video_settings.is_open() and mode==7:trails.cancel_draft()
  elif not video_settings.is_open() and mode==6:streams.cancel_draft()
  else:video_settings.set_open(not video_settings.is_open())
  get_viewport().set_input_as_handled();return
 if video_settings.is_open():return
 if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
  var focused=get_viewport().gui_get_focus_owner()
  if not (focused is LineEdit or focused is TextEdit):
   show_editor_section(event.keycode-KEY_1);get_viewport().set_input_as_handled();return
 if mode in [6,7] and event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
  if event.keycode==KEY_Z:
   if event.shift_pressed:redo()
   else:undo()
   get_viewport().set_input_as_handled();return
  if event.keycode==KEY_Y:redo();get_viewport().set_input_as_handled();return
 # Release is handled even over UI so the camera cannot remain stuck dragging.
 if event is InputEventMouseButton and not event.pressed:
  if event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:panning=false;orbit=false
  if event.button_index==MOUSE_BUTTON_LEFT:painting=false;stack.painting=false;texture_paint.end_stroke()
 if event is InputEventMouseMotion:
  if panning:pan_screen(event.position-event.relative,event.position);get_viewport().set_input_as_handled()

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:panning=false;orbit=false;painting=false;stack.painting=false;texture_paint.end_stroke()

func rebuild_grass():
 grass_coverage.rebuild(self);update_grass_info()
 simple_grass.rebuild(self)
 author_grass.rebuild(self)
 combat_grass.rebuild(self)
func update_grass_info():
 if grass_info:grass_info.text="%d clumps | %d grass triangles"%[grass_coverage.count,grass_coverage.triangles()]
func combat_distance():
 var offset=Vector3(0,30,32).rotated(Vector3.UP,-PI/3.)
 yaw=atan2(offset.z,offset.x);pitch=atan2(30.,32.);focus=Vector3.ZERO;aim()
 var aspect=get_viewport().get_visible_rect().size.aspect();var ray=-camera.global_basis.z
 var right=camera.global_basis.x-ray*(camera.global_basis.x.y/ray.y)
 var up=camera.global_basis.y-ray*(camera.global_basis.y.y/ray.y)
 var span=maxf(absf(right.x)*aspect+absf(up.x),absf(right.z)*aspect+absf(up.z))
 camera.size=minf(37.,18.*1.5/span);camera.h_offset=-camera.size*.18;aim()

func request_material_cache(lo:Vector3,hi:Vector3):
 if generator_index==0:
  var flat=true
  for cell in gen.cells.values():
   if absf(float(cell.h))>.00001 or cell.has("ramp"):flat=false;break
  if flat:return # No exposed procedural rock material on a flat grass field.
 if not material_cache_enabled:return
 if material==null or material.shader!=load("res://world_maps/terrain.gdshader"):return
 # Existing bake includes two units of vertical padding. Reuse it for edits
 # within that coverage; terrain coordinates still update independently.
 var needed_min=Vector3(lo.x-2.,-hi.z-2.,lo.y-.1)
 var needed_max=Vector3(hi.x+2.,-lo.z+2.,hi.y+.1)
 if material_cache_owner==material.get_instance_id() and material_cache_palette==palette_index:
  if needed_min.x>=material_cache_min.x and needed_min.y>=material_cache_min.y and needed_min.z>=material_cache_min.z and needed_max.x<=material_cache_max.x and needed_max.y<=material_cache_max.y and needed_max.z<=material_cache_max.z:return
 var key=str([lo,hi,material.get_instance_id(),palette_index])
 if key==material_cache_key or material_cache_busy:return
 material_cache_busy=true
 await get_tree().process_frame
 var target=material
 # Map bounds plus an outward rock margin, converted to source Z-up.
 var minimum=Vector3(lo.x-2.,-hi.z-2.,lo.y-2.)
 var maximum=Vector3(hi.x+2.,-lo.z+2.,hi.y+2.)
 await preload("res://world_maps/type_a_cache.gd").fill(get_tree(),target,minimum,maximum)
 material_cache_min=minimum;material_cache_max=maximum
 material_cache_owner=target.get_instance_id();material_cache_palette=palette_index
 material_cache_key=key;material_cache_busy=false
 author_grass.rebuild(self)
 combat_grass.rebuild(self)
 update_material_bounds()






func update_cut_edge_mask():
 if gen.has_method("is_cut_rock") and gen.flush_cut_enabled:
  preload("res://world_maps/cut_edge_mask.gd").build(self)
 else:material.set_shader_parameter("cut_edge_ready",false)



func set_texture_style(index:int,reset_surface=false):
 if reset_surface and Library.key_for(index)!="":
  var item=Library.ITEMS[Library.key_for(index)]
  var defaults=preload("res://world_maps/ground_texture_controls.gd").new().values
  for pair in [["terrain_base_feet","repeat_ft"],["grass_roughness_floor","roughness_floor"],["grass_normal_strength","normal_strength"],["grass_ao_strength","ao_strength"],["grass_height_inches","relief_in"],["grass_specular","specular"],["grass_micro_amount","micro"],["grass_macro_amount","macro"]]:
   ground_settings.values[pair[0]]=item.get(pair[1],defaults[pair[0]])
  ground_settings.load_values(ground_settings.values)
 texture_style=index if Library.key_for(index)!="" else clampi(index,0,12)
 texture_style_choice.select(texture_style_choice.get_item_index(texture_style))
 apply_texture_style()
 ground_settings.apply()
 stack.bind()
 combat_grass.rebuild(self)
func grass_texture_folder():
 return "res://world_maps/assets/"+({3:"meshy_grass",4:"uniform_grass",5:"isotropic_grass",6:"uniform_grass",7:"uniform_grass",8:"seamless_uniform_grass",9:"seamless_uniform_grass",10:"grass_image_trial",11:"grass_dry",12:"grass_worn"}.get(texture_style,"meshy_grass"))+"/"
func apply_texture_style():
 if not material:return
 texture_paint.bind()
 trails.bind()
 stack.bind()
 material.set_shader_parameter("texture_style",3 if texture_style>=3 else texture_style)
 combat_grass.prepare()
 for target in [material,combat_grass.material]:
  target.set_shader_parameter("grass_stochastic",texture_style==7 or texture_style==9)
  target.set_shader_parameter("grass_rotated",texture_style==9)
  target.set_shader_parameter("grass_luminance_flatten",Library.ITEMS.get(Library.key_for(texture_style),{}).get("flatten",false))
  target.set_shader_parameter("grass_luminance_gain",load("res://world_maps/assets/uniform_grass/luminance_gain.res"))
 combat_grass.material.set_shader_parameter("texture_style",3 if texture_style>=3 else texture_style)
 material.set_shader_parameter("grass_pbr_enabled",texture_style>=3)
 if texture_style>=3:
  for map in ["normal","roughness","height","ao"]:
   var path=grass_texture_folder()+map+(".res" if texture_style in [8,9,10] else ".png")
   if Library.key_for(texture_style)=="" and not style_textures.has(path):style_textures[path]=load(path)
   material.set_shader_parameter("grass_"+map+"_map",Library.get_map(Library.key_for(texture_style),map) if Library.key_for(texture_style)!="" else style_textures[path])
 if texture_style>=3:trails.grass_height=material.get_shader_parameter("grass_height_map").get_image()
 if texture_style==0 or texture_style>=3:
  var grass_path=(grass_texture_folder()+"albedo.png") if texture_style>=3 else "res://world_maps/assets/combat_grass/grass-short-v1.png"
  var base_map=Library.get_map(Library.key_for(texture_style),"albedo") if Library.key_for(texture_style)!="" else load(grass_path)
  material.set_shader_parameter("combat_grass_texture",base_map)
  if texture_style==9:
   var image=load(grass_path).get_image();var mean=Vector3.ZERO;var count=0
   for y in range(8,image.get_height(),16):
    for x in range(8,image.get_width(),16):
     var color=image.get_pixel(x,y).srgb_to_linear();mean+=Vector3(color.r,color.g,color.b);count+=1
   mean/=float(count)
   for target in [material,combat_grass.material]:target.set_shader_parameter("grass_color_mean",mean)
  if texture_style>=3:combat_grass.material.set_shader_parameter("style_grass_texture",base_map)
  material.set_shader_parameter("combat_soil_texture",load("res://world_maps/assets/combat_grass/dirt-path-v1.png"))
  streams.sync_bank_textures()
  return
 var prefix="painted" if texture_style==1 else "cel"
 for kind in ["grass","soil","rock"]:
  var key=prefix+"_"+kind
  if not style_textures.has(key):style_textures[key]=load("res://world_maps/assets/style_trials/"+key+".png")
  material.set_shader_parameter("style_rock_texture" if kind=="rock" else "combat_"+kind+"_texture",style_textures[key])
 combat_grass.material.set_shader_parameter("style_grass_texture",style_textures[prefix+"_grass"])
 streams.sync_bank_textures()

func bake_for_combat(play:bool):
 if baking:return
 if not streams.draft.is_empty() or not trails.draft.is_empty():
  status.text="Finish or cancel the current path before baking.";return
 baking=true;status.text="Baking map for combat...";set_tool(0)
 await get_tree().process_frame
 var result=preload("res://world_maps/bake.gd").build(self)
 baking=false
 if result.has("error"):status.text=result.error;return
 status.text=("Reused existing bake. " if result.cached else "Baked map. ")+"Ready for combat."
 if play:test_combat_requested.emit(result)
