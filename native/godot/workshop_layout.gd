extends "res://workshop_controller.gd"
# Original Workshop layout; controller owns persistence and native previews.
const STAGES=["Model & animations","Equipment Fitting","Stats, abilities & behavior","Inventory and Loadout","Spells & Magic","Review & export"]
var stage:=0
var stage_buttons:Array[Button]=[]
var left_panel:VBoxContainer
var right_panel:VBoxContainer
var center_panel:VBoxContainer
var gallery:VBoxContainer
var gallery_strip:HBoxContainer
var model_gallery:ScrollContainer
var gallery_selection:Label
var name_input:LineEdit
var progress:Label
var next_button:Button
var back_button:Button
var timing:VBoxContainer
var view_tools:HFlowContainer
var selected_model:=""
var controls:Dictionary={}
var field_groups:Dictionary={}
var report:Dictionary={}
var expanded:Dictionary={}
var clip_search:=""
var clip_rows:VBoxContainer
var selected_clip_id:=""
var animated_idle:=true
var animation_filters:Dictionary={"source":"tailored","sort":"name","sex":"","category":"","attackType":""}
var animation_library:Dictionary={"kevin":[],"shared":[],"errors":[]}
var loading_animation:=false
var assignment_slots:Dictionary={}
var visible_clips:Array=[]
var animation_count:Label
var animation_total:=0
var filtered_picker:OptionButton
var page_scroll:ScrollContainer
var page_body:VBoxContainer
var sequence_panel:VBoxContainer
var sequence_recipe:Dictionary={}
var sequence_owner:=""
var report_label:Label
var hp_summary:Label
var report_elapsed:=0.0
var last_report:=""
var live_actor_id:=0
var built_hand:Dictionary={}
var live_hand_key:=""
var hand_deltas:Array=[]
var appearance_key:=""
var hand_client:Node
var hand_restore:Dictionary={}
var reference_undo:Dictionary={}
var bow_undo:Dictionary={}
var columns:BoxContainer
var column_stack:VBoxContainer
var responsive_mode:=-1
var review_labels:Array=[]
var resume_saved:=true
var published_source:=false
var fit_enabled:=true
var fit_mode:="move"
var fit_space:="local"
var fit_snap:=false
var fit_drag:Dictionary={}
var previous_content_size:=Vector2i.ZERO
var flail_panel:VBoxContainer
var flail_rows:VBoxContainer
var flail_preview_originals:Array=[]
var flail_preview_state:=""
var closing_hand_preview:=false
var quiver_view:Node3D
var quiver_state:=""
var pickup_marker:=true
var palm_marker:=true
var quiver_client:Node
var quiver_pending_key:=""
var quiver_idle:=0.0
var grip_marker:MeshInstance3D

func _process(delta:float):
 if not flail_preview_originals.is_empty() and flail_preview_state!=JSON.stringify([document,fits,range_fields]):clear_flail_preview()
 if is_instance_valid(actor) and live_actor_id==actor.get_instance_id():
  for bone in hand_restore:actor.skeleton.set_bone_pose_rotation(bone,hand_restore[bone])
 hand_restore.clear()
 super._process(delta)
 if is_instance_valid(actor) and not document.is_empty():
  if live_actor_id!=actor.get_instance_id():
   live_actor_id=actor.get_instance_id();built_hand=document.equipment.get("primaryHandPose",{}).duplicate(true);live_hand_key="";appearance_key="";hand_deltas=[]
  var pose:Dictionary=document.equipment.get("primaryHandPose",{})
  var hand_key:=JSON.stringify(pose)
  if live_hand_key!=hand_key and not hand_client.busy and not closing_hand_preview:
   update_live_hand(hand_key,pose.duplicate(true))
  if not hand_deltas.is_empty():
   actor.sample()
   for correction in hand_deltas:
    var q:Array=correction.q;var bone:int=correction.index
    hand_restore[bone]=actor.skeleton.get_bone_pose_rotation(bone)
    actor.skeleton.set_bone_pose_rotation(bone,actor.skeleton.get_bone_pose_rotation(bone)*Quaternion(q[0],q[1],q[2],q[3]))
   actor.skeleton.force_update_all_bone_transforms()
   for mount in actor.equipment.values():mount.root.transform=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit
  var tone_key:=JSON.stringify(document.modelAppearance)
  if tone_key!=appearance_key:appearance_key=tone_key;preload("res://workshop_appearance.gd").apply(actor.model,document.modelAppearance)
 if is_instance_valid(actor):preload("res://workshop_lighting.gd").apply(actor.model)
 update_responsive()
 update_grip_marker()
 if is_instance_valid(quiver_view):
  quiver_view.visible=is_instance_valid(actor) and quiver_view.owner_actor==actor
  if quiver_view.visible:
   quiver_view.settings=fits.back.arrows
   quiver_view.sample(float(range_fields.start)+clock*float(range_fields.speed),stage==1 and pickup_marker,stage==1 and palm_marker)
 if is_instance_valid(quiver_view) and quiver_view.visible and not closing_hand_preview:
  var next_key:=JSON.stringify([fits,document.equipment,range_fields,selected_clip_id])
  if next_key!=quiver_pending_key:quiver_pending_key=next_key;quiver_idle=0
  else:quiver_idle+=delta
  if quiver_state!=next_key and quiver_idle>0.2 and fit_drag.is_empty() and not quiver_client.busy and not client.busy:refresh_quiver(false)
 report_elapsed+=delta
 if report_elapsed<0.2 or document.is_empty():return
 report_elapsed=0
 var state:=JSON.stringify(document)
 if state==last_report:return
 last_report=state
 var result=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"report","draft":document})))
 if result is Dictionary:
  report.review=result.review
  if stage==5:
   for i in mini(review_labels.size(),result.review.size()):
    if is_instance_valid(review_labels[i]):review_labels[i].text=("✓ " if result.review[i].ok else "— ")+result.review[i].label
  var count:=0
  for check in result.review:
   if check.ok:count+=1
  progress.text=str(count)+" / "+str(result.review.size())+" checks ready"
  if is_instance_valid(report_label):report_label.text=result.text
 if is_instance_valid(hp_summary):hp_summary.text=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"hp","draft":document}))).summary

func update_live_hand(key:String,pose:Dictionary):
 live_hand_key=key
 var target=actor
 var bones:Array=[]
 for bone in target.skeleton.get_bone_count():bones.append({"name":target.skeleton.get_bone_name(bone),"parent":target.skeleton.get_bone_parent(bone)})
 var response:Dictionary=await hand_client.request({"op":"hand-deltas","bones":bones,"before":built_hand,"after":pose})
 if not is_instance_valid(target) or target!=actor:return
 if response.get("ok",false):
  hand_deltas=response.result
  target.sample()
 else:message(response.get("error","Hand preview failed"))

func _exit_tree():
 get_window().content_scale_size=previous_content_size
 # The existing-MOB picker is temporarily detached outside the Model stage.
 if is_instance_valid(list) and list.get_parent()==null:list.free()

