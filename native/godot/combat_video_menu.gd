extends Control
static var shadow_detail:=2
var hud
var home:VBoxContainer
var video:VBoxContainer
var shadow_toggle:CheckButton
var grass_toggle:CheckButton
var input_enabled:=true
var unhandled_enabled:=true
func _ready():
 name="EscapeMenu";z_index=30;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
 var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center)
 var panel:=PanelContainer.new();panel.custom_minimum_size=Vector2(360,0);center.add_child(panel)
 var skin:=Theme.new();skin.default_font=SystemFont.new();skin.default_font_size=15;panel.theme=skin
 var glass:=StyleBoxFlat.new();glass.bg_color=Color(.08,.11,.15,.88);glass.set_corner_radius_all(8);glass.set_content_margin_all(16);panel.add_theme_stylebox_override("panel",glass)
 var box:=VBoxContainer.new();box.add_theme_constant_override("separation",10);panel.add_child(box)
 home=VBoxContainer.new();box.add_child(home)
 hud.action(home,"Video Settings",func():home.hide();video.show())
 hud.action(home,"Return to Main Menu",func():set_open(false);hud.return_requested.emit())
 video=VBoxContainer.new();video.name="VideoSettings";box.add_child(video)
 hud.label(video,"Video Settings",Color.WHITE,18)
 for key in ["CombatMSAA","CombatTAA","CombatFSR","CombatDLAA"]:
  hud.find_child(key,true,false).reparent(video)
 shadow_toggle=CheckButton.new();shadow_toggle.name="VideoShadows";shadow_toggle.text="Shadows";shadow_toggle.button_pressed=true;video.add_child(shadow_toggle)
 shadow_toggle.toggled.connect(func(value):
  if is_instance_valid(hud.view):
   var light=hud.view.lighting;light.video_shadows=value;light.sun.shadow_enabled=value and light.sun.light_energy>.001;light.moon.shadow_enabled=value and light.moon.light_energy>.001)
 var detail:=OptionButton.new();detail.name="VideoShadowDetail"
 for text in ["Shadow detail: Low (1024)","Shadow detail: Medium (2048)","Shadow detail: High (4096)","Shadow detail: Ultra (8192)"]:detail.add_item(text)
 detail.select(shadow_detail);video.add_child(detail)
 detail.item_selected.connect(func(index):
  shadow_detail=index
  RenderingServer.directional_shadow_atlas_set_size([1024,2048,4096,8192][index],ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits",true)))
 for toggle in hud.layer_buttons:
  toggle.name="Video"+toggle.text;toggle.reparent(video)
  if toggle.text=="Grass":grass_toggle=toggle
 var tabs:=TabContainer.new();tabs.custom_minimum_size=Vector2(370,300);video.add_child(tabs)
 var basic=hud.environment_page(tabs,"Graphics")
 for child in video.get_children():
  if child!=tabs:child.reparent(basic)
 var experiments_page=hud.environment_page(tabs,"Experiments")
 var experiments=preload("res://video_experiments.gd").new();experiments.hud=hud;experiments_page.add_child(experiments)
 hud.action(video,"Back",func():video.hide();home.show())
 video.hide();hide()
func set_open(value:bool):
 if value==visible:return
 if value:
  home.show();video.hide()
  if is_instance_valid(hud.view):
   input_enabled=hud.view.is_processing_input();unhandled_enabled=hud.view.is_processing_unhandled_input()
   hud.view.set_process_input(false);hud.view.set_process_unhandled_input(false)
   shadow_toggle.set_pressed_no_signal(hud.view.lighting.video_shadows)
   if is_instance_valid(hud.view.outdoor_view):grass_toggle.set_pressed_no_signal(hud.view.outdoor_view.get_node("Grass").visible)
  hud.frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
 else:
  if is_instance_valid(hud.view):hud.view.set_process_input(input_enabled);hud.view.set_process_unhandled_input(unhandled_enabled)
  hud.frame.mouse_filter=Control.MOUSE_FILTER_STOP
  var focus=get_viewport().gui_get_focus_owner()
  if focus!=null and is_ancestor_of(focus):focus.release_focus()
 visible=value
