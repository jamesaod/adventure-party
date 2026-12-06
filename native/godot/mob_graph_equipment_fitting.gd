extends PanelContainer
var editor:Control
var fields:VBoxContainer
var frame:TextureRect
var playback:HBoxContainer
var clip:OptionButton
var items:Dictionary={}
var preview_parent:Node
var timeline_parent:Node
var owner_id:=""
var active:=false
var reference_button:Button
var reference_root:Node3D
var reference_target:Node3D
var reference_data:Dictionary={}
var reference_mode:=0
var reference_key:=""
var reference_generation:=0
func _ready():
 position=Vector2(100,110);custom_minimum_size=Vector2(850,560);size=Vector2(minf(940,get_viewport_rect().size.x-30),minf(620,get_viewport_rect().size.y-120))
 theme=editor.animation_library.theme.duplicate();theme.default_font_size=11
 var style:=StyleBoxFlat.new();style.bg_color=Color("10283f");style.border_color=Color("bfa66b");style.set_border_width_all(2);style.set_content_margin_all(6);add_theme_stylebox_override("panel",style)
 var body:=VBoxContainer.new();add_child(body)
 var header:=HBoxContainer.new();body.add_child(header)
 var title:=Label.new();title.text="Equipment Fitting";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.mouse_filter=Control.MOUSE_FILTER_STOP;header.add_child(title)
 title.gui_input.connect(func(event):if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:position+=event.relative)
 editor.button(header,"Save MOB",editor.save_project);editor.button(header,"Close",close)
 var equipment:=GridContainer.new();equipment.columns=4;body.add_child(equipment)
 for slot in ["main","off","shield","back"]:
  var caption=editor.label(equipment,{"main":"Main hand","off":"Off hand","shield":"Shield","back":"Back"}[slot]);caption.autowrap_mode=TextServer.AUTOWRAP_OFF
  var pick:=OptionButton.new();pick.fit_to_longest_item=false;pick.custom_minimum_size.x=290;pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL;equipment.add_child(pick);items[slot]=pick
  pick.item_selected.connect(func(i):change_item(slot,str(pick.get_item_metadata(i))))
 var split:=HSplitContainer.new();split.size_flags_vertical=Control.SIZE_EXPAND_FILL;split.split_offset=320;body.add_child(split)
 var scroll:=ScrollContainer.new();scroll.custom_minimum_size.x=300;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;split.add_child(scroll)
 fields=VBoxContainer.new();fields.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(fields)
 var right:=VBoxContainer.new();right.size_flags_horizontal=Control.SIZE_EXPAND_FILL;split.add_child(right)
 clip=OptionButton.new();clip.fit_to_longest_item=false;right.add_child(clip);clip.item_selected.connect(func(i):editor.play_clip(int(clip.get_item_metadata(i))))
 reference_button=editor.button(right,"Show Reference Item: Equipped",cycle_reference)
 frame=TextureRect.new();frame.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;frame.stretch_mode=TextureRect.STRETCH_SCALE;frame.custom_minimum_size=Vector2(460,350);frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL;frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;right.add_child(frame);frame.gui_input.connect(preview_input)
 playback=HBoxContainer.new();right.add_child(playback)
 editor.button(playback,"Play / pause",func():editor.playing=not editor.playing)
 editor.button(playback,"Restart",func():editor.clock=0;editor.playing=true)
 editor.button(playback,"Frame",editor.frame_actor)
 editor.button(playback,"Rebuild preview",func():await editor.build_preview();editor.editing_tools.show_fit(editor.editing_tools.fit_slot))
 preview_parent=editor.preview.get_parent();timeline_parent=editor.timeline.get_parent()
 hide()
func refresh():
 for slot in items:
  var pick:OptionButton=items[slot];pick.clear()
  for row in editor.options_for(["equipment",slot]):
   pick.add_item(str(row[1]));pick.set_item_metadata(pick.item_count-1,row[0])
   if row[0]==editor.document.equipment.get(slot,"none"):pick.select(pick.item_count-1)
 clip.clear()
 for i in editor.document.clips.size():
  clip.add_item(editor.document.clips[i].name);clip.set_item_metadata(i,i)
  if editor.action=="clip__"+str(i):clip.select(i)