func _ready():
 previous_content_size=get_window().content_scale_size;get_window().content_scale_size=Vector2i.ZERO
 theme=Theme.new();theme.default_font=SystemFont.new();theme.default_font_size=14
 for type in ["Label","Button","CheckBox","LineEdit"]:theme.set_color("font_color",type,Color("f0deb0"))
 for type in ["Button","OptionButton","LineEdit","TextEdit","PanelContainer"]:
  var style:=StyleBoxFlat.new();style.bg_color=Color("10253d");style.border_color=Color("706a51");style.set_border_width_all(1);style.set_corner_radius_all(4);style.content_margin_left=8;style.content_margin_right=8;style.content_margin_top=6;style.content_margin_bottom=6
  theme.set_stylebox("panel" if type=="PanelContainer" else "normal",type,style)
  if type in ["Button","OptionButton"]:
   var active=style.duplicate();active.bg_color=Color("d7b66b");theme.set_stylebox("pressed",type,active);theme.set_color("font_pressed_color",type,Color("10253d"))
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 client=preload("res://workshop_client.gd").new();add_child(client)
 hand_client=preload("res://workshop_client.gd").new();add_child(hand_client)
 quiver_client=preload("res://workshop_client.gd").new();add_child(quiver_client)
 field_groups=JSON.parse_string(FileAccess.get_file_as_string("res://workshop_fields.json"))
 var paper:=Image.new();paper.load_png_from_buffer(FileAccess.get_file_as_bytes("res://workshop-blue-paper-v1.png.bin"))
 var background:=TextureRect.new();background.texture=ImageTexture.create_from_image(paper);background.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;background.modulate=Color(0.8,0.85,0.95);background.mouse_filter=Control.MOUSE_FILTER_IGNORE;background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
 page_scroll=ScrollContainer.new();page_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);page_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;add_child(page_scroll)
 var margin:=MarginContainer.new();margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL;page_scroll.add_child(margin)
 for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,12)
 var box:=VBoxContainer.new();page_body=box;box.add_theme_constant_override("separation",10);margin.add_child(box)
 var header:=HFlowContainer.new();box.add_child(header)
 var branding:=VBoxContainer.new();branding.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(branding)
 label(branding,"ELEMENTAL PLANE ENGINE · ADVENTURE PARTY");heading(branding,"MOB Workshop",30)
 var name_box:=VBoxContainer.new();header.add_child(name_box);label(name_box,"MOB name")
 name_input=LineEdit.new();name_input.text="New MOB";name_input.max_length=160;name_input.custom_minimum_size.x=240;name_box.add_child(name_input)
 name_input.text_changed.connect(func(v):if not document.is_empty():document.name=v;dirty=true)
 add_button(header,"Character Creator",func():open_original_tool("character-creator.html"))
 add_button(header,"Synty Creator",func():open_original_tool("synty-workshop.html"))
 add_button(header,"Return to title",leave)
 toolbar=HFlowContainer.new();box.add_child(toolbar)
 for i in STAGES.size():
  var b:=add_button(toolbar,"%02d  %s"%[i+1,STAGES[i]],func():show_stage(i));b.toggle_mode=true;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.clip_text=true;b.tooltip_text="";stage_buttons.append(b)
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(status)
 gallery=VBoxContainer.new();box.add_child(gallery)
 var gallery_header:=HBoxContainer.new();gallery.add_child(gallery_header);heading(gallery_header,"Model library")
 gallery_header.get_child(0).custom_minimum_size.x=180
 var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;gallery_header.add_child(spacer)
 add_button(gallery_header,"←",func():model_gallery.page(-1));add_button(gallery_header,"→",func():model_gallery.page(1))
 label(gallery,"Drag sideways to browse · Front view, source pose, fitted to frame")
 model_gallery=preload("res://workshop_gallery.gd").new();gallery.add_child(model_gallery);gallery_strip=model_gallery.strip
 var gallery_footer:=HBoxContainer.new();gallery.add_child(gallery_footer);gallery_selection=Label.new();gallery_selection.text="Select a model, then load it.";gallery_selection.size_flags_horizontal=Control.SIZE_EXPAND_FILL;gallery_selection.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;gallery_footer.add_child(gallery_selection)
 add_button(gallery_footer,"Load selected model",load_library_model)
 model_gallery.selected.connect(func(id):selected_model=id;gallery_selection.text=model_gallery.cards[id].label+" selected. Use Load selected model to open it.")
 column_stack=VBoxContainer.new();box.add_child(column_stack)
 columns=BoxContainer.new();columns.size_flags_vertical=Control.SIZE_EXPAND_FILL;column_stack.add_child(columns)
 left_panel=sidebar(columns,"left");center_panel=VBoxContainer.new();center_panel.name="center";center_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;center_panel.size_flags_stretch_ratio=2.8;columns.add_child(center_panel)
 right_panel=sidebar(columns,"right")
 heading(center_panel,"Model preview");label(center_panel,"Uniform sun · combat noon")
 var frame:=SubViewportContainer.new();frame.stretch=true;frame.custom_minimum_size=Vector2(400,340);frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;center_panel.add_child(frame)
 viewport=SubViewport.new();viewport.size=Vector2i(650,500);viewport.own_world_3d=true;frame.add_child(viewport)
 world=Node3D.new();viewport.add_child(world);world.add_child(preload("res://workshop_lighting.gd").environment(Color("29343b")))
 var floor:=MeshInstance3D.new();floor.mesh=PlaneMesh.new();floor.mesh.size=Vector2(12,12);var mat:=StandardMaterial3D.new();mat.albedo_color=Color("29343b");mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;floor.material_override=mat;world.add_child(floor)
 create_preview_grid()
 create_fit_axes();camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;world.add_child(camera);update_camera();frame.gui_input.connect(view_input)
 view_tools=HFlowContainer.new();center_panel.add_child(view_tools)
 var playback:=VBoxContainer.new();center_panel.add_child(playback)
 var row:=HBoxContainer.new();playback.add_child(row);add_button(row,"Play / Pause",func():playing=not playing);add_button(row,"Restart",func():scrub(0);timeline.value=0)
 timeline=preload("res://workshop_timeline.gd").new();playback.add_child(timeline);timeline.value_changed.connect(scrub);timeline.model_edited.connect(timeline_edited)
 timeline.interaction_started.connect(func():playing=false)
 timing=section(playback,"Exact timing values",false)
 sequence_panel=section(playback,"Bow attack sequence — Notch → Shoot",false)
 flail_panel=section(playback,"Flail animations — physics bakes",false)
 label(flail_panel,"Bakes every assigned animation slot and variation with the fitted flail. Bakes are saved with this draft. Combat prepares its own bakes.")
 add_button(flail_panel,"Auto-generate flail animations",func():refresh_flail(true))
 add_button(flail_panel,"Open flail simulator lab",func():open_original_tool("flail-test.html"))
 add_button(flail_panel,"Use lab settings",use_flail_lab_settings)
 add_button(flail_panel,"Refresh bake status",func():refresh_flail(false))
 flail_rows=VBoxContainer.new();flail_panel.add_child(flail_rows)
 flail_panel.visibility_changed.connect(func():if flail_panel.is_visible_in_tree() and not document.is_empty() and not client.busy:refresh_flail(false))
 var footer:=HBoxContainer.new();box.add_child(footer);progress=Label.new();progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(progress)
 add_button(footer,"Save draft",func():perform("save"));add_button(footer,"Restore draft",restore_draft);add_button(footer,"Import Workshop ZIP",func():choose_file("import",["*.zip ; Workshop project"]))
 back_button=add_button(footer,"Back",func():show_stage(stage-1));next_button=add_button(footer,"Next: Equipment Fitting →",func():show_stage(stage+1))
 edit_id=LineEdit.new();edit_id.visible=false;add_child(edit_id);replace=CheckBox.new();replace.visible=false;add_child(replace)
 list=OptionButton.new();list.fit_to_longest_item=false
 modal=ConfirmationDialog.new();modal.dialog_text="Discard unsaved changes?";add_child(modal);modal.confirmed.connect(discard_and_close)
 blocker=ColorRect.new();blocker.color=Color(0,0,0,0.18);blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);blocker.mouse_filter=Control.MOUSE_FILTER_STOP;blocker.visible=false;add_child(blocker)
 await refresh_library();rebuild_tabs()
 var library_result:Dictionary=await service_request({"op":"animation-catalog"})
 if not library_result.is_empty():animation_library=library_result;rebuild_tabs()
 if not animation_library.errors.is_empty():message("Some animation libraries could not load: "+"; ".join(animation_library.errors))

func sidebar(parent:Node,id:String)->VBoxContainer:
 var panel:=PanelContainer.new();panel.name=id;panel.custom_minimum_size=Vector2(260,460);panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(panel)
 var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;panel.add_child(scroll)
 var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",9);scroll.add_child(body);return body
func add_button(parent:Node,title:String,callback:Callable)->Button:
 var button:=Button.new();button.text=title;button.size_flags_vertical=Control.SIZE_SHRINK_CENTER;button.custom_minimum_size.y=30
 if parent is VBoxContainer and ((is_instance_valid(left_panel) and (parent==left_panel or left_panel.is_ancestor_of(parent))) or (is_instance_valid(right_panel) and (parent==right_panel or right_panel.is_ancestor_of(parent)))):button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 parent.add_child(button);button.pressed.connect(callback);return button
func heading(parent:Node,text:String,font_size:int=22):
 var h:=Label.new();h.text=text;h.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;var f:=SystemFont.new();f.font_names=PackedStringArray(["Georgia"]);h.add_theme_font_override("font",f);h.add_theme_font_size_override("font_size",font_size);h.add_theme_color_override("font_color",Color("e3c57e"));parent.add_child(h)
func section(parent:Node,title:String,open:bool=true)->VBoxContainer:
 var outer:=VBoxContainer.new();parent.add_child(outer);var b:=Button.new();b.text=title;b.toggle_mode=true;b.button_pressed=expanded.get(title,open);b.alignment=HORIZONTAL_ALIGNMENT_LEFT;outer.add_child(b)
 var body:=VBoxContainer.new();body.add_theme_constant_override("separation",7);outer.add_child(body);body.visible=b.button_pressed;b.toggled.connect(func(v):body.visible=v;expanded[title]=v);return body
func clear(parent:Node):
 for c in parent.get_children():parent.remove_child(c);c.queue_free()
func busy(value:bool):
 if is_instance_valid(blocker):blocker.visible=value
 if value:get_viewport().gui_release_focus()
func accept(result:Dictionary):
 if result.has("pack"):published_source=result.get("published",false)
 report={"review":result.get("review",[]),"issues":result.get("issues",[]),"limitations":result.get("limitations",[])}
 super.accept(result)
 for i in list.item_count:
  if list.get_item_metadata(i)==mob_id:list.select(i)
 var count:=0
 for check in report.review:
  if check.ok:count+=1
 progress.text=str(count)+" / "+str(report.review.size())+" checks ready"
func show_stage(index:int):
 stage=clampi(index,0,5)
 if not document.is_empty():document.step=stage
 rebuild_tabs()
func rebuild_tabs():
 if not is_instance_valid(left_panel):return
 controls.clear()
 last_report=""
 assignment_slots.clear()
 if is_instance_valid(list) and list.get_parent():list.get_parent().remove_child(list)
 clear(left_panel);clear(right_panel);clear(timing);clear(view_tools);clear(sequence_panel)
 for i in stage_buttons.size():stage_buttons[i].set_pressed_no_signal(i==stage)
 gallery.visible=stage==0;center_panel.visible=stage not in [3,4]
 back_button.disabled=stage==0;next_button.visible=stage<5
 if stage<5:next_button.text="Next: "+STAGES[stage+1]+" →"
 if not document.is_empty():
  name_input.set_block_signals(true);name_input.text=document.get("name","New MOB");name_input.set_block_signals(false)
 if stage==0:build_model()
 if document.is_empty():
  if stage!=0:label(left_panel,"Choose a model or open an existing MOB to begin.")
  return
 build_view_tools();build_timing();build_sequence()
 match stage:
  0:build_assignments(right_panel,false)
  1:build_equipment()
  2:build_stats()
  3:build_inventory()
  4:build_spells()
  5:build_review()
func control(parent:Node,id:String,title:String,obj:Dictionary,key:String,type:Variant="text",lo:float=-100000,hi:float=100000,step_size:float=1,mark_dirty:bool=true)->Control:
 var box:=VBoxContainer.new();parent.add_child(box)
 if parent is HFlowContainer:box.custom_minimum_size.x=200 if type is String and type=="checkbox" else 110
 if type is Array or type!="checkbox":label(box,title)
 var input:Control
 if type is Array:
  var select:=OptionButton.new();select.fit_to_longest_item=false;input=select
  for entry in type:
   var value=entry[0] if entry is Array else entry;var text=entry[1] if entry is Array else entry
   select.add_item(str(text));select.set_item_metadata(select.item_count-1,value)
   if obj.get(key)==value:select.select(select.item_count-1)
  select.item_selected.connect(func(i):obj[key]=select.get_item_metadata(i);dirty=dirty or mark_dirty)
 elif type=="checkbox":
  var check:=CheckBox.new();input=check;check.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;check.text=title;check.button_pressed=bool(obj.get(key,false));check.toggled.connect(func(v):obj[key]=v;dirty=dirty or mark_dirty)
 elif type in ["number","optional-number"]:
  if type=="optional-number":
   var text:=LineEdit.new();input=text;text.text="" if obj.get(key)==null else str(obj[key]);text.placeholder_text="Optional";text.text_changed.connect(func(v):if v.strip_edges().is_empty() or v.is_valid_float():obj[key]=null if v.strip_edges().is_empty() else float(v);dirty=dirty or mark_dirty)
  else:
   var number:=SpinBox.new();input=number;number.min_value=lo;number.max_value=hi;number.step=step_size;number.value=float(obj.get(key,0));number.value_changed.connect(func(v):obj[key]=v;dirty=dirty or mark_dirty)
 elif type=="multiline":
  var text:=TextEdit.new();input=text;text.text=str(obj.get(key,""));text.custom_minimum_size.y=100;text.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;text.text_changed.connect(func():obj[key]=text.text;dirty=dirty or mark_dirty)
 else:
  var text:=LineEdit.new();input=text;text.text=str(obj.get(key,""));text.text_changed.connect(func(v):obj[key]=v;dirty=dirty or mark_dirty)
 input.name=id;input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_child(input);controls[id]=input;return input
func catalog_options(items:Array,empty:bool=false)->Array:
 var result:Array=[["","None"]] if empty else []
 for item in items:result.append([item.id,item.get("label",item.get("name",item.id))])
 return result
