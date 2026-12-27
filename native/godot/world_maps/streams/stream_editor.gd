extends Node3D
var editor
var recipe={}
var draft=[]
var draft_redo=[]
var preview:MeshInstance3D
var bed:MeshInstance3D
var water:MeshInstance3D
var floor_material:ShaderMaterial
var thread:Thread
var job
var revision=0
var busy=false
var pending=false
var desired={}
var commit=false
var channel:ImageTexture
var height_texture:ImageTexture
var water_height_texture:ImageTexture
var rock_channel_texture:ImageTexture
var lowered_rocks={}
var ripple_events=[]
var ripple_emitted=0
var bounds=Vector4(0,0,1,1)
var data=PackedFloat32Array()
var heights=PackedFloat32Array()
var size=0
var triangles=0
func _ready():
 preview=MeshInstance3D.new();preview.name="StreamPathPreview";add_child(preview)
 bed=MeshInstance3D.new();bed.name="StreamBed";add_child(bed)
 water=MeshInstance3D.new();water.name="StreamWater";water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(water)
func add_point(c:Vector2i):
 if draft.size()>=64:editor.status.text="Maximum 64 stream points.";return
 var p=editor.gen.center(c)
 if not draft.is_empty() and Vector2(p.x,p.z).distance_to(Vector2(draft[-1].x,draft[-1].y))<.1:return
 cancel_pending_placement()
 draft_redo.clear()
 draft.append({"x":p.x,"y":p.z});draw_preview()
 editor.status.text="Stream: %d points. Click downstream; Finish places it."%draft.size()
func draw_preview():
 if draft.is_empty():preview.mesh=null;return
 var m=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_LINES)
 var last=Vector3.ZERO
 for i in draft.size():
  var p=Vector3(draft[i].x,0,draft[i].y);var c=editor.gen.from_world(p)
  p.y=(editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.)+.06
  for axis in [Vector3(.15,0,0),Vector3(0,0,.15)]:m.surface_add_vertex(p-axis);m.surface_add_vertex(p+axis)
  if i>0:m.surface_add_vertex(last);m.surface_add_vertex(p)
  last=p
 m.surface_end();preview.mesh=m
 var mat=StandardMaterial3D.new();mat.albedo_color=Color(.1,.65,1.);mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.no_depth_test=true;preview.material_override=mat
func finish():
 if draft.size()<2:editor.status.text="Place at least two stream points.";return
 request({"points":draft.duplicate(true),"settings":{"enabled":true,"width":editor.stream_width.value,"depth":editor.stream_depth.value,"level":-.16,"speed":.25,"ripple":.3}},true)
func apply_settings():
 if recipe.is_empty():editor.status.text="Place a stream first, or use Finish for the current draft.";return
 var next=recipe.duplicate(true)
 next.settings.width=editor.stream_width.value;next.settings.depth=editor.stream_depth.value
 request(next,true)
func cancel_pending_placement():
 if not commit:return
 revision+=1;pending=false;commit=false;desired=recipe.duplicate(true)
 if job:job.cancel()
 busy=thread!=null
func undo_point():
 cancel_pending_placement()
 if draft.is_empty():editor.status.text="No stream points to undo. Esc exits placement.";return
 draft_redo.append(draft.pop_back());draw_preview()
 editor.status.text="Stream: %d points. Redo restores the point; Esc exits."%draft.size()
func redo_point():
 if draft_redo.is_empty():return
 cancel_pending_placement();draft.append(draft_redo.pop_back());draw_preview()
 editor.status.text="Stream: %d points."%draft.size()
func discard_draft():
 cancel_pending_placement();draft.clear();draft_redo.clear();draw_preview()
func cancel_draft():
 discard_draft();editor.set_tool(0);editor.status.text="Stream placement cancelled. Select mode."

func clear_stream():
 discard_draft();editor.snapshot();recipe={};request({});editor.combat_grass.rebuild(editor);editor.status.text="Stream removed."
func request(value:Dictionary,record_undo=false):
 revision+=1;desired=value.duplicate(true);commit=record_undo
 if job:job.cancel()
 pending=not desired.is_empty();busy=pending or thread!=null
 if desired.is_empty():disable()
 elif editor.status:editor.status.text="Building stream in background..."