func open(slot:String="main"):
 if editor.document.is_empty() or not is_instance_valid(editor.actor):editor.status.text="Open a MOB first.";return
 if editor.client.busy:return
 owner_id=editor.mob_id;show();move_to_front()
 if not active:
  editor.preview.reparent(frame);editor.timeline.reparent(playback.get_parent());active=true
 frame.texture=editor.preview.get_texture();editor.preview.msaa_3d=Viewport.MSAA_4X
 editor.preview.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 refresh();editor.editing_tools.show_fit(slot);editor.frame_actor()
func change_item(slot:String,item:String):
 if editor.client.busy:return
 await editor.equip(slot,item)
 if not visible:return
 refresh();editor.editing_tools.show_fit(slot)
func close():
 clear_reference()
 if active:
  editor.preview.reparent(preview_parent);editor.timeline.reparent(timeline_parent);active=false
 editor.editing_tools.fit_enabled=false;editor.editing_tools.fit_drag={};editor.editing_tools.update_axes();hide()
func preview_input(event:InputEvent):
 var mapped=event.duplicate()
 if event is InputEventMouse:
  var ratio:=Vector2(editor.preview.size)/frame.size
  mapped.position=event.position*ratio
  if event is InputEventMouseMotion:mapped.relative=event.relative*ratio
 editor.preview_input(mapped)
func _process(_delta:float):
 if visible and active:
  var desired:=Vector2i((frame.size*2).ceil())
  if editor.preview.size!=desired:editor.preview.size=desired
 if visible and owner_id!=editor.mob_id:close()
 if visible:update_reference()

func clear_reference():
 reference_generation+=1
 if is_instance_valid(reference_target):reference_target.show()
 if is_instance_valid(reference_root):reference_root.queue_free()
 reference_root=null;reference_target=null;reference_data={};reference_mode=0;reference_key=""
 if is_instance_valid(reference_button):reference_button.text="Show Reference Item: Equipped"
func current_reference_key()->String:
 if not is_instance_valid(editor.actor):return ""
 var slot:String=editor.editing_tools.fit_slot
 return str(editor.actor.get_instance_id())+":"+slot+":"+str(editor.document.equipment.get(slot,""))
func cycle_reference():
 if editor.client.busy:return
 if reference_key!=current_reference_key():clear_reference()
 var next:=(reference_mode+1)%3
 if next!=0 and not is_instance_valid(reference_root):
  var key:=current_reference_key();var generation:=reference_generation;var slot:String=editor.editing_tools.fit_slot
  var op:Dictionary=editor.payload("reference-prop");op.slot=slot
  var result:Dictionary=await editor.request(op)
  if not visible or generation!=reference_generation or key!=current_reference_key() or not result.has("file"):return
  var scene=preload("res://workshop_assets.gd").load_scene(result.file,result.sha256)
  if scene==null:return
  reference_root=scene.instantiate();editor.world.add_child(reference_root);reference_data=result;reference_key=key
  # Kevin's source props have no materials; give their original geometry a readable neutral surface.
  var material:=StandardMaterial3D.new();material.albedo_color=Color(.72,.82,.88);material.roughness=.8
  for mesh in reference_root.find_children("*","MeshInstance3D",true,false):mesh.material_override=material
  preload("res://workshop_lighting.gd").apply(reference_root)
  reference_target=editor.actor.equipment[slot].root
 reference_mode=next
 reference_button.text="Show Reference Item: "+["Equipped",str(reference_data.get("name","Reference")),"Both overlapping"][reference_mode]
 update_reference()
func update_reference():
 if not is_instance_valid(reference_root):return
 if reference_key!=current_reference_key():clear_reference();return
 var bone:int=editor.actor.skeleton.find_bone(reference_data.bone)
 if bone<0:clear_reference();return
 var pose:Transform3D=editor.actor.skeleton.global_transform*editor.actor.skeleton.get_bone_global_pose(bone)*preload("res://actor.gd").matrix_from_array(reference_data.matrix)
 # Source GLB is already in metres; skeletal import scale must not shrink it again.
 pose.basis=pose.basis.orthonormalized().scaled(Vector3.ONE*preload("res://render_scale.gd").AUTHORED_TO_WORLD)
 reference_root.global_transform=pose
 reference_root.visible=reference_mode!=0;reference_target.visible=reference_mode!=1