func build_model():
 heading(left_panel,"Open existing MOB");left_panel.add_child(list)
 var row:=HBoxContainer.new();left_panel.add_child(row);add_button(row,"Open for editing",open_selected);add_button(row,"Refresh list",refresh_library)
 var resume:=CheckBox.new();resume.text="Resume saved local edits";resume.button_pressed=resume_saved;left_panel.add_child(resume);resume.toggled.connect(func(v):resume_saved=v)
 label(left_panel,"Uncheck to open the published game version. Saved local edits are retained until you explicitly save.")
 model_gallery.populate(catalogs.get("models",[]))
 if document.is_empty():return
 var identity:=section(left_panel,"Identity & morale")
 var races:Array=[]
 for race in catalogs.races:races.append([race.id,race.label])
 var race_control=control(identity,"raceId","Race",document,"raceId",races)
 race_control.item_selected.connect(func(i):
  document.moraleOverride=null;var r=catalogs.races[i];document.stats.morale=r.morale
  if r.id!="unspecified":document.stats.species=r.label
  rebuild_tabs())
 control(identity,"gender","Gender",document,"gender",catalogs.genders)
 var override:=CheckBox.new();override.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;override.text="Override racial morale for this MOB";override.button_pressed=document.get("moraleOverride")!=null;identity.add_child(override)
 var morale=control(identity,"morale","Morale (2–20)",document.stats,"morale","number",2,20)
 morale.editable=override.button_pressed;override.toggled.connect(func(v):document.moraleOverride=morale.value if v else null;morale.editable=v;dirty=true)
 morale.value_changed.connect(func(v):if override.button_pressed:document.moraleOverride=v)
 var imports:=section(left_panel,"New model / import",false)
 add_button(imports,"Load selected model",load_library_model);add_button(imports,"Load model file",func():choose_file("model",["*.glb, *.fbx ; GLB or FBX model"]))
 var appearance:=section(left_panel,"Model appearance")
 label(appearance,"Adjusts the model’s surfaces; attached equipment keeps its own colors.")
 for key in ["hue","contrast","brightness"]:
  var slider:=HSlider.new();slider.min_value=-180 if key=="hue" else 0;slider.max_value=180 if key=="hue" else 200;slider.step=1;slider.value=float(document.modelAppearance[key])*(1 if key=="hue" else 100)
  var output:=Label.new();output.text=key.capitalize()+": "+str(int(slider.value))+("°" if key=="hue" else "%");appearance.add_child(output);appearance.add_child(slider)
  slider.value_changed.connect(func(v):document.modelAppearance[key]=v/(1 if key=="hue" else 100);output.text=key.capitalize()+": "+str(int(v))+("°" if key=="hue" else "%");dirty=true)
 add_button(appearance,"Reset appearance",func():document.modelAppearance={"hue":0,"contrast":1,"brightness":1};dirty=true;rebuild_tabs())
 heading(left_panel,"Animation library")
 add_button(left_panel,"Import animations",func():choose_file("animation",["*.glb,*.fbx,*.json ; Animation source"]))
 add_button(left_panel,"Load shared animations",load_shared_animations)
 var filter_options:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"filters"})))
 for spec in [["source","Animation source",[["tailored","Tailored Animations"],["","All existing animations"],["loaded","On this MOB"],["kevin","Kevin library"],["shared","Shared library"]]],["sort","Sort by",[["name","Name A–Z"],["duration","Duration"]]],["sex","Animation variant",[["","Male & Female / All"],["M","Male"],["F","Female"],["unspecified","Unspecified / shared"]]],["category","Animation category",[["","All categories"]]+filter_options.categories],["attackType","Attack Type",[["","All attack types"]]+filter_options.attacks]]:
  var filter=control(left_panel,"animation_"+spec[0],spec[1],animation_filters,spec[0],spec[2],-100000,100000,1,false);filter.item_selected.connect(func(_i):filter_clips())
 var search:=LineEdit.new();search.placeholder_text="Search animations…";search.text=clip_search;left_panel.add_child(search)
 clip_picker=OptionButton.new();clip_picker.visible=false;left_panel.add_child(clip_picker)
 for clip in document.clips:clip_picker.add_item(clip.name)
 filtered_picker=OptionButton.new();filtered_picker.fit_to_longest_item=false;left_panel.add_child(filtered_picker)
 filtered_picker.item_selected.connect(func(i):browse_animation(filtered_picker.get_item_metadata(i)))
 search.text_changed.connect(func(v):clip_search=v;filter_clips())
 clip_rows=VBoxContainer.new();left_panel.add_child(clip_rows);filter_clips()
 animation_count=Label.new();left_panel.add_child(animation_count);animation_count.text=str(visible_clips.size())+" of "+str(animation_total)+" animations"
 var navigation:=HBoxContainer.new();left_panel.add_child(navigation)
 add_button(navigation,"← Previous",func():cycle_clip(-1));add_button(navigation,"Next →",func():cycle_clip(1))
func filter_clips():
 if not is_instance_valid(clip_rows):return
 for child in clip_rows.get_children():
  if not child is Button:clip_rows.remove_child(child);child.queue_free()
 var old_rows:Array=clip_rows.get_children()
 var row_index:=0
 var request:Dictionary=animation_filters.duplicate();request.op="browser-state";request.clips=document.clips;request.query=clip_search;request.library=animation_library
 if request.source=="tailored":request.sort="name";animation_filters.sort="name";controls.animation_sort.select(0)
 var state:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify(request)))
 visible_clips=state.clips;animation_total=state.total;animation_filters.category=state.category
 var categories:OptionButton=controls.animation_category;categories.clear()
 for category in state.categories:
  categories.add_item(category[1]);categories.set_item_metadata(categories.item_count-1,category[0])
  if category[0]==state.category:categories.select(categories.item_count-1)
 filtered_picker.clear()
 var selected_visible:=false
 for clip in visible_clips:
  var i:int=clip.index
  filtered_picker.add_item(clip.name);filtered_picker.set_item_metadata(filtered_picker.item_count-1,clip.id)
  if clip.id==selected_clip_id:filtered_picker.select(filtered_picker.item_count-1);selected_visible=true
  var duration_text:String="%.2f s"%float(clip.duration) if clip.get("duration")!=null else "preview to load"
  var clip_button:Button
  if row_index<old_rows.size() and old_rows[row_index] is Button:clip_button=old_rows[row_index]
  else:
   clip_button=preload("res://workshop_clip_button.gd").new();clip_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;clip_button.alignment=HORIZONTAL_ALIGNMENT_LEFT;clip_rows.add_child(clip_button);clip_button.pressed.connect(func():browse_animation(clip_button.clip_id))
  clip_button.text=clip.name+" · "+duration_text;clip_button.clip_id=clip.id;clip_button.loaded=i>=0
  row_index+=1
 for j in range(row_index,old_rows.size()):clip_rows.remove_child(old_rows[j]);old_rows[j].queue_free()
 if not selected_visible:filtered_picker.select(-1)
 filtered_picker.disabled=visible_clips.is_empty()
 if visible_clips.is_empty():label(clip_rows,"No matching animations. Try another category or search." if animation_total>0 else "Load a model or import animations to begin.")
 if not selected_clip_id.is_empty() and not selected_visible:label(clip_rows,"The selected clip is outside the current filters.")
 if controls.has("animation_sort"):controls.animation_sort.disabled=animation_filters.source=="tailored"
 if is_instance_valid(animation_count):animation_count.text=str(visible_clips.size())+" of "+str(animation_total)+" animations"
func cycle_clip(offset:int):
 if visible_clips.is_empty():return
 var current:=-1
 for i in visible_clips.size():
  if visible_clips[i].id==selected_clip_id:current=i
 browse_animation(visible_clips[posmod(current+offset,visible_clips.size())].id)
func browse_animation(id:String):
 if loading_animation:return
 var source:="";var key:="";var index:=-1
 for i in document.clips.size():
  var clip:Dictionary=document.clips[i]
  if clip.id!=id:continue
  index=i
  if clip.get("sourceLibrary")=="kevin":
   for entry in animation_library.kevin:
    if entry.sourceKey==clip.get("sourceKey") and clip.get("kevinRetargetVersion")!=entry.get("retargetVersion",3 if entry.has("referenceBowTiming") else 2):source="kevin";key=entry.sourceKey
 if index<0:
  for clip in visible_clips:
   if clip.id==id:source=clip.get("librarySource","");key=clip.get("libraryKey","")
 if source.is_empty():
  if index>=0:clip_picker.select(index);select_clip(index);preview_range()
  return
 await load_library_animations(source,[key],true)
func load_shared_animations():
 if loading_animation:return
 var keys:Array=[]
 for entry in animation_library.shared:keys.append(entry.file)
 if keys.is_empty():message("Shared animation library is unavailable.");return
 await load_library_animations("shared",keys,false)
func load_library_animations(source:String,keys:Array,select_imported:bool):
 loading_animation=true;message("Adapting animations onto this MOB…")
 var result:Dictionary=await service_request({"op":"library-animation","id":mob_id,"revision":revision,"draft":document,"fits":fits,"source":source,"keys":keys,"incrementalPreview":select_imported and is_instance_valid(actor) and actor.flails.is_empty(),"previewHandPose":actor.definition.get("sourceEquipment",{}).get("primaryHandPose",{}) if is_instance_valid(actor) else {}})
 if not result.is_empty():
  var imported_id:String=result.selectedClipId
  if select_imported and is_instance_valid(actor):
   document.clips=result.pack.draft.clips;revision=result.revision;dirty=false
   clip_picker.clear()
   for clip in document.clips:clip_picker.add_item(clip.name)
  else:accept(result)
  var installed:=false
  if result.get("previewClip") is Dictionary and is_instance_valid(actor):installed=await preload("res://workshop_clip_install.gd").install(actor,result.previewClip,document,get_tree())
  if not installed:await perform("preview")
  else:message("Animation ready.")
  if select_imported:
   for i in document.clips.size():
    if document.clips[i].id==imported_id:clip_picker.select(i);select_clip(i);preview_range();filter_clips();break
  else:message("Shared animation library loaded. Select a clip to preview, then assign it to an action.")
 loading_animation=false
func build_view_tools():
 add_button(view_tools,"Front",func():orbit=0;elevation=0;update_camera());add_button(view_tools,"Side",func():orbit=PI/2;elevation=0;update_camera())
 add_button(view_tools,"Fit view",func():camera_focus=null;zoom=maxf(1.0,float(document.height)*0.4921259843*2.4);update_camera())
 control(view_tools,"modelUpAxis","Model up axis",document,"modelUpAxis",["Y","Z","X","-Y","-Z","-X"])
 var inches:float=float(document.height)/0.0254;var dims:Dictionary={"feet":floor(inches/12),"inches":fmod(inches,12)}
 var feet=control(view_tools,"heightFeet","Height (feet)",dims,"feet","number",0,49)
 var inch=control(view_tools,"heightInches","Inches",dims,"inches","number",0,11.99,0.1)
 feet.value_changed.connect(func(_v):document.height=(dims.feet*12+dims.inches)*0.0254)
 inch.value_changed.connect(func(_v):document.height=(dims.feet*12+dims.inches)*0.0254)
 control(view_tools,"ground","Ground alignment reviewed",document.checks,"ground","checkbox")
 add_button(view_tools,"Update preview",func():perform("preview"))