func terrain_changed():
 disable()
 # Regenerate against the new ground; ignore results from earlier terrain revisions.
 request(desired if busy else recipe,commit if busy else false)
func restore_rock_feet():
 for key in lowered_rocks:
  if editor.chunks.has(key) and editor.chunks[key].mesh==lowered_rocks[key].lowered:editor.chunks[key].mesh=lowered_rocks[key].original
 lowered_rocks.clear()
func disable():
 restore_rock_feet();ripple_events.clear()
 bed.mesh=null;water.mesh=null;triangles=0;data.clear();size=0
 bind_materials(false)
func bind_materials(enabled=true):
 if editor.material:
  editor.material.set_shader_parameter("stream_enabled",enabled)
  editor.material.set_shader_parameter("stream_channel",channel)
  editor.material.set_shader_parameter("stream_heights",height_texture)
  editor.material.set_shader_parameter("stream_water_heights",water_height_texture)
  editor.material.set_shader_parameter("stream_bounds",bounds)
  editor.material.set_shader_parameter("stream_rock_channel",rock_channel_texture)
  editor.material.set_shader_parameter("stream_water_level",recipe.get("settings",{}).get("level",-.16))
 if floor_material:floor_material.set_shader_parameter("board_size",Vector2(editor.map_width,editor.map_length))
 var masks=[floor_material]
 if editor.grid:masks.append(editor.grid.material_override)
 for mat in masks:
  if mat:
   mat.set_shader_parameter("stream_enabled",enabled)
   mat.set_shader_parameter("stream_channel",channel)
   mat.set_shader_parameter("stream_bounds",bounds)
func grass_bank(p:Vector3)->Vector2:
 if size==0:return Vector2.ZERO
 var uv=Vector2((p.x-bounds.x)/bounds.z,(p.z-bounds.y)/bounds.w)
 if uv.x<=0 or uv.x>=1 or uv.y<=0 or uv.y>=1:return Vector2.ZERO
 var fx=uv.x*size-.5;var fy=uv.y*size-.5;var x=floori(fx);var y=floori(fy)
 var state=Vector2.ZERO;var base=0.
 for oy in 2:
  for ox in 2:
   var weight=(1.-(fx-x) if ox==0 else fx-x)*(1.-(fy-y) if oy==0 else fy-y)
   var k=clampi(y+oy,0,size-1)*size+clampi(x+ox,0,size-1)
   state+=Vector2(data[k*4],data[k*4+1])*weight;base+=heights[k]*weight
 if absf(p.y-base)>.3:return Vector2.ZERO
 return state
func bank_mud_coverage(p:Vector3)->float:
 var state=grass_bank(p)/.4921259843
 var wear=maxf(smoothstep(0.,.14,state.x),smoothstep(0.,.02,state.y))
 if state.y>0. or wear<=.001 or wear>=.999:return wear
 var uv=editor.gen.grass_uv(editor.gen.from_world(p),p)/1.5
 var hg=editor.trails.sample_grass_height(uv) if editor.texture_style>=3 else .5
 var noise=sin(p.x*5.1+sin(p.z*3.7))*sin(p.z*4.3+sin(p.x*2.9))*.75+sin(p.x*19.3+p.z*13.1)*sin(p.z*17.7-p.x*11.9)*.25
 var band=4.*wear*(1.-wear)
 var score=2.*(wear-.5)+((.5-hg)*2.8+noise*.65)*band
 return smoothstep(-.04,.04,score)
func excludes_grass(p:Vector3)->bool:
 var state=grass_bank(p)
 # Full-density grass on vegetation patches, including right beside muddy soil.
 # This is material-shaped exclusion, never a probabilistic density fade.
 return state.y>.0005 or bank_mud_coverage(p)>.5
