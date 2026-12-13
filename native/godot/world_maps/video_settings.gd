extends CanvasLayer
var editor
var overlay:Control
var home:VBoxContainer
var video:VBoxContainer
var aa:OptionButton
var stats:Label
var aa_changing=false
var requested_aa=-1
var aa_status:Label
var warming=false
func _ready():
 layer=50
 overlay=Control.new();overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(overlay)
 var shade=ColorRect.new();shade.color=Color(0,0,0,.55);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.add_child(shade)
 var center=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);overlay.add_child(center)
 var panel=PanelContainer.new();panel.custom_minimum_size=Vector2(420,0);center.add_child(panel)
 var style=StyleBoxFlat.new();style.bg_color=Color(.08,.11,.15,.98);style.set_corner_radius_all(8);style.set_content_margin_all(20);panel.add_theme_stylebox_override("panel",style)
 var box=VBoxContainer.new();box.add_theme_constant_override("separation",12);panel.add_child(box)
 home=VBoxContainer.new();box.add_child(home)
 button(home,"Video Settings",func():home.hide();video.show();aa.grab_focus())
 button(home,"Resume editing",func():set_open(false))
 video=VBoxContainer.new();video.add_theme_constant_override("separation",10);box.add_child(video)
 var title=Label.new();title.text="Video Settings";title.add_theme_font_size_override("font_size",24);video.add_child(title)
 aa=OptionButton.new();aa.name="Antialiasing"
 for label in ["Anti-aliasing: Off","Anti-aliasing: MSAA 2x","Anti-aliasing: MSAA 4x","Anti-aliasing: MSAA 8x","Anti-aliasing: FXAA","Anti-aliasing: TAA"]:aa.add_item(label)
 video.add_child(aa);aa.item_selected.connect(set_aa)
 var sync=CheckButton.new();sync.text="VSync";sync.button_pressed=DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED;video.add_child(sync)
 sync.toggled.connect(func(on):DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED))
 var limit=OptionButton.new()
 for label in ["Frame limit: Unlimited","Frame limit: 30 FPS","Frame limit: 60 FPS","Frame limit: 120 FPS"]:limit.add_item(label)
 video.add_child(limit);limit.item_selected.connect(func(i):Engine.max_fps=[0,30,60,120][i])
 var hint=Label.new();hint.text="Changes apply immediately for this session.\nTAA may soften moving grass.\nEsc returns to editing.";video.add_child(hint)
 aa_status=Label.new();video.add_child(aa_status)
 stats=Label.new();video.add_child(stats)
 button(video,"Back",func():video.hide();home.show())
 set_open(false)
func button(parent,text,action):
 var b=Button.new();b.text=text;b.custom_minimum_size.y=38;parent.add_child(b);b.pressed.connect(action)
func is_open()->bool:return warming or (overlay!=null and overlay.visible)
func set_open(value:bool):
 overlay.visible=value
 if value:
  editor.panning=false;editor.painting=false;editor.orbit=false
  home.show();video.hide()
  var v=get_viewport()
  aa.select(5 if v.use_taa else (4 if v.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA else int(v.msaa_3d)))
  home.get_child(0).grab_focus()
 else:
  var focus=get_viewport().gui_get_focus_owner()
  if focus!=null and overlay.is_ancestor_of(focus):focus.release_focus()
func warm_up_aa():
 if DisplayServer.get_name()=="headless":return
 warming=true
 aa.disabled=true
 var notice=Label.new()
 notice.text="Preparing terrain and anti-aliasing..."
 notice.position=Vector2(440,20)
 notice.add_theme_color_override("font_color",Color.WHITE)
 notice.add_theme_color_override("font_shadow_color",Color.BLACK)
 notice.add_theme_constant_override("shadow_offset_x",2)
 notice.add_theme_constant_override("shadow_offset_y",2)
 add_child(notice)
 await get_tree().process_frame
 while not editor.pending.is_empty() or editor.build_requested or editor.material_cache_busy or editor.combat_grass.busy:
  await get_tree().process_frame
 var original=current_aa()
 _aa_log("AA_STARTUP_PREPARE")
 set_aa(5)
 while aa_changing:await get_tree().process_frame
 set_aa(original)
 while aa_changing:await get_tree().process_frame
 notice.queue_free()
 warming=false
 aa.disabled=false
 _aa_log("AA_STARTUP_READY")
func current_aa()->int:
 var v=get_viewport()
 return 5 if v.use_taa else (4 if v.screen_space_aa==Viewport.SCREEN_SPACE_AA_FXAA else int(v.msaa_3d))
func set_aa(index:int):
 if index<0 or index>5:return
 requested_aa=index
 if aa_changing:return
 if current_aa()==index:return
 aa_changing=true
 aa.disabled=true
 aa_status.text="Applying anti-aliasing..."
 # Leave the popup callback before changing render-target attachments.
 _apply_aa.call_deferred()
func _aa_log(message:String):
 print(message)
 var f=FileAccess.open("user://aa-transitions.log",FileAccess.READ_WRITE)
 if f==null:f=FileAccess.open("user://aa-transitions.log",FileAccess.WRITE)
 if f!=null:
  f.seek_end();f.store_line(Time.get_datetime_string_from_system()+" "+message);f.flush()
func _aa_frame():
 if DisplayServer.get_name()=="headless":await get_tree().process_frame
 else:await RenderingServer.frame_post_draw
func _apply_aa():
 var v=get_viewport()
 while requested_aa!=current_aa():
  var target=requested_aa
  var started=Time.get_ticks_msec()
  var compilations=Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
  _aa_log("AA_BEGIN from=%d to=%d"%[current_aa(),target])
  # Finish the existing frame, then retire previous AA buffers in their own frame.
  await _aa_frame()
  v.use_taa=false
  v.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
  v.msaa_3d=Viewport.MSAA_DISABLED
  await _aa_frame()
  _aa_log("AA_OLD_BUFFERS_RETIRED elapsed_ms=%d"%(Time.get_ticks_msec()-started))
  v.msaa_3d=target if target<=3 else Viewport.MSAA_DISABLED
  v.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if target==4 else Viewport.SCREEN_SPACE_AA_DISABLED
  v.use_taa=target==5
  await _aa_frame()
  _aa_log("AA_COMPLETE mode=%d elapsed_ms=%d draw_compilations=%d"%[target,Time.get_ticks_msec()-started,Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)-compilations])
 aa.select(current_aa())
 aa.disabled=false
 aa_status.text=""
 aa_changing=false

func _process(_delta):
 if is_open():stats.text="%d FPS | %.1f ms/frame"%[Engine.get_frames_per_second(),1000./maxf(1.,Engine.get_frames_per_second())]