func build_timing():
 if range_fields.is_empty():range_fields={"start":0.0,"end":1.0,"speed":1.0,"loop":true,"mode":"animation","bow_markers":false,"draw":0.0,"release":1.0}
 var row:=HFlowContainer.new();timing.add_child(row)
 for item in [["start","Start (s)",0,10000,0.01],["end","End (s)",0,10000,0.01],["speed","Speed",0.1,4,0.1],["draw","String attaches at (clip seconds)",0,10000,0.01],["release","Arrow release (clip seconds)",0,10000,0.01]]:
  var input=control(row,item[0],item[1],range_fields,item[0],"number",item[2],item[3],item[4],false)
  input.value_changed.connect(func(_v):numeric_timing_changed(item[0]))
 control(row,"loop","Loop preview",range_fields,"loop","checkbox");control(row,"bowMarkers","Bow string timing",range_fields,"bow_markers","checkbox")
 add_button(row,"Attach string here",func():range_fields.draw=range_fields.start+clock*range_fields.speed;numeric_timing_changed("draw");refresh_range_controls());add_button(row,"Set release here",func():range_fields.release=range_fields.start+clock*range_fields.speed;numeric_timing_changed("release");refresh_range_controls())
 add_button(row,"Preview range",preview_range)
 add_button(row,"Apply to Bow assignment",func():assign_selected("bow"))
func numeric_timing_changed(key:String):
 playing=false
 refresh_timeline()
 if timeline.model.segments.is_empty():return
 if key in ["start","end","draw","release"]:
  var id:String="clip:"+key if key in ["start","end"] else key
  if not timeline.handle(id).is_empty():timeline.edit(id,float(range_fields[key]),true)
 else:preview_range();refresh_timeline()

func select_clip(index:int):
 if index<0 or index>=document.clips.size():return
 selected_clip_id=document.clips[index].id
 if is_instance_valid(filtered_picker):
  filtered_picker.select(-1)
  for row in filtered_picker.item_count:
   if filtered_picker.get_item_metadata(row)==selected_clip_id:filtered_picker.select(row);break
 if document.clips[index].has("bowSequence"):
  sequence_recipe=document.clips[index].bowSequence.duplicate(true);sequence_owner=selected_clip_id
 super.select_clip(index)
 var assignment=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"contextual-assignment","draft":document,"id":selected_clip_id})))
 if not assignment is Dictionary:assignment={}
 range_fields.start=assignment.get("start",0.0);range_fields.end=assignment.get("end",document.clips[index].duration);range_fields.speed=assignment.get("speed",1.0);range_fields.loop=assignment.get("loop",true);range_fields.mode=assignment.get("mode","animation")
 range_fields.bow_markers=assignment.has("bowTiming");range_fields.draw=assignment.get("bowTiming",{}).get("draw",range_fields.start);range_fields.release=assignment.get("bowTiming",{}).get("release",range_fields.end)
 refresh_range_controls()
func load_assignment():
 super.load_assignment()
 if not is_instance_valid(variants) or variants.selected<0:return
 var key:String=action_picker.get_item_metadata(action_picker.selected)
 var rows:Array=document.assignments.get(key,[])
 if variants.selected>=rows.size():return
 selected_clip_id=rows[variants.selected].clipId
 refresh_range_controls()

func preview_assignment(key:String,index:int):
 choose_action(key)
 variants.select(index)
 load_assignment()
 preview_range()

func preview_range():
 clear_flail_preview()
 var selected_index:=selected_clip_index()
 if not is_instance_valid(actor) or selected_index<0:return
 var key:String="clip__"+str(selected_index)
 if not actor.definition.assignments.has(key):message("Update preview to include the imported clip.");return
 actor.definition=actor.definition.duplicate()
 actor.definition.assignments=actor.definition.assignments.duplicate()
 var a:Dictionary=actor.definition.assignments[key].duplicate(true)
 actor.definition.assignments[key]=a
 a.start=range_fields.start;a.end=range_fields.end;a.speed=range_fields.speed;a.loop=range_fields.loop;a.mode=range_fields.mode
 if range_fields.bow_markers:a.bowTiming={"draw":range_fields.draw,"release":range_fields.release}
 else:a.erase("bowTiming")
 actor.player.stop();actor.skeleton.reset_bone_poses()
 play_action(key)
 playing=range_fields.get("mode","animation")!="pose"
 refresh_quiver(false)
func assign_selected(key:String):
 if not is_instance_valid(clip_picker) or clip_picker.selected<0:return
 var index:int=clip_picker.selected;var values:Dictionary=range_fields.duplicate(true)
 choose_action(key);clip_picker.select(index);selected_clip_id=document.clips[index].id;range_fields=values
 if key=="idle" or key.ends_with("-idle"):
  range_fields.mode="animation" if animated_idle else "pose"
  range_fields.loop=animated_idle;range_fields.bow_markers=false
  if not animated_idle:range_fields.start=minf(document.clips[index].duration,range_fields.start+clock*range_fields.speed);range_fields.end=range_fields.start
 elif key=="death":range_fields.loop=false
 elif key=="bow" and not range_fields.bow_markers:
  range_fields.bow_markers=true;range_fields.draw=range_fields.start+(range_fields.end-range_fields.start)*0.25;range_fields.release=range_fields.start+(range_fields.end-range_fields.start)*0.65
 assign_range(key=="death");rebuild_tabs()
func refresh_range_controls():
 for key in range_fields:
  if controls.has(key) and controls[key] is SpinBox:controls[key].set_value_no_signal(float(range_fields[key]))
 refresh_timeline()
func refresh_timeline():
 if not is_instance_valid(timeline) or not timeline.has_method("set_model") or range_fields.is_empty():return
 var clip:Dictionary={}
 var index:=selected_clip_index()
 if index>=0:clip=document.clips[index]
 if clip.is_empty():timeline.set_model({"segments":[],"events":[]});return
 if clip.has("bowSequence"):
  var recipe:Dictionary=sequence_recipe if sequence_owner==clip.id else clip.bowSequence
  var segments:Array=[]
  for id in ["notch","shoot"]:
   var part:Dictionary=recipe[id];var source:Dictionary={}
   for c in document.clips:
    if c.id==part.clipId:source=c
   segments.append({"id":id,"label":source.get("name",id),"duration":source.get("duration",part.end),"start":part.start,"end":part.end,"speed":part.speed,"blendOut":recipe.blend if id=="notch" else 0})
  timeline.set_model({"segments":segments,"events":[{"id":"draw","label":"String attaches","segmentId":"notch","value":recipe.draw,"beforeBlend":true},{"id":"release","label":"Arrow release","segmentId":"shoot","value":recipe.release}]});return
 var events:Array=[]
 if range_fields.bow_markers:events=[{"id":"draw","label":"String attaches","segmentId":"clip","value":range_fields.draw,"before":"release"},{"id":"release","label":"Arrow release","segmentId":"clip","value":range_fields.release,"after":"draw"}]
 timeline.set_model({"segments":[{"id":"clip","label":clip.name,"duration":clip.duration,"start":range_fields.start,"end":range_fields.end,"speed":range_fields.speed}],"events":events,"frozen":range_fields.mode=="pose"})
func timeline_edited(model:Dictionary,_id:String,commit:bool):
 playing=false
 if model.segments.size()>1:
  for segment in model.segments:
   for key in ["start","end","speed"]:sequence_recipe[segment.id][key]=segment[key]
   if segment.id=="notch":sequence_recipe.blend=segment.blendOut
  for event in model.events:sequence_recipe[event.id]=event.value
  if commit:compose_sequence(false)
  return
 var segment:Dictionary=model.segments[0];range_fields.start=segment.start;range_fields.end=segment.end
 for event in model.events:range_fields[event.id]=event.value
 for key in ["start","end","draw","release"]:
  if controls.has(key):controls[key].set_value_no_signal(float(range_fields[key]))
 if commit:
  var time:float=timeline.value;preview_range();scrub(time);timeline.set_value_no_signal(time)
func build_sequence():
 var options:Array=[]
 for clip in document.clips:
  if not clip.has("bowSequence"):options.append([clip.id,clip.name])
 if options.is_empty():label(sequence_panel,"Import Notch and Shoot clips to build a bow sequence.");return
 if sequence_recipe.is_empty():
  sequence_recipe={"blend":0.08,"draw":0.625,"release":0.1}
  for part in ["notch","shoot"]:
   var chosen:Dictionary=document.clips[0]
   for clip in document.clips:
    if clip.name=="UAL2 Bow "+part.capitalize():chosen=clip
   sequence_recipe[part]={"clipId":chosen.id,"start":0,"end":chosen.duration,"speed":1}
 for part in ["notch","shoot"]:
  var row:=HFlowContainer.new();sequence_panel.add_child(row)
  var picker=control(row,"seq-"+part,part.capitalize()+" clip",sequence_recipe[part],"clipId",options,-100000,100000,1,false)
  picker.item_selected.connect(func(_i):
   for clip in document.clips:
    if clip.id==sequence_recipe[part].clipId:sequence_recipe[part].start=0;sequence_recipe[part].end=clip.duration;sequence_recipe[part].speed=1
   clear(sequence_panel);build_sequence())
  for key in ["start","end","speed"]:control(row,"seq-"+part+"-"+key,key.capitalize(),sequence_recipe[part],key,"number",0.1 if key=="speed" else 0,4 if key=="speed" else 10000,0.01,false)
 var timing_row:=HFlowContainer.new();sequence_panel.add_child(timing_row)
 for item in [["blend","Blend (s)"],["draw","String attaches (Notch s)"],["release","Arrow release (Shoot s)"]]:control(timing_row,"seq-"+item[0],item[1],sequence_recipe,item[0],"number",0,10000,0.01,false)
 add_button(timing_row,"Preview full sequence",func():compose_sequence(false));add_button(timing_row,"Apply sequence to Bow",func():compose_sequence(true))
func compose_sequence(apply:bool):
 if client.busy:return
 var time:float=timeline.value
 var result:=await service_request({"op":"bow-sequence","id":mob_id,"revision":revision,"draft":document,"fits":fits,"recipe":sequence_recipe,"apply":apply})
 if result.is_empty():return
 selected_clip_id=result.selectedClipId;sequence_owner=selected_clip_id;accept(result)
 await perform("preview")
 for i in document.clips.size():
  if document.clips[i].id==selected_clip_id:
   if is_instance_valid(clip_picker):clip_picker.select(i)
   select_clip(i);play_action("clip__"+str(i));scrub(time);timeline.value=time;return
func choose_action(key:String):
 for i in action_picker.item_count:
  if action_picker.get_item_metadata(i)==key:action_picker.select(i);select_assignment();return