func _process(_delta):
 update_ripples(_delta)
 if thread and not thread.is_alive():
  var result=thread.wait_to_finish();thread=null;job=null
  if result.get("revision",-1)==revision and not result.get("cancelled",false):
   if result.has("error"):
    editor.status.text=result.error;desired=recipe.duplicate(true);commit=false
   else:apply_result(result)
  busy=pending
 if pending and thread==null and editor.pending.is_empty() and not editor.build_requested:
  pending=false;busy=true
  job=preload("res://world_maps/streams/stream_job.gd").new();job.revision=revision;job.recipe=desired.duplicate(true)
  for key in editor.chunks:
   var mesh=editor.chunks[key].mesh
   if lowered_rocks.has(key) and mesh==lowered_rocks[key].lowered:mesh=lowered_rocks[key].original
   job.rock_meshes[key]=mesh
  job.cells=editor.gen.cells.duplicate(true);job.map_width=editor.map_width;job.map_length=editor.map_length
  var runtime=preload("res://world_maps/streams/runtime_tools.gd").prepare()
  job.node_path=runtime.node;job.bake_path=runtime.bake
  job.output_path=OS.get_user_data_dir()+"/stream-bake-"+str(OS.get_process_id())+"-"+str(revision)
  thread=Thread.new()
  if thread.start(job.run)!=OK:
   thread=null;job=null;busy=false;editor.status.text="Could not start stream worker."
func apply_result(result:Dictionary):
 var was_placement=commit
 if commit:editor.snapshot()
 recipe=result.recipe.duplicate(true);desired=recipe.duplicate(true);commit=false
 size=result.size;bounds=result.bounds;data=result.data;heights=result.heights
 rock_channel_texture=ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RGBAF,result.rock_channel.to_byte_array()))
 channel=ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RGBAF,data.to_byte_array()))
 water_height_texture=ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RF,result.water_heights.to_byte_array()))
 restore_rock_feet()
 for key in result.lowered:
  if editor.chunks.has(key):
   lowered_rocks[key]={"original":editor.chunks[key].mesh,"lowered":result.lowered[key]}
   editor.chunks[key].mesh=result.lowered[key]
 print("STREAM_ROCK_FEET vertices=",result.lowered_vertices)
 height_texture=ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RF,heights.to_byte_array()))
 bed.mesh=result.mesh;water.mesh=result.mesh;triangles=result.triangles*2+result.get("skirt_triangles",0)
 var soil=load("res://world_maps/assets/combat_grass/dirt-path-v1.png")
 var dry=ShaderMaterial.new();dry.shader=load("res://world_maps/streams/bed.gdshader")
 dry.set_shader_parameter("soil",soil);dry.set_shader_parameter("grass",load("res://world_maps/assets/combat_grass/grass-short-v1.png"));dry.set_shader_parameter("channel",channel);dry.set_shader_parameter("stream_bounds",bounds)
 bed.material_override=dry
 var wet=ShaderMaterial.new();wet.shader=load("res://world_maps/streams/water.gdshader")
 wet.set_shader_parameter("channel",channel);wet.set_shader_parameter("base_heights",water_height_texture);wet.set_shader_parameter("stream_bounds",bounds)
 wet.set_shader_parameter("shore_map",ImageTexture.create_from_image(Image.create_from_data(size,size,false,Image.FORMAT_RF,result.shore)))
 var empty=Image.create(1,1,false,Image.FORMAT_RF);empty.fill(Color.WHITE)
 wet.set_shader_parameter("contact_map",ImageTexture.create_from_image(empty));wet.set_shader_parameter("soil",soil)
 wet.set_shader_parameter("water_level",recipe.settings.level);wet.set_shader_parameter("flow_speed",recipe.settings.speed);wet.set_shader_parameter("fringe_strength",recipe.settings.ripple)
 water.material_override=wet
 ripple_events.clear();sync_bank_textures()
 # Water vertices rise from the bed in the shader; extend culling bounds accordingly.
 water.extra_cull_margin=1.5
 bind_materials();draft.clear();draft_redo.clear();draw_preview()
 if was_placement:editor.set_tool(0)
 editor.combat_grass.rebuild(editor)
 editor.status.text="Stream placed. Select mode; Undo removes this placement."