func drop_clip(key:String,id:String):
 if client.busy or loading_animation:return
 for i in document.clips.size():
  if document.clips[i].id==id:
   # Original assign(slot,id) selects only when a different clip was dropped;
   # dropping the current clip must retain its edited trim and event markers.
   if selected_clip_id!=id:clip_picker.select(i);select_clip(i)
   assign_selected(key);return
func build_assignments(parent:Node,magic:bool):
 heading(parent,"Casting animations" if magic else "Animation assignments")
 if not magic:
  label(parent,"Death accepts multiple variants. Unassigned weapon Idle and Move use the base Idle and Move slots.")
  var help:=section(parent,"Animation fallback rules",false)
  label(help,"Unassigned attacks use 1H Swing. Weapon Idle and Move fall back to base Idle and Move. If 1H Swing is also missing, the model uses T-pose. Idle and Move require their own assignments.")
  var idle:=CheckBox.new();idle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;idle.text="Animated idle (base or weapon); uncheck to capture a frozen pose";idle.button_pressed=animated_idle;parent.add_child(idle);idle.toggled.connect(func(v):animated_idle=v)
 action_picker=OptionButton.new();action_picker.visible=false;parent.add_child(action_picker)
 variants=OptionButton.new();variants.visible=false;parent.add_child(variants)
 for slot in catalogs.slots:action_picker.add_item(slot[1]);action_picker.set_item_metadata(action_picker.item_count-1,slot[0])
 if magic:
  clip_picker=OptionButton.new();parent.add_child(clip_picker)
  for clip in document.clips:clip_picker.add_item(clip.name)
  clip_picker.item_selected.connect(select_clip)
 var groups:Dictionary={}
 for slot in catalogs.slots:
  var key:String=slot[0]
  if magic!=(key in ["cast","aim-fire-spell"]):continue
  var host:Node=parent
  if key not in ["idle","move","death","cast","aim-fire-spell"]:
   var group:String=str(slot[1]).split(" · ")[0]
   if not groups.has(group):groups[group]=section(parent,group,false)
   host=groups[group]
  var card:=preload("res://workshop_assignment_slot.gd").new();host.add_child(card);assignment_slots[key]=card;label(card,slot[1])
  card.valid_clip=func(id):return not client.busy and not loading_animation and document.clips.any(func(c):return c.id==id)
  card.clip_dropped.connect(func(id):drop_clip(key,id))
  var assignments:Array=document.assignments.get(key,[])
  if assignments.is_empty():label(card,"Missing animation — fallback applies")
  for j in assignments.size():
   var a:Dictionary=assignments[j];var title:=str(a.clipId)
   for clip in document.clips:
    if clip.id==a.clipId:title=clip.name
   add_button(card,title,func():preview_assignment(key,j))
  add_button(card,"Assign selected" if key!="death" else "Add death variation",func():assign_selected(key))
 if selected_clip_id.is_empty():select_assignment()
 else:
  for i in document.clips.size():
   if document.clips[i].id==selected_clip_id:clip_picker.select(i)
func build_equipment():
 heading(left_panel,"Equipment fitting")
 for slot in ["main","off","shield","back"]:
  var choices:Array=catalogs.offWeapons if slot=="off" else catalogs.weapons if slot=="main" else catalogs.shields if slot=="shield" else catalogs.back
  var options:Array=[["none","None"]];options.append_array(catalog_options(choices))
  var pending_selection:Dictionary={"item":document.equipment.get(slot,"none")}
  var pick=control(left_panel,slot,{"main":"Main hand","off":"Off hand","shield":"Shield","back":"Back item"}[slot],pending_selection,"item",options,-100000,100000,1,false)
  pick.item_selected.connect(func(i):change_equipment(slot,pick.get_item_metadata(i)))
 label(left_panel,"Choose equipment here to refine its placement. Back items follow the chest through animations.")
 heading(right_panel,"Fit equipment")
 add_button(right_panel,"Reuse this hand fit",func():calibrate_hand("capture"));add_button(right_panel,"Reset reusable hand fit",func():calibrate_hand("reset"))
 var selection:Dictionary={"slot":fit_slot}
 var slot_control=control(right_panel,"gripSlot","Edit attachment",selection,"slot",[["main","Main hand"],["off","Off hand"],["shield","Shield"],["back","Back"],["quiverArrows","Quiver arrow bundle"]])
 slot_control.item_selected.connect(func(_i):fit_slot=selection.slot;rebuild_tabs())
 var handles:=CheckBox.new();handles.text="Show fitting handles";handles.button_pressed=fit_enabled;right_panel.add_child(handles);handles.toggled.connect(func(v):fit_enabled=v)
 var modes:=HBoxContainer.new();right_panel.add_child(modes)
 add_button(modes,"Move",func():fit_mode="move");add_button(modes,"Rotate",func():fit_mode="rotate")
 var space_state:Dictionary={"space":fit_space,"snap":fit_snap}
 var space=control(right_panel,"fitSpace","Coordinate space",space_state,"space",["local","world"],-100000,100000,1,false);space.item_selected.connect(func(_i):fit_space=space_state.space)
 var snap=control(right_panel,"fitSnap","Snap: 0.005 m / 5°",space_state,"snap","checkbox",-100000,100000,1,false);snap.toggled.connect(func(v):fit_snap=v)
 add_button(right_panel,"Close-up",focus_hand)
 add_button(right_panel,"Apply reference grip",apply_reference_grip)
 var undo_grip=add_button(right_panel,"Undo reference grip",undo_reference_grip);undo_grip.disabled=reference_undo.is_empty()
 add_button(right_panel,"Set up reference bow sequence",apply_reference_bow)
 var undo_bow=add_button(right_panel,"Undo reference bow setup",undo_reference_bow);undo_bow.disabled=bow_undo.is_empty()
 var current_fit:Variant=fits.get(fit_slot)
 if current_fit is Dictionary:
  var scale_input=control(right_panel,"grip-sizePercent","Scale %",current_fit,"sizePercent","number",25,250)
  scale_input.value_changed.connect(func(_v):apply_live_fit())
  for key in ["position","rotation"]:
   for axis in 3:
    var vector_value:Dictionary={"value":current_fit[key][axis]}
    var input=control(right_panel,"grip-"+key+str(axis),key+" "+["X","Y","Z"][axis],vector_value,"value","number",-20 if key=="position" else -180,20 if key=="position" else 180,0.005 if key=="position" else 1)
    input.value_changed.connect(func(v):nudge_fit(axis,v-float(current_fit[key][axis]),key=="rotation"))
 var back_fit:Variant=fits.get("back")
 if back_fit is Dictionary:
  if not back_fit.has("arrows"):back_fit.arrows={"widthPercent":40,"count":4,"spacingPercent":100,"position":[0,0,0],"rotation":[0,0,0]}
  heading(right_panel,"Quiver arrows",18)
  add_button(right_panel,"Move / rotate arrow bundle",func():fit_slot="quiverArrows";rebuild_tabs())
  control(right_panel,"quiverArrowWidth","Arrow width in quiver %",back_fit.arrows,"widthPercent","number",5,100)
  control(right_panel,"quiverArrowCount","Maximum visible arrows",back_fit.arrows,"count","number",0,30)
  control(right_panel,"quiverArrowSpacing","Bundle spacing %",back_fit.arrows,"spacingPercent","number",0,300,5)
  for key in ["position","rotation"]:
   for axis in 3:
    var value:Dictionary={"value":back_fit.arrows[key][axis]}
    var field=control(right_panel,"quiver-"+key+str(axis),"Bundle "+key+" "+["X","Y","Z"][axis],value,"value","number",-1 if key=="position" else -180,1 if key=="position" else 180,0.005 if key=="position" else 1)
    field.value_changed.connect(func(v):back_fit.arrows[key][axis]=v)
  var pickup_check:=CheckBox.new();pickup_check.text="Show arrow pickup point (cyan)";pickup_check.button_pressed=pickup_marker;right_panel.add_child(pickup_check);pickup_check.toggled.connect(func(v):pickup_marker=v)
  add_button(right_panel,"Go to pickup",func():refresh_quiver(true))
 var hand:=section(right_panel,"Advanced: finger and wrist refinement",false)
 if not document.equipment.has("primaryHandPose"):document.equipment.primaryHandPose={"wrist":[0.0,0.0,0.0],"curl":[0.0,0.0,0.0,0.0,0.0],"axis":"z","opposition":0.0}
 var pose:Dictionary=document.equipment.primaryHandPose
 var palm_check:=CheckBox.new();palm_check.text="Show grip contact marker";palm_check.button_pressed=palm_marker;hand.add_child(palm_check);palm_check.toggled.connect(func(v):palm_marker=v)
 var preset_state:Dictionary={"preset":"authored"}
 var presets:Dictionary={"authored":[0,0,0,0,0],"relaxed":[12,15,18,20,10],"shaft":[45,55,60,65,30],"tight":[65,75,80,85,45]}
 var preset=control(hand,"handPreset","Grasp preset",preset_state,"preset",[["authored","Authored animation"],["relaxed","Relaxed"],["shaft","Shaft grip"],["tight","Tight grip"]])
 preset.item_selected.connect(func(_i):
  pose.curl=presets[preset_state.preset].duplicate();pose.opposition=0
  if preset_state.preset=="authored":pose.wrist=[0,0,0]
  rebuild_tabs())
 control(hand,"handAxis","Finger bend axis",pose,"axis",["x","y","z"])
 for group in ["wrist","curl"]:
  for i in pose[group].size():
   var data:Dictionary={"value":pose[group][i]};var input=control(hand,group+str(i),("Wrist "+["X","Y","Z"][i]) if group=="wrist" else ["Index","Middle","Ring","Little","Thumb"][i]+" curl",data,"value","number",-90 if group=="wrist" else -110,90 if group=="wrist" else 110)
   input.value_changed.connect(func(v):pose[group][i]=v)
 control(hand,"opposition","Thumb opposition",pose,"opposition","number",-90,90)
 add_button(hand,"Reset hand pose",func():document.equipment.erase("primaryHandPose");dirty=true;rebuild_tabs())
 control(right_panel,"equipment","Equipment fit reviewed (optional)",document.checks,"equipment","checkbox")
func build_stats():
 heading(left_panel,"Template & statistics")
 control(left_panel,"templateType","Template type",document,"templateType",[["mob","MOB"],["character","Character"]])
 heading(left_panel,"Classes",18)
 for i in document.classes.size():
  var c:Dictionary=document.classes[i];control(left_panel,"class"+str(i),str(c.id).capitalize()+" level",c,"level","number",1,40)
  add_button(left_panel,"Remove",func():document.classes.remove_at(i);dirty=true;rebuild_tabs())
 var choice:Dictionary={"id":"fighter"};control(left_panel,"classChoice","Add class",choice,"id",catalogs.classes)
 add_button(left_panel,"Add class",func():add_class(choice.id))
 control(left_panel,"species","Species",document.stats,"species")
 heading(left_panel,"Hit points",18)
 build_hit_points(left_panel)
 heading(left_panel,"Other statistics",18)
 for item in [["ac","Base / manual armor class"],["thaco","THAC0"],["move","Movement"],["xp","XP"],["str","Strength"],["dex","Dexterity"],["con","Constitution"],["int","Intelligence"],["wis","Wisdom"],["cha","Charisma"]]:control(left_panel,item[0],item[1],document.stats,item[0],"number")
 heading(right_panel,"Creature definition");build_creature_fields(right_panel,false)
 build_records(right_panel,"Natural attack routine","attacks",[["name","Attack name"],["count","Attacks in this step","number"],["damageSM","Damage vs small / medium"],["damageL","Damage vs large"],["type","Damage type",["B","P","S","SP","BS","BP"]],["target","Target policy",["same","independent"]],["animation","Future animation slot",["claw","bite","tail","gore","slam","kick"]]],{"name":"Claw","count":1,"damageSM":"1d4","damageL":"1d4","type":"S","target":"same","animation":"claw"})
 build_records(right_panel,"Special traits","traits",[["kind","Trait kind",["regeneration","resistance","immunity","sense","custom"]],["name","Name / affected damage type"],["amount","Amount / range","number"],["delay","Delay in rounds","number"],["exceptions","Exceptions / conditions"],["description","Description"]],{"kind":"custom","name":"New trait","amount":0,"delay":0,"exceptions":"","description":""})
 heading(right_panel,"Calculated equipment & support status",18)
 add_button(right_panel,"Refresh calculated status",func():inspect_draft(""));add_button(right_panel,"Generate individual sample",func():inspect_draft("creature"))
 report_label=Label.new();report_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;right_panel.add_child(report_label)
 control(right_panel,"notes","Design notes",document.stats,"notes","multiline")
func build_hit_points(parent:Node):
 var combat:Dictionary=document.creature.combat
 var state:Dictionary=JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"hp","draft":document})))
 var group:=ButtonGroup.new()
 for mode in state.modes:
  var box:=VBoxContainer.new();parent.add_child(box)
  var radio:=CheckBox.new();radio.button_group=group;radio.text=mode[1];radio.button_pressed=combat.hpMode==mode[0];box.add_child(radio);controls["hpMode-"+mode[0]]=radio
  radio.toggled.connect(func(on):
   if not on:return
   combat.hpMode=mode[0]
   if mode[0]=="roll" and state.parts==null:combat.hitDice="1d8"
   dirty=true;rebuild_tabs())
  var fields:Array=[]
  if mode[0]=="fixed":fields.append(control(box,"hp","Hit points",document.stats,"hp","number",1,1000000))
  elif mode[0]=="range":
   for spec in [["hpRangeMin","Minimum HP",1,1000000],["hpRangeMax","Maximum HP",1,1000000],["hpRangeModifier","Range modifier",-99999,99999]]:fields.append(control(box,spec[0],spec[1],combat,spec[0],"number",spec[2],spec[3]))
  else:
   var parts:Dictionary=state.parts if state.parts is Dictionary else {"count":1,"sides":8,"bonus":0}
   for spec in [["count","hpDiceCount","Number of Hit Dice",1,100],["sides","hpDiceSides","Sides per die (normally 8)",2,1000],["bonus","hpDiceModifier","Hit Dice modifier",-99999,99999]]:
    var input=control(box,spec[1],spec[2],parts,spec[0],"number",spec[3],spec[4]);fields.append(input)
    input.value_changed.connect(func(_v):combat.hitDice="%dd%d%s%d"%[parts.count,parts.sides,"+" if parts.bonus>=0 else "",parts.bonus])
  for input in fields:input.editable=combat.hpMode==mode[0]
 control(parent,"lessThanOneHitDie","Less than 1 Hit Die (eligible for Sweep)",combat,"lessThanOneHitDie","checkbox")
 label(parent,"Only the selected HP mode is used. Random HP is generated once per individual, with a minimum of 1. The checkbox sets the Hit Dice classification independently of HP.")
 hp_summary=Label.new();hp_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;hp_summary.text=state.summary;parent.add_child(hp_summary)
func add_class(id:String):
 for c in document.classes:
  if c.id==id:return
 document.classes.append({"id":id,"level":1});dirty=true;rebuild_tabs()
func build_creature_fields(parent:Node,magic:bool):
 for title in field_groups:
  if magic!=(title in ["Magic defenses","Spellcasting AI"]):continue
  var body:=section(parent,title,magic)
  for spec in field_groups[title]:
   var parts:PackedStringArray=str(spec[0]).split(".");control(body,spec[0],spec[1],document.creature[parts[0]],parts[1],spec[2] if spec.size()>2 else "text")
func build_records(parent:Node,title:String,key:String,specs:Array,defaults:Dictionary):
 var host:=section(parent,title,title=="Spellcasting")
 for i in document.creature[key].size():
  var record:Dictionary=document.creature[key][i];var box:=VBoxContainer.new();host.add_child(box)
  for spec in specs:control(box,key+str(i)+spec[0],spec[1],record,spec[0],spec[2] if spec.size()>2 else "text")
  add_button(box,"Remove",func():document.creature[key].remove_at(i);dirty=true;rebuild_tabs())
 add_button(host,"Add "+title.to_lower(),func():document.creature[key].append(defaults.duplicate(true));dirty=true;rebuild_tabs())
func build_spells():
 heading(left_panel,"Spells & Magic")
 build_records(left_panel,"Spellcasting","spells",[["id","Spell",catalog_options(catalogs.spells)],["kind","Source",["learned","innate"]],["level","Caster level","number"],["uses","Uses per day (0 = at will)","number"],["notes","Preparation / conditions"]],{"id":"","kind":"learned","level":1,"uses":1,"notes":""})
 control(left_panel,"abilities","Abilities / spell IDs",document.stats,"abilities","multiline")
 heading(right_panel,"Magic settings");build_creature_fields(right_panel,true);build_assignments(right_panel,true)
func build_inventory():
 heading(left_panel,"Inventory and Loadout");heading(left_panel,"Weapon loadout probabilities",18)
 if not document.has("weaponLoadouts"):document.weaponLoadouts={"enabled":false,"options":[]}
 var table:Dictionary=document.weaponLoadouts
 var enabled=control(left_panel,"weaponLoadoutsEnabled","Use a probability table",table,"enabled","checkbox");enabled.toggled.connect(func(_v):rebuild_tabs())
 if table.enabled:
  for i in table.options.size():
   var row:Dictionary=table.options[i];var host:=section(left_panel,"Loadout "+str(i+1))
   control(host,"loadoutName"+str(i),"Loadout name",row,"label");control(host,"loadoutWeight"+str(i),"Chance (%)",row,"weight","number",0,100,0.1)
   inventory_rows(host,row.items,true)
   add_button(host,"Add item to loadout",func():row.items.append({"id":catalogs.items[0].id,"quantity":1,"location":"back"});dirty=true;rebuild_tabs())
   add_button(host,"Remove loadout",func():table.options.remove_at(i);dirty=true;rebuild_tabs())
  add_button(left_panel,"Add possible loadout",func():table.options.append({"label":"Loadout "+str(table.options.size()+1),"weight":0,"items":[]});dirty=true;rebuild_tabs())
 add_button(left_panel,"Roll a sample loadout",func():inspect_draft("loadout"));label(left_panel,"Enabled tables must total 100%. Samples do not change the MOB.")
 if report.get("sample")!=null:label(left_panel,JSON.stringify(report.sample,"  "))
 heading(left_panel,"Always carried",18)
 var item:Dictionary={"id":catalogs.items[0].id,"quantity":1};control(left_panel,"inventoryItem","Catalog item",item,"id",catalog_options(catalogs.items));control(left_panel,"inventoryCount","Count",item,"quantity","number",1,9999)
 add_button(left_panel,"Add to inventory",func():add_inventory(item.id,int(item.quantity)))
 for pair in [["armor","Armor"],["ammo","Ammunition"]]:
  var options:Array=[["","None"]]
  for entry in catalogs.items:
   if entry.get("category","")==pair[0] or (pair[0]=="ammo" and entry.get("category","")=="ammunition"):options.append([entry.id,entry.name])
  control(left_panel,pair[0],pair[1],document.equipment,pair[0],options)
 control(left_panel,"quantity","Quantity",document.equipment,"quantity","number",0,9999);control(left_panel,"inventory","Additional inventory / notes",document.equipment,"inventory","multiline")
 heading(right_panel,"Always-carried inventory");inventory_rows(right_panel,document.inventoryItems,false)
func inventory_rows(parent:Node,items:Array,editable:bool):
 for i in items.size():
  var item:Dictionary=items[i];var host:=VBoxContainer.new();parent.add_child(host)
  if editable:control(host,"item"+str(i),"Item",item,"id",catalog_options(catalogs.items))
  else:
   var title:String=item.id
   for entry in catalogs.items:
    if entry.id==item.id:title=entry.name
   label(host,title+" × "+str(item.quantity))
  if editable:control(host,"qty"+str(i),"Quantity",item,"quantity","number",1,9999)
  var location_state:Dictionary={"location":item.get("location","back")}
  var location=control(host,"location"+str(i),"Starting location",location_state,"location",[["off-hand","Left Hand"],["main-hand","Right Hand"],["back","On Back"],["inventory","In Inventory"]],-100000,100000,1,false)
  location.item_selected.connect(func(_selected):
   var allowed:bool=editable or JSON.parse_string(get_node("/root/WorkshopLogic").call("query",JSON.stringify({"op":"inventory-location","items":items,"index":i,"location":location_state.location})))
   if not allowed:
    message("That hand is already occupied. Move its current item first.");location_state.location=item.get("location","back")
    for option in location.item_count:
     if location.get_item_metadata(option)==location_state.location:location.select(option)
    return
   item.location=location_state.location;dirty=true)
  add_button(host,"Remove",func():items.remove_at(i);dirty=true;rebuild_tabs())
func build_review():
 heading(left_panel,"Readiness")
 review_labels.clear()
 for check in report.get("review",[]):
  label(left_panel,("✓ " if check.ok else "— ")+check.label);review_labels.append(left_panel.get_child(-1))
 add_button(left_panel,"Check readiness",func():inspect_draft(""));add_button(left_panel,"Export Workshop ZIP",func():choose_file("export",["*.zip ; Workshop project"],true))
 add_button(left_panel,"Use in combat",func():perform("activate"))
 heading(right_panel,"Native combat support")
 for issue in report.get("issues",[]):label(right_panel,"Blocked: "+str(issue))
 for limitation in report.get("limitations",[]):label(right_panel,str(limitation))
 heading(right_panel,"Project summary")
 label(right_panel,str(document.name)+"\n"+str(document.stats.species)+" · HP "+str(document.stats.hp)+" · AC "+str(document.stats.ac)+"\n"+str(document.clips.size())+" animation clips\n"+str(document.assignments.get("death",[]).size())+" death variations")
 for slot in ["main","off","shield","back"]:label(right_panel,slot.capitalize()+": "+str(document.equipment[slot]))
 label(right_panel,"Assignments store full animation tracks and trimmed playback ranges. No sprites are generated.")