func sync_bank_textures():
 if bed.material_override==null or editor.material==null:return
 for param in ["grass_specular","grass_pbr_enabled","grass_normal_map","grass_roughness_map","grass_height_map","grass_ao_map","grass_normal_strength","grass_ao_strength","grass_height_world","grass_roughness_floor","grass_luminance_flatten","grass_luminance_gain","grass_stochastic","grass_rotated","grass_color_mean","grass_micro_amount","grass_micro_ratio","grass_micro_feet","grass_macro_amount","grass_macro_feet"]:
  bed.material_override.set_shader_parameter(param,editor.material.get_shader_parameter(param))
 for spec in editor.ground_settings.SPECS:
  if spec[0].begins_with("grass_"):bed.material_override.set_shader_parameter(spec[0],editor.material.get_shader_parameter(spec[0]))
 for layer in ["dry","worn"]:
  for kind in ["albedo","normal","roughness","height","ao"]:
   var key="grass_"+layer+"_"+kind;bed.material_override.set_shader_parameter(key,editor.material.get_shader_parameter(key))
 var soil=editor.material.get_shader_parameter("combat_soil_texture")
 bed.material_override.set_shader_parameter("terrain_base_feet",editor.material.get_shader_parameter("terrain_base_feet"))
 bed.material_override.set_shader_parameter("grass",editor.material.get_shader_parameter("combat_grass_texture"))
 bed.material_override.set_shader_parameter("soil",soil)
 bed.material_override.set_shader_parameter("filter_grid",editor.material.get_shader_parameter("filter_grid"))
 bed.material_override.set_shader_parameter("grass_specular",editor.material.get_shader_parameter("grass_specular"))
 if water.material_override:water.material_override.set_shader_parameter("soil",soil)
 editor.texture_paint.bind()
 editor.stack.bind()
 editor.trails.bind()
func ripple_at(p:Vector3):
 if size==0 or water.material_override==null:return
 var uv=Vector2((p.x-bounds.x)/bounds.z,(p.z-bounds.y)/bounds.w)
 if uv.x<=0 or uv.y<=0 or uv.x>=1 or uv.y>=1:return
 var k=int(uv.y*size)*size+int(uv.x*size)
 if data[k*4+1]<.01:return
 if ripple_events.size()>=24:ripple_events.pop_front()
 ripple_events.append({"p":Vector2(p.x,p.z),"age":0.,"amplitude":1.})
 ripple_emitted+=1
func update_ripples(delta:float):
 if water.material_override==null or water.mesh==null:return
 for event in ripple_events:event.age+=delta
 ripple_events=ripple_events.filter(func(event):return event.age<1.65)
 var pulses=PackedVector4Array();pulses.resize(24)
 var sizes=PackedFloat32Array();sizes.resize(24)
 for i in ripple_events.size():
  var event=ripple_events[i];pulses[i]=Vector4(event.p.x,event.p.y,event.age,event.amplitude);sizes[i]=1.
 water.material_override.set_shader_parameter("impulses",pulses)
 water.material_override.set_shader_parameter("impulse_sizes",sizes)
 water.material_override.set_shader_parameter("impulse_count",ripple_events.size())
func export_into(root:Node3D):
 for source in [bed,water]:
  if source.mesh==null:continue
  var copy=MeshInstance3D.new();copy.name=source.name;copy.mesh=source.mesh;copy.extra_cull_margin=source.extra_cull_margin;copy.cast_shadow=source.cast_shadow
  var mat=source.material_override.duplicate(true);mat.shader=source.material_override.shader.duplicate();mat.shader.resource_path=""
  for name in ["water_foam","water_impulses","water_depth"]:mat.shader.code=mat.shader.code.replace('#include "res://world_maps/streams/'+name+'.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/streams/"+name+".gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "res://world_maps/grass_pbr.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/grass_pbr.gdshaderinc"))
  mat.shader.code=mat.shader.code.replace('#include "res://world_maps/trails/trail_material.gdshaderinc"',FileAccess.get_file_as_string("res://world_maps/trails/trail_material.gdshaderinc"))
  copy.material_override=mat;root.add_child(copy);copy.owner=root
func _exit_tree():
 if job:job.cancel()
 if thread:thread.wait_to_finish();thread=null