func inspect_draft(sample:String):
 var result:=await service_request({"op":"inspect","draft":document,"sample":sample})
 if not result.is_empty():report=result;rebuild_tabs()
func restore_draft():
 if mob_id.is_empty():return
 var result:=await service_request({"op":"open","id":mob_id,"published":false})
 if not result.is_empty():accept(result);await perform("preview")
func load_library_model():
 if selected_model.is_empty():message("Select a model in the library first.");return
 if dirty:message("Save your draft before loading another model.");return
 var id:String=selected_model+"-"+str(Time.get_unix_time_from_system()).split(".")[0]
 var result:=await service_request({"op":"repository-model","id":id,"modelId":selected_model})
 if not result.is_empty():accept(result);await perform("preview")

func apply_reference_grip():
 var slot:=fit_slot
 if not fits.get(slot) is Dictionary:message("Select a supported hand weapon first.");return
 var result:=await service_request({"op":"reference-fit","id":mob_id,"revision":revision,"draft":document,"fits":fits,"slot":slot})
 if result.is_empty():return
 reference_undo={"model":mob_id,"slot":slot,"item":document.equipment[slot],"fit":fits[slot].duplicate(true)}
 fits[slot]=result.fit;document.checks.equipment=false;dirty=true
 nudge_fit(0,0,false);rebuild_tabs()
 message("Reference grip applied at 100% physical size. Save draft to retain it.")

func undo_reference_grip():
 if reference_undo.is_empty():return
 var old:=reference_undo
 if old.model!=mob_id or document.equipment[old.slot]!=old.item:message("Return to the same model and weapon before undoing this fit.");return
 fit_slot=old.slot;fits[old.slot]=old.fit;reference_undo={};dirty=true;nudge_fit(0,0,false);rebuild_tabs()
 message("Previous attachment fit restored.")

func apply_reference_bow():
 var clip:Dictionary={}
 for c in document.clips:
  if c.id==selected_clip_id:clip=c;break
 var timing_value:Dictionary=clip.get("referenceBowTiming",{})
 if timing_value.is_empty():
  for entry in animation_library.kevin:
   if entry.sourceKey==clip.get("sourceKey",""):timing_value=entry.get("referenceBowTiming",{});break
 if timing_value.is_empty():message("Select the current Bow Shoot Sequence from Kevin library (Male or Female).");return
 if document.equipment.main!="longbow-1":message("Equip 1.0 Longbow in Main hand first.");return
 var result:=await service_request({"op":"reference-fit","id":mob_id,"revision":revision,"draft":document,"fits":fits,"slot":"main"})
 if result.is_empty():return
 bow_undo={"model":mob_id,"item":document.equipment.main,"fit":fits.main.duplicate(true),"bow":document.assignments.get("bow",[]).duplicate(true),"back":document.equipment.back,"backFit":fits.get("back",{}).duplicate(true),"selected":selected_clip_id,"preview":range_fields.duplicate(true)}
 fits.main=result.fit
 if document.equipment.back=="none":
  document.equipment.back="auto"
  # The original back manager's auto defaults are resolved by the shared service.
  var switched:=await service_request({"op":"back-default"})
  if switched.is_empty():return
  fits.back=switched.fit
 clip.referenceBowTiming=timing_value.duplicate(true)
 document.assignments.bow=[{"clipId":clip.id,"start":0,"end":clip.duration,"speed":1,"mode":"animation","loop":false,"bowTiming":timing_value.duplicate(true)}]
 document.checks.equipment=false;dirty=true;fit_slot="main";nudge_fit(0,0,false);rebuild_tabs()
 await perform("preview")
 for i in document.clips.size():
  if document.clips[i].id==selected_clip_id:
   if is_instance_valid(clip_picker):clip_picker.select(i)
   select_clip(i);preview_range();break
 message("Reference bow fit and Bow assignment applied. Save draft to retain them.")

func undo_reference_bow():
 if bow_undo.is_empty():return
 var old:=bow_undo
 if old.model!=mob_id or document.equipment.main!=old.item:message("Return to the same model and bow before undoing.");return
 fits.main=old.fit;document.assignments.bow=old.bow;document.equipment.back=old.back;fits.back=old.backFit
 selected_clip_id=old.selected;range_fields=old.preview;bow_undo={};dirty=true;fit_slot="main";nudge_fit(0,0,false);rebuild_tabs()
 await perform("preview")
 message("Previous bow fit, assignment and back equipment restored.")

func update_responsive():
 if not is_instance_valid(columns):return
 var width:float=get_viewport().get_visible_rect().size.x
 var mode:=2 if width<=650 else 1 if width<=1100 else 0
 if mode==responsive_mode:return
 responsive_mode=mode
 var per_row:=2 if mode==2 else 3 if mode==1 else 6
 for button in stage_buttons:button.custom_minimum_size.x=maxf(130,(width-24-(per_row-1)*10)/per_row)
 var right=right_panel.get_parent().get_parent()
 var destination:Node=column_stack if mode==1 else columns
 if right.get_parent()!=destination:right.reparent(destination)
 columns.vertical=mode==2
 center_panel.get_child(2).custom_minimum_size.x=280 if mode==2 else 400

func create_preview_grid():
 # Original GridHelper: 10 metres, 20 divisions, distinct centre axes.
 var mesh:=ImmediateMesh.new()
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,material)
 for i in 21:
  var value:float=-5.0+i*0.5
  mesh.surface_set_color(Color("8396a0") if i==10 else Color("46535c"))
  mesh.surface_add_vertex(Vector3(-5,0.002,value));mesh.surface_add_vertex(Vector3(5,0.002,value))
  mesh.surface_add_vertex(Vector3(value,0.002,-5));mesh.surface_add_vertex(Vector3(value,0.002,5))
 mesh.surface_end()
 var grid:=MeshInstance3D.new();grid.name="WorkshopGrid";grid.mesh=mesh;world.add_child(grid)

func service_request(request:Dictionary)->Dictionary:
 if not request.has("published"):request.published=published_source
 return await super.service_request(request)

func open_selected():
 if dirty:message("Save or restore your draft before opening another MOB.");return
 if list.selected<0:return
 var result:=await service_request({"op":"open","id":list.get_item_metadata(list.selected),"published":not resume_saved})
 if not result.is_empty():accept(result);await perform("preview")

func nudge_fit(axis:int,amount:float,rotate:bool):
 if active_fit().is_empty():return
 if not active_fit() is Dictionary:return
 var key:="rotation" if rotate else "position"
 var limit:float=180 if rotate else 1 if fit_slot=="quiverArrows" else 20
 active_fit()[key][axis]=clampf(float(active_fit()[key][axis])+amount,-limit,limit)
 dirty=true;apply_live_fit()

func apply_live_fit():
 if fit_slot=="quiverArrows":
  if is_instance_valid(quiver_view):quiver_view.settings=active_fit()
  for key in ["position","rotation"]:
   for axis in 3:
    var id:String="quiver-"+str(key)+str(axis)
    if controls.has(id):controls[id].set_value_no_signal(float(active_fit()[key][axis]))
  return
 if not is_instance_valid(actor) or not built_mounts.has(fit_slot) or not built_fits.get(fit_slot) is Dictionary:return
 var before:Dictionary=built_fits.get(fit_slot);var after:Dictionary=active_fit()
 var a:Array=before.rotation;var b:Array=after.rotation
 var old_basis:=Basis.from_euler(Vector3(deg_to_rad(a[0]),deg_to_rad(a[1]),deg_to_rad(a[2])),EULER_ORDER_XYZ)
 var new_basis:=Basis.from_euler(Vector3(deg_to_rad(b[0]),deg_to_rad(b[1]),deg_to_rad(b[2])),EULER_ORDER_XYZ)
 var contact:Transform3D=actor.equipment[fit_slot].get("contact",Transform3D.IDENTITY)
 var baseline:Transform3D=built_mounts[fit_slot]*contact
 # captureFit/readFit preserve the catalog offset on opposite sides for shields.
 var basis:Basis=baseline.basis*old_basis.inverse()*new_basis if fit_slot=="shield" else new_basis*old_basis.inverse()*baseline.basis
 basis=basis.scaled(Vector3.ONE*float(after.sizePercent)/float(before.sizePercent))
 var p:Array=before.position;var q:Array=after.position
 actor.equipment[fit_slot].fit=Transform3D(basis,baseline.origin+Vector3(q[0]-p[0],q[1]-p[1],q[2]-p[2]))*contact.affine_inverse()
 actor.sample()
 for key in ["position","rotation"]:
  for axis in 3:
   var id:String="grip-"+str(key)+str(axis)
   if controls.has(id):controls[id].set_value_no_signal(float(after[key][axis]))

func update_fit_axes():
 if fit_slot=="quiverArrows":
  fit_axes.visible=stage==1 and fit_enabled and is_instance_valid(quiver_view) and quiver_view.visible
  if fit_axes.visible:
   var frame:Transform3D=quiver_view.bundle_transform
   fit_axes.global_transform=Transform3D((Basis.IDENTITY if fit_space=="world" else frame.basis.orthonormalized()).scaled(Vector3.ONE*zoom*.07),frame.origin)
  return
 super.update_fit_axes()
 if not is_instance_valid(fit_axes):return
 fit_axes.visible=fit_axes.visible and stage==1 and fit_enabled
 if not fit_axes.visible:return
 var socket:Node3D=actor.equipment[fit_slot].root
 fit_axes.global_transform=Transform3D((Basis.IDENTITY if fit_space=="world" else socket.global_basis.orthonormalized()).scaled(Vector3.ONE*zoom*0.07),socket.global_position)

func view_input(event:InputEvent):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if not event.pressed:
   fit_drag={};return
  if fit_axes.visible:
   var pointer:Vector2=event.position
   var origin:Vector2=camera.unproject_position(fit_axes.global_position)
   var best:=12.0;var chosen:=-1
   for axis in 3:
    var endpoint:Vector2=camera.unproject_position(fit_axes.global_position+fit_axes.global_basis[axis])
    var distance:=pointer.distance_to(Geometry2D.get_closest_point_to_segment(pointer,origin,endpoint))
    if distance<best:best=distance;chosen=axis
   if chosen>=0:
    playing=false
    var parent:Transform3D
    var socket_basis:Basis
    if fit_slot=="quiverArrows":parent=quiver_view.bundle_parent;socket_basis=quiver_view.bundle_transform.basis.orthonormalized()
    else:
     var mount:Dictionary=actor.equipment[fit_slot]
     parent=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone);socket_basis=mount.root.global_basis.orthonormalized()
    fit_drag={"pointer":pointer,"axis":fit_axes.global_basis[chosen].normalized(),"origin":fit_axes.global_position,"parent":parent,"fit":active_fit().duplicate(true),"socket":socket_basis,"dirty":dirty}
    return
 if event is InputEventMouseMotion and not fit_drag.is_empty():
  var direction:Vector3=fit_drag.axis;var origin:Vector3=fit_drag.origin
  var screen_axis:Vector2=camera.unproject_position(origin+direction)-camera.unproject_position(origin)
  if screen_axis.length_squared()<0.0001:return
  var distance:float=(event.position-fit_drag.pointer).dot(screen_axis)/screen_axis.length_squared()
  var start:Dictionary=fit_drag.fit;var parent:Transform3D=fit_drag.parent
  if fit_mode=="move":
   if fit_snap:distance=snappedf(distance,0.005*parent.basis.get_scale().x)
   var offset:Vector3=parent.basis.inverse()*(direction*distance)
   for axis in 3:active_fit().position[axis]=clampf(float(start.position[axis])+offset[axis],-1 if fit_slot=="quiverArrows" else -20,1 if fit_slot=="quiverArrows" else 20)
  else:
   var angle:float=(event.position-fit_drag.pointer).dot(Vector2(-screen_axis.y,screen_axis.x).normalized())*0.01
   if fit_snap:angle=snappedf(angle,deg_to_rad(5))
   var local_axis:Vector3=(parent.basis.orthonormalized().inverse()*direction).normalized()
   var old:=Basis.from_euler(Vector3(deg_to_rad(start.rotation[0]),deg_to_rad(start.rotation[1]),deg_to_rad(start.rotation[2])),EULER_ORDER_XYZ)
   var socket:Basis=parent.basis.orthonormalized().inverse()*fit_drag.socket
   var extra:Basis=socket*old.inverse() if fit_slot=="shield" else old.inverse()*socket
   var changed:Basis=Basis(local_axis,angle)*socket
   var authored:Basis=extra.inverse()*changed if fit_slot=="shield" else changed*extra.inverse()
   var e:Vector3=authored.get_euler(EULER_ORDER_XYZ)
   active_fit().rotation=[rad_to_deg(e.x),rad_to_deg(e.y),rad_to_deg(e.z)]
  dirty=true;apply_live_fit();return
 super.view_input(event)

func _input(event:InputEvent):
 if fit_drag.is_empty():return
 if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
  # Keep the dictionary identity used by numeric control bindings.
  active_fit().merge(fit_drag.fit.duplicate(true),true);dirty=fit_drag.dirty;fit_drag={};apply_live_fit()
  get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
  # Release may arrive outside the preview, where gui_input is not delivered.
  fit_drag={}

func refresh_flail(generate:bool):
 if document.is_empty() or client.busy:return
 var response:=await service_request({"op":"flail-bake" if generate else "flail-status","id":mob_id,"revision":revision,"draft":document,"fits":fits})
 if response.is_empty():return
 if response.has("physics"):document.flailPhysics=response.physics;dirty=true
 clear(flail_rows)
 label(flail_rows,"Chain %.2f m · head %.2f kg"%[response.tuning.length,response.tuning.mass])
 for row in response.rows:
  add_button(flail_rows,row.slot+": "+row.name+" — "+row.state,func():preview_flail_row(row))
 if response.rows.is_empty():label(flail_rows,"Assign animations to the MOB to populate this list.")
 if generate:message("Flail bakes generated. Select a row to review; Save draft retains them.")

func preview_flail_row(row:Dictionary):
 var current:=await service_request({"op":"flail-status","id":mob_id,"revision":revision,"draft":document,"fits":fits})
 if current.is_empty():return
 var latest:Dictionary={}
 for candidate in current.rows:
  if candidate.id==row.id:latest=candidate;break
 if latest.is_empty():message("This animation assignment changed. Refresh bake status.");return
 row=latest
 if not is_instance_valid(actor):await perform("preview")
 if not is_instance_valid(actor):return
 for i in document.clips.size():
  if document.clips[i].id!=row.clipId:continue
  if is_instance_valid(clip_picker):clip_picker.select(i)
  select_clip(i)
  var a:Dictionary=row.assignment
  range_fields.start=a.start;range_fields.end=a.end;range_fields.speed=a.speed;range_fields.loop=a.loop;range_fields.mode=a.get("mode","animation")
  preview_range();refresh_range_controls()
  if row.state!="Baked · review":message("Previewing character motion; generate its flail bake first.");return
  var record:Dictionary=document.flailPhysics.bakes[row.id]
  for flail in actor.flails:
   var frames:Array=[]
   for sample in record.frames:
    var ball:Array=sample.ball;var tip:Array=sample.tip
    var offset:Vector3=actor.model.global_basis.inverse()*(actor.global_basis*Vector3(ball[0]-tip[0],ball[1]-tip[1],ball[2]-tip[2])*preload("res://render_scale.gd").AUTHORED_TO_WORLD)/float(flail.data.metresToModel)
    frames.append({"t":sample.t,"offset":[offset.x,offset.y,offset.z]})
   flail_preview_originals.append({"flail":flail,"data":flail.data,"actor":actor.get_instance_id()})
   flail.data=flail.data.duplicate(true);flail.data.frames["clip__"+str(i)]=frames;flail.last_key=""
  flail_preview_state=JSON.stringify([document,fits,range_fields])
  playing=true;message("Previewing saved flail bake: "+row.name);return

func clear_flail_preview():
 for saved in flail_preview_originals:
  if is_instance_valid(actor) and actor.get_instance_id()==saved.actor:
   saved.flail.data=saved.data;saved.flail.last_key=""
 flail_preview_originals=[];flail_preview_state=""

func refresh_quiver(visit:bool):
 if not is_instance_valid(actor) or client.busy or quiver_client.busy:return
 if document.equipment.main!="longbow-1" or not range_fields.get("bow_markers",false):
  if is_instance_valid(quiver_view):quiver_view.queue_free()
  if visit:message("Select a Bow animation with pickup time and equip 1.0 Longbow.")
  return
 var assignment:Dictionary={"clipId":selected_clip_id,"start":range_fields.start,"end":range_fields.end,"speed":range_fields.speed,"bowTiming":{"draw":range_fields.draw,"release":range_fields.release}}
 if assignment.bowTiming.draw<=assignment.start:return
 var key:=JSON.stringify([fits,document.equipment,range_fields,selected_clip_id]);var target=actor;var index:=selected_clip_index()
 quiver_client.library=client.library
 var response:Dictionary=await quiver_client.request({"op":"quiver-calibrate","id":mob_id,"revision":revision,"draft":document,"fits":fits,"assignment":assignment,"preview":true,"published":published_source})
 if not response.get("ok",false):
  if visit:message(response.get("error","Quiver preview failed"))
  return
 var result:Dictionary=response.result
 if result.is_empty() or not is_instance_valid(target) or actor!=target:return
 if key!=JSON.stringify([fits,document.equipment,range_fields,selected_clip_id]):return
 if is_instance_valid(quiver_view):quiver_view.free()
 quiver_view=preload("res://workshop_quiver.gd").new();world.add_child(quiver_view);quiver_view.setup(result,actor);quiver_state=key
 if visit:play_action("clip__"+str(index));clock=maxf(0,(float(result.pickup)-float(range_fields.start))/float(range_fields.speed));playing=false;actor.clock=clock;actor.sample()
 message("Original bow/quiver preview ready. Bundle changes update on Preview range or Go to pickup.")

func active_fit()->Dictionary:
 return fits.get("back",{}).get("arrows",{}) if fit_slot=="quiverArrows" else fits.get(fit_slot,{})

func update_grip_marker():
 if not is_instance_valid(world):return
 if not is_instance_valid(grip_marker):
  grip_marker=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=.008;sphere.height=.016;sphere.radial_segments=12;sphere.rings=8;grip_marker.mesh=sphere
  var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("ffcc44");material.no_depth_test=true;grip_marker.material_override=material;world.add_child(grip_marker)
 grip_marker.visible=stage==1 and palm_marker and is_instance_valid(actor) and actor.equipment.has("main") and not is_instance_valid(quiver_view)
 if grip_marker.visible:
  var mount:Dictionary=actor.equipment.main
  grip_marker.global_transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*preload("res://render_scale.gd").AUTHORED_TO_WORLD),(mount.root.global_transform*mount.contact).origin)

func selected_clip_index()->int:
 for i in document.get("clips",[]).size():
  if document.clips[i].id==selected_clip_id:return i
 return -1

func leave():
 if client.busy or closing_hand_preview:return
 closing_hand_preview=true
 while hand_client.busy or quiver_client.busy or model_gallery.rendering:await get_tree().process_frame
 super.leave()
 closing_hand_preview=false

func handle_file(op:String,file:String):
 if op=="model":
  var conversion:Dictionary=preload("res://workshop_model_import.gd").convert(file)
  if conversion.has("error"):message(conversion.error);return
  var identifier:="model-"+str(Time.get_unix_time_from_system()).replace(".","-")
  conversion.op="model";conversion.id=identifier;conversion.published=false
  var result:=await service_request(conversion)
  if not result.is_empty():accept(result);await perform("preview")
  return
 if op=="import":
  var info:=await service_request({"op":"import-info","file":file,"published":false})
  if info.is_empty():return
  if info.exists:
   var confirmation:=ConfirmationDialog.new();confirmation.dialog_text="Replace saved edits for "+info.name+" with this archive? Previous revisions and original assets will be retained.";add_child(confirmation)
   confirmation.confirmed.connect(func():import_archive(file,info.id,true);confirmation.queue_free())
   confirmation.canceled.connect(confirmation.queue_free);confirmation.popup_centered();return
  await import_archive(file,info.id,false);return
 await super.handle_file(op,file)

func import_archive(file:String,identifier:String,replace_existing:bool):
 var result:=await service_request({"op":"import","file":file,"id":identifier,"replace":replace_existing,"published":false})
 if not result.is_empty():accept(result);await perform("preview")

func open_original_tool(page:String):
 var result:=await service_request({"op":"open-tool","page":page,"tuning":document.get("flailPhysics",{}).get("tuning",{})})
 if not result.is_empty():OS.shell_open(result.url)

func use_flail_lab_settings():
 var result:=await service_request({"op":"flail-lab-settings"})
 if result.is_empty():return
 if not document.has("flailPhysics"):document.flailPhysics={"version":1,"bakes":{}}
 document.flailPhysics.tuning=result.tuning;dirty=true;await refresh_flail(false)


func change_equipment(slot:String,item:String):
 if client.busy:return
 var was_playing:bool=playing
 var action:String=selected_action
 var time:float=clock
 var result:=await service_request({"op":"equipment","id":mob_id,"revision":revision,"draft":document,"fits":fits,"slot":slot,"item":item})
 if result.is_empty():
  rebuild_tabs()
  return
 accept(result)
 await perform("preview")
 if is_instance_valid(actor):
  play_action(action)
  scrub(time)
 playing=was_playing
