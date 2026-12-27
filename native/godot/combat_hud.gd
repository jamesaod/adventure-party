extends Control
## Native adapter for the familiar browser combat layout. No gameplay authority.
signal return_requested
var view: Node
var world: SubViewport
var frame: SubViewportContainer
var battlefield_area: Control
var details: Label
var results: Label
var round_label: Label
var banner: Label
var stats: Label
static var msaa_preference:=Viewport.MSAA_8X
const MSAA_MODES=[Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X,Viewport.MSAA_DISABLED]
const MSAA_LABELS=["MSAA: 2x","MSAA: 4x","MSAA: 8x","MSAA: OFF"]
var stats_overlay: Control
var end_button: Button
var aim_button: Button
var quick_button: Button
const Gates=preload("res://gate_rules.gd")
var gate_button: Button
var guard_button: Button
var return_button: Button
var popup: AcceptDialog
var inventory_controls: VBoxContainer
var elapsed := 0.0
var rain_overlay:Control
var layer_buttons: Array[CheckButton]=[]
var taa_cleanup:CompositorEffect
var taa_compositor:Compositor
var legacy_render_floor:=true
var fsr_scale:=1.0
var escape_menu: Control
var environment_menu: Control
var command_bar: HBoxContainer

func panel(parent: Node) -> VBoxContainer:
 var border := PanelContainer.new()
 border.size_flags_vertical=Control.SIZE_EXPAND_FILL
 parent.add_child(border)
 var box := VBoxContainer.new()
 box.add_theme_constant_override("separation",6)
 border.add_child(box)
 return box
func label(parent: Node,value: String,color: Color=Color("72e6ed"),size: int=12) -> Label:
 var text := Label.new(); text.text=value; text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 text.add_theme_color_override("font_color",color); text.add_theme_font_size_override("font_size",size)
 parent.add_child(text); return text
func action(parent: Node,title: String,callback: Callable=Callable()) -> Button:
 var b := Button.new(); b.text=title; b.custom_minimum_size.y=24
 b.focus_mode=Control.FOCUS_NONE
 if callback.is_valid(): b.pressed.connect(callback)
 else: b.disabled=true; b.tooltip_text=""
 parent.add_child(b); return b
func _ready() -> void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var skin := Theme.new()
 skin.default_font=load("res://fonts/press-start-2p.ttf")
 skin.default_font_size=10
 var border := StyleBoxFlat.new(); border.bg_color=Color("0a0910"); border.border_color=Color("85819a")
 border.set_border_width_all(2); border.content_margin_left=6; border.content_margin_right=6; border.content_margin_top=5; border.content_margin_bottom=5
 skin.set_stylebox("panel","PanelContainer",border)
 var normal := border.duplicate(); normal.bg_color=Color("222132"); normal.set_border_width_all(1)
 skin.set_stylebox("normal","Button",normal)
 skin.set_color("font_color","Button",Color("72e6ed"))
 skin.set_color("font_disabled_color","Button",Color("666477"))
 theme=skin
 var backdrop := ColorRect.new(); backdrop.color=Color("08080c"); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(backdrop)
 var margin := MarginContainer.new(); margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,6)
 add_child(margin)
 var layout := VBoxContainer.new(); layout.add_theme_constant_override("separation",6); margin.add_child(layout)
 var header := panel(layout); header.get_parent().size_flags_vertical=Control.SIZE_FILL
 var headings := HBoxContainer.new(); header.add_child(headings)
 var title := VBoxContainer.new(); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; headings.add_child(title)
 label(title,"ADVENTURE PARTY - AD&D 2ND EDITION RULES TEST",Color("72e6ed"),10)
 label(title,"Combat System Test",Color("f4d779"),20)
 round_label=label(headings,"ROUND 1",Color("a4e875"),10); round_label.custom_minimum_size.x=280
 var body := HBoxContainer.new(); body.size_flags_vertical=Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation",6); layout.add_child(body)
 var battlefield := panel(body); battlefield.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL

 frame=SubViewportContainer.new(); frame.stretch=true; frame.size_flags_vertical=Control.SIZE_EXPAND_FILL; frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 battlefield_area=Control.new()
 battlefield_area.size_flags_vertical=Control.SIZE_EXPAND_FILL
 battlefield_area.mouse_filter=Control.MOUSE_FILTER_IGNORE
 battlefield.add_child(battlefield_area)
 battlefield_area.add_child(frame)
 battlefield_area.resized.connect(sync_resolution)
 get_viewport().size_changed.connect(sync_resolution)
 world=SubViewport.new(); world.own_world_3d=true; world.size=Vector2i(900,550); world.render_target_update_mode=SubViewport.UPDATE_ALWAYS; world.msaa_3d=msaa_preference; world.use_taa=false; frame.add_child(world)
 rain_overlay=preload("res://rain_overlay.gd").new();rain_overlay.name="RainOverlay";rain_overlay.view=view;battlefield_area.add_child(rain_overlay);rain_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 banner=label(battlefield_area,"PREPARING BATTLEFIELD",Color("85b7ff"),14)
 banner.z_index=2; banner.position=Vector2(10,10); banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stats=label(battlefield_area,"",Color("b2d8bc"),10)
 stats.z_index=2; stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); stats.position=Vector2(10,-24); stats.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stats_overlay=preload("res://combat_stats_overlay.gd").new()
 stats_overlay.world=world
 battlefield_area.add_child(stats_overlay)
 var side := VBoxContainer.new(); side.name="CombatSidebar"; side.custom_minimum_size.x=300; side.size_flags_vertical=Control.SIZE_EXPAND_FILL; body.add_child(side)
 var summary := panel(side)
 summary.get_parent().name="UnitSummary"
 summary.get_parent().size_flags_vertical=Control.SIZE_FILL
 summary.get_parent().custom_minimum_size.y=220
 summary.get_parent().clip_contents=true
 gate_button=action(summary,"F  OPEN GATE",use_gate)
 gate_button.hide()
 details=label(summary,"",Color("a4e875"),13); details.max_lines_visible=8
 results=label(summary,"",Color("f4d779"),10); results.max_lines_visible=4; results.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 environment_menu=Control.new();environment_menu.name="EnvironmentMenu";environment_menu.z_index=20;environment_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);environment_menu.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(environment_menu);environment_menu.hide()
 var menu_panel:=PanelContainer.new();menu_panel.name="EnvironmentPanel";environment_menu.add_child(menu_panel)
 var menu_skin:=Theme.new();menu_skin.default_font=SystemFont.new();menu_skin.default_font_size=13
 menu_panel.theme=menu_skin
 var glass:=StyleBoxFlat.new();glass.bg_color=Color(.12,.15,.19,.74);glass.border_color=Color(1,1,1,.22);glass.set_border_width_all(1);glass.set_corner_radius_all(6)
 glass.content_margin_left=10;glass.content_margin_right=10;glass.content_margin_top=8;glass.content_margin_bottom=8
 menu_panel.add_theme_stylebox_override("panel",glass)
 var fit_menu:=func():
  menu_panel.position=Vector2(maxf(8,battlefield_area.global_position.x+battlefield_area.size.x-316),battlefield_area.global_position.y+12)
  menu_panel.size=Vector2(304,minf(380,maxf(200,battlefield_area.size.y-24)))
 resized.connect(fit_menu);battlefield_area.resized.connect(fit_menu);fit_menu.call()
 var menu_box:=VBoxContainer.new();menu_panel.add_child(menu_box)
 var menu_header:=HBoxContainer.new();menu_box.add_child(menu_header)
 label(menu_header,"Environment",Color("e1e7ee"),14).size_flags_horizontal=Control.SIZE_EXPAND_FILL
 action(menu_header,"Close [F3]",toggle_environment)
 var tabs:=TabContainer.new();tabs.name="EnvironmentTabs";tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;menu_box.add_child(tabs)
 tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 var weather_page:=environment_page(tabs,"Weather")
 var snow_page:=environment_page(tabs,"Snow")
 var display_page:=environment_page(tabs,"View")
 var extra_page:=environment_page(tabs,"More")
 action(extra_page,"Attack Log...",show_attack_log)
 var env:=weather_page
 var season_row := HBoxContainer.new(); env.add_child(season_row)
 label(season_row,"SEASON",Color("f4d779"),10).size_flags_horizontal=Control.SIZE_EXPAND_FILL
 var season := OptionButton.new(); season.name="TreeSeason"; season.add_item("Summer"); season.add_item("Fall"); season.add_item("Winter"); season.tooltip_text=""; season.item_selected.connect(func(index:int):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):
   view.outdoor_view.set_season(season.get_item_text(index))
   view.lighting.set_conditions(view.lighting.hour,view.lighting.cloud_cover,season.get_item_text(index))
 ); season_row.add_child(season)
 var lighting_compare:=CheckButton.new();lighting_compare.name="MeadowLighting";lighting_compare.text="FIXED REFERENCE LIGHTING";lighting_compare.button_pressed=true;env.add_child(lighting_compare)
 lighting_compare.tooltip_text=""
 lighting_compare.toggled.connect(func(enabled):
  if is_instance_valid(view):view.lighting.set_meadow_reference(enabled))
 var time_row := HBoxContainer.new(); env.add_child(time_row)
 var time_label := label(time_row,"TIME 12:00",Color("f4d779"),9)
 time_label.name="TimeLabel"; time_label.autowrap_mode=TextServer.AUTOWRAP_OFF; time_label.custom_minimum_size.x=100
 var time_slider := HSlider.new(); time_slider.max_value=24; time_slider.value=12; time_slider.step=0.25; time_slider.editable=true; time_slider.name="DaylightTime"; time_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; time_row.add_child(time_slider)
 time_slider.tooltip_text=""
 time_slider.value_changed.connect(set_daylight_time)
 var time_presets:=HBoxContainer.new();env.add_child(time_presets)
 for preset in [["06:00",6.0],["NOON",12.0],["18:00",18.0],["MIDNIGHT",0.0]]:
  var time_button:=action(time_presets,preset[0]);time_button.name="TimePreset"+str(int(preset[1]))
  time_button.pressed.connect(func():set_daylight_time(preset[1]))

 env=snow_page
 var mud_toggle:=CheckButton.new();mud_toggle.text="MUD FOOTPRINTS";mud_toggle.button_pressed=true;env.add_child(mud_toggle)
 mud_toggle.toggled.connect(func(enabled):
  if is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.mud_footprints):view.outdoor_view.mud_footprints.set_enabled(enabled))
 action(env,"CLEAR MUD FOOTPRINTS",func():
  if is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.mud_footprints):view.outdoor_view.mud_footprints.clear())
 var snow_status:=label(env,"PREPARING SNOW...",Color("d9c982"),9);snow_status.name="SnowStatus"
 env=weather_page
 var generator:=OptionButton.new();generator.name="CloudMaskGenerator"
 generator.add_item("Cloud mask: Original volume");generator.add_item("Cloud mask: Thresholded fractal (test)");generator.select(1);env.add_child(generator)
 generator.item_selected.connect(func(index:int):
  if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.cloud_shadows.set_fractal_mask(index==1))
 var cloud_size_row:=VBoxContainer.new();env.add_child(cloud_size_row)
 var cloud_size_label:=label(cloud_size_row,"Cloud pattern size: 40 ft",Color("72e6ed"),9)
 cloud_size_label.name="CloudPatternSizeLabel";cloud_size_label.autowrap_mode=TextServer.AUTOWRAP_OFF
 var cloud_size:=HSlider.new();cloud_size.name="CloudPatternSize";cloud_size.min_value=10;cloud_size.max_value=200;cloud_size.step=1;cloud_size.value=40;cloud_size.size_flags_horizontal=Control.SIZE_EXPAND_FILL;cloud_size_row.add_child(cloud_size)
 cloud_size.tooltip_text="Fractal pattern scale in feet; approximate cloud size, not a fixed cloud diameter"
 cloud_size.value_changed.connect(func(value:float):
  cloud_size_label.text="Cloud pattern size: %d ft"%int(value)
  if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.cloud_shadows.set_cloud_size_feet(value))
 var mask_preview:=TextureRect.new();mask_preview.name="CloudMaskPreview";mask_preview.custom_minimum_size=Vector2(160,160)
 mask_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;mask_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;mask_preview.hide()
 var show_mask:=CheckButton.new();show_mask.text="Show mask: white = sunlight, black = cloud";env.add_child(show_mask);env.add_child(mask_preview)
 show_mask.toggled.connect(func(enabled:bool):
  mask_preview.visible=enabled
  if enabled and is_instance_valid(view) and is_instance_valid(view.lighting):mask_preview.texture=view.lighting.cloud_shadows.viewport.get_texture())
 action(env,"TRY FRACTAL CLOUDS",func():
  generator.select(1);view.lighting.cloud_shadows.set_fractal_mask(true)
  find_child("CloudLightShafts",true,false).value=0.
  find_child("CloudSharpness",true,false).value=85.
  find_child("CloudOpacity",true,false).value=100.
  find_child("WeatherWIND",true,false).value=0.
  find_child("DaylightClouds",true,false).value=50.
  show_mask.button_pressed=true)
 for weather in ["SNOW","RAIN","CLOUDINESS","CLOUD OPACITY","CLOUD SHARPNESS","LIGHT SHAFTS (TEST)","WIND"]:
  var weather_row := HBoxContainer.new(); env.add_child(weather_row)
  var weather_label := label(weather_row,weather,Color("72e6ed"),9)
  weather_label.autowrap_mode=TextServer.AUTOWRAP_OFF; weather_label.custom_minimum_size.x=154
  var slider := HSlider.new(); slider.max_value=100; slider.editable=false; slider.tooltip_text=""; slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; weather_row.add_child(slider)
  var amount := label(weather_row,"0%",Color("72e6ed"),9); amount.autowrap_mode=TextServer.AUTOWRAP_OFF; amount.custom_minimum_size.x=40; amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  if weather=="SNOW":
   slider.name="WeatherSNOW";slider.max_value=300;slider.editable=false;slider.tooltip_text=""
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.intensity=value/100.0
   )
  if weather in ["RAIN","WIND"]:
   slider.name="Weather"+weather;slider.editable=true;slider.tooltip_text=""
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if weather=="RAIN":
     rain_overlay.intensity=value/100.0
     if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_rain(value/100.0)
    else:
     rain_overlay.wind=value/100.0
     if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_wind(value/100.0)
   )
  if weather=="CLOUD SHARPNESS":
   slider.name="CloudSharpness";slider.editable=true;slider.value=85.;amount.text="85%"
   slider.tooltip_text="Higher values give crisper cloud edges; 85% is the fractal test default"
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.cloud_sharpness=value/100.
   )
  if weather=="CLOUD OPACITY":
   slider.name="CloudOpacity";slider.editable=true;slider.value=100.;amount.text="100%"
   slider.tooltip_text="Cloud shadow opacity, independent of the cloud coverage control"
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.set_cloud_opacity(value/100.)
   )
  if weather=="LIGHT SHAFTS (TEST)":
   slider.name="CloudLightShafts";slider.editable=true
   slider.tooltip_text="Optional cloud-aligned sunlight shafts. Set cloudiness above zero. Zero restores the original environment."
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.cloud_shadows.shafts.set_strength(value/100.)
   )
  if weather=="CLOUDINESS":
   slider.name="DaylightClouds";slider.editable=true;slider.tooltip_text=""
   slider.value_changed.connect(func(value:float):
    amount.text="%d%%"%int(value)
    if is_instance_valid(view) and is_instance_valid(view.lighting):
     find_child("MeadowLighting",true,false).set_pressed_no_signal(false)
     view.lighting.set_meadow_reference(false)
     view.lighting.set_conditions(view.lighting.hour,value/100.0)
   )
 env=snow_page
 var snow := HBoxContainer.new(); env.add_child(snow)
 var pause_snow:=action(snow,"PAUSE SNOW");pause_snow.disabled=true;pause_snow.add_to_group("snow_controls")
 pause_snow.pressed.connect(func():
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):
   var system=view.outdoor_view.snow_system;system.paused=not system.paused;pause_snow.text="RESUME SNOW" if system.paused else "PAUSE SNOW")
 var clear_snow:=action(snow,"CLEAR SNOW");clear_snow.disabled=true;clear_snow.add_to_group("snow_controls")
 clear_snow.pressed.connect(func():
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.command("clear"))
 var snow_depth := HBoxContainer.new(); env.add_child(snow_depth)
 for amount in [-0.5,0.5]:
  var depth_button:=action(snow_depth,"-3 INCHES" if amount<0 else "+3 INCHES");depth_button.disabled=true;depth_button.name="SnowAdd" if amount>0 else "SnowSubtract";depth_button.add_to_group("snow_controls")
  depth_button.pressed.connect(func():
   if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.command("depth",amount))
 var object_choice:=OptionButton.new();object_choice.name="ObjectSnowMethod"
 object_choice.add_item("Object snow: 2: Fearing");object_choice.add_item("Object snow: 3: Hinks/Museth")
 object_choice.tooltip_text=""
 env.add_child(object_choice)
 object_choice.item_selected.connect(func(index:int):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.object_snow):view.outdoor_view.object_snow.select(index))
 var snowfall_style:=OptionButton.new();snowfall_style.name="SnowfallAppearance"
 for label in ["Snow: Original", "Snow: Gentle", "Snow: Steady", "Snow: Wind-driven"]:snowfall_style.add_item(label)
 snowfall_style.select(2);snowfall_style.tooltip_text=""
 env.add_child(snowfall_style)
 snowfall_style.item_selected.connect(func(index:int):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.set_snowfall_style(index))
 var flakes_toggle:=CheckButton.new();flakes_toggle.text="FALLING FLAKES";flakes_toggle.button_pressed=true;env.add_child(flakes_toggle)
 flakes_toggle.toggled.connect(func(value:bool):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.show_flakes=value)
 env=display_page
 elevation_label=label(env,"Camera elevation",Color("f4d779"),13)
 elevation_slider=HSlider.new()
 elevation_slider.name="CameraElevation"
 elevation_slider.min_value=15.
 elevation_slider.max_value=90.
 elevation_slider.step=.001
 elevation_slider.scrollable=false
 env.add_child(elevation_slider)
 elevation_slider.value_changed.connect(func(degrees:float):
  if is_instance_valid(view) and view.ready_for_test:view.combat_camera.set_elevation(degrees))
 var presets:=GridContainer.new()
 presets.columns=2
 env.add_child(presets)
 for preset in [["Cinematic",preload("res://combat_camera.gd").CINEMATIC_DEGREES],["Adventure",35.264],["Combat",45.],["Tactical",60.]]:
  var button:=action(presets,preset[0]+" "+str(preset[1])+"\u00b0",func():elevation_slider.value=preset[1])
  button.name="Elevation"+preset[0]
  button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 env.add_child(HSeparator.new())
 var meadow:=HSlider.new()
 meadow.name="GrassColorVariation"
 meadow.value=preload("res://outdoor_view.gd").MEADOW_DEFAULT
 var meadow_label:=label(env,"Grass color variation  %d%%"%int(meadow.value),Color("f4d779"),13)
 env.add_child(meadow)
 meadow.scrollable=false
 meadow.value_changed.connect(func(amount):
  meadow_label.text="Grass color variation  %d%%"%int(amount)
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_meadow_amount(amount*.01))
 var stats_button := action(env,"STATS: ON")
 stats_button.disabled=false
 stats_button.tooltip_text=""
 stats_button.pressed.connect(func(): stats.modulate.a=0.0 if stats.modulate.a>0 else 1.0; stats_button.text="STATS: ON" if stats.modulate.a>0 else "STATS: OFF")
 var sound_button:=action(env,"SOUND: ON")
 sound_button.pressed.connect(func():
  if is_instance_valid(view) and is_instance_valid(view.audio):
   view.audio.set_enabled(not view.audio.enabled)
   sound_button.text="SOUND: ON" if view.audio.enabled else "SOUND: OFF")
 var ranged_button:=action(env,"Ranged framing: ON" if preload("res://combat_camera.gd").ranged_preference else "Ranged framing: OFF")
 ranged_button.tooltip_text="";ranged_button.name="RangedFraming";ranged_button.disabled=false;ranged_button.toggle_mode=true;ranged_button.button_pressed=preload("res://combat_camera.gd").ranged_preference
 ranged_button.toggled.connect(func(value:bool):
  ranged_button.text="Ranged framing: ON" if value else "Ranged framing: OFF"
  if is_instance_valid(view) and is_instance_valid(view.combat_camera):view.combat_camera.set_enabled(value))
 var taa_button:=CheckButton.new();taa_button.name="CombatTAA";taa_button.text="TAA + ACTOR CLEANUP";taa_button.disabled=true;env.add_child(taa_button)
 taa_button.toggled.connect(set_actor_taa)
 var fsr_button:=CheckButton.new();fsr_button.name="CombatFSR";fsr_button.text="FSR 2.2 NATIVE AA";fsr_button.disabled=true;env.add_child(fsr_button)
 fsr_button.tooltip_text="Native resolution temporal antialiasing. No upscaling or actor cleanup mask."
 fsr_button.toggled.connect(set_native_fsr)
 var dlaa_button:=CheckButton.new();dlaa_button.name="CombatDLAA";dlaa_button.text="DLAA (unavailable)";dlaa_button.disabled=true;env.add_child(dlaa_button)
 dlaa_button.tooltip_text="Requires NVIDIA DLSS integration, which this engine build does not contain."
 var aa_button:=action(env,MSAA_LABELS[MSAA_MODES.find(msaa_preference)])
 aa_button.name="CombatMSAA";aa_button.disabled=false
 aa_button.pressed.connect(func():
  msaa_preference=MSAA_MODES[(MSAA_MODES.find(msaa_preference)+1)%MSAA_MODES.size()]
  set_native_fsr(false)
  aa_button.text=MSAA_LABELS[MSAA_MODES.find(msaa_preference)])
 env=extra_page
 var debug := VBoxContainer.new(); debug.visible=false; env.add_child(debug)
 var debug_button := action(env,"NATIVE DIAGNOSTICS",func(): debug.visible=not debug.visible)
 debug_button.tooltip_text=""
 for layer in ["Water","Grass","Trees"]:
  var toggle:=CheckButton.new(); toggle.text=layer; toggle.button_pressed=true; toggle.disabled=true; debug.add_child(toggle); layer_buttons.append(toggle)
  toggle.toggled.connect(func(enabled):
   if is_instance_valid(view) and is_instance_valid(view.outdoor_view): view.outdoor_view.get_node(layer).visible=enabled)
 var grass_choice:=OptionButton.new();grass_choice.name="GrassConstruction";grass_choice.tooltip_text="";debug.add_child(grass_choice)
 for method_name in preload("res://grass_constructions.gd").NAMES:grass_choice.add_item("Grass: "+method_name)
 grass_choice.item_selected.connect(func(index):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_grass_construction(index))
 var restored_button:=action(debug,"RESTORED FOUR-HABITAT COVER");restored_button.name="RestoredCoverExample";restored_button.tooltip_text=""
 restored_button.pressed.connect(func():
  view.outdoor_view.set_grass_construction(7);grass_choice.select(7);view.outdoor_view.set_grass_height(1.0)
  view.outdoor_view.get_node("Grass").set_representation(0);view.outdoor_view.get_node("Grass").set_detail(0);view.outdoor_view.get_node("Grass").set_shadows(1)
  find_child("RestoredCoverRepresentation",true,false).select(0);find_child("RestoredCoverDetail",true,false).select(0);find_child("RestoredCoverShadows",true,false).select(1)
  var height_control=find_child("GrassHeight",true,false)
  if height_control!=null:height_control.value=100
  view.combat_camera.manual();view.stop_rotation();view.camera.position=Vector3(-15,30,39.7942286);view.camera.look_at(Vector3(-15,0,7.7942286));view.camera.size=view.combat_camera.maximum_zoom_size(view.camera))
 var cover_representation:=OptionButton.new();cover_representation.name="RestoredCoverRepresentation";debug.add_child(cover_representation)
 for label in ["Grass: plant clumps (11 blades + seed heads)","Grass: individual blades (5 per clump)","Grass: individual blades (11 per clump)","Grass: clumps (7 blades + seed heads)","Grass: clumps (5 blades + seed heads)"]:cover_representation.add_item(label)
 cover_representation.tooltip_text=""
 cover_representation.item_selected.connect(func(index):
  if view.outdoor_view.grass_construction==7:view.outdoor_view.get_node("Grass").set_representation(index))
 var cover_status:=Label.new();cover_status.name="RestoredCoverStatus";cover_status.text="Select RESTORED FOUR-HABITAT COVER to compare";debug.add_child(cover_status)
 var cover_detail:=OptionButton.new();cover_detail.name="RestoredCoverDetail";debug.add_child(cover_detail)
 for name in ["Restored cover: original high detail","Restored cover: medium detail","Restored cover: low detail"]:cover_detail.add_item(name)
 cover_detail.item_selected.connect(func(index):
  if view.outdoor_view.grass_construction==7:view.outdoor_view.get_node("Grass").set_detail(index))
 var cover_shadows:=OptionButton.new();cover_shadows.name="RestoredCoverShadows";debug.add_child(cover_shadows)
 for name in ["Restored plant shadows: off","Restored plant shadows: simplified","Restored plant shadows: full"]:cover_shadows.add_item(name)
 cover_shadows.select(1)
 cover_shadows.item_selected.connect(func(index):
  if view.outdoor_view.grass_construction==7:view.outdoor_view.get_node("Grass").set_shadows(index))
 var fresh_button:=action(debug,"FRESH GPU GRASS EXAMPLE");fresh_button.name="FreshGrassExample"
 fresh_button.pressed.connect(func():
  if not is_instance_valid(view):return
  view.outdoor_view.set_grass_construction(6);grass_choice.select(6)
  view.outdoor_view.set_grass_height(1.0)
  var height_control=find_child("GrassHeight",true,false)
  if height_control!=null:height_control.value=100
  view.combat_camera.manual();view.stop_rotation();view.camera.size=12
  view.camera.position=Vector3(-15,30,39.7942286);view.camera.look_at(Vector3(-15,0,7.7942286)))
 action(debug,"LOWER GRASS INSPECTION VIEW",func():
  if not is_instance_valid(view):return
  view.combat_camera.manual();view.stop_rotation();view.camera.size=8
  view.camera.position=Vector3(-15,5,20);view.camera.look_at(Vector3(-15,0,7.7942286)))
 var freeze_grass:=CheckButton.new();freeze_grass.text="Freeze fresh grass wind";freeze_grass.name="FreshGrassFreeze";debug.add_child(freeze_grass)
 freeze_grass.toggled.connect(func(value):
  if is_instance_valid(view) and view.outdoor_view.grass_construction==6:view.outdoor_view.get_node("Grass").frozen=value)
 label(debug,"Fresh grass: green to dry gold",Color("aaa7b9"),9)
 var fresh_season:=HSlider.new();fresh_season.name="FreshGrassDryness";fresh_season.min_value=0;fresh_season.max_value=1;fresh_season.step=0.01;fresh_season.tooltip_text="";debug.add_child(fresh_season)
 fresh_season.value_changed.connect(func(value):
  if is_instance_valid(view) and view.outdoor_view.grass_construction==6:view.outdoor_view.get_node("Grass").season_mix=value)
 var hex_toggle:=CheckButton.new();hex_toggle.name="HexSurfaceTrial";hex_toggle.text="HEX TRANSITIONS TEST";debug.add_child(hex_toggle)
 hex_toggle.tooltip_text=""
 hex_toggle.toggled.connect(func(enabled):
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):
   view.outdoor_view.set_hex_trial(enabled);grass_choice.select(2))
 action(debug,"FOCUS HEX TEST",func():
  if is_instance_valid(view):
   view.combat_camera.manual();view.stop_rotation();view.camera.size=20
   view.camera.position=Vector3(-15,30,39.7942286);view.camera.look_at(Vector3(-15,0,7.7942286)))
 var default_height=preload("res://outdoor_view.gd").DEFAULT_GRASS_PERCENT
 var height_row:=HBoxContainer.new();debug.add_child(height_row)
 var height_label:=label(height_row,"HEIGHT %d%%"%default_height,Color("aaa7b9"),9);height_label.custom_minimum_size.x=100
 var height_slider:=HSlider.new();height_slider.name="GrassHeight";height_slider.min_value=25;height_slider.max_value=200;height_slider.step=5;height_slider.value=default_height;height_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;height_row.add_child(height_slider)
 height_slider.value_changed.connect(func(value):
  height_label.text="HEIGHT %d%%"%int(value)
  if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_grass_height(value/100.0))
 label(debug,"Native combat test\nSource snow - G076"+(" / V8 TEST" if OS.get_cmdline_user_args().has("--snow-v8") else " / GDScript"),Color("aaa7b9"),9)
 # Dense readable controls without shrinking the render viewport or adding blur passes.
 for control in menu_panel.find_children("*","Control",true,false):
  if control is Label or control is Button:
   control.add_theme_font_size_override("font_size",13)
  if control is Button:
   control.custom_minimum_size.y=22
   control.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
  if control is Label:
   control.custom_minimum_size.x=minf(control.custom_minimum_size.x,108)
  if control is OptionButton:
   control.custom_minimum_size.x=100;control.fit_to_longest_item=false;control.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  if control is BoxContainer:control.add_theme_constant_override("separation",4)
 var command_panel := PanelContainer.new(); layout.add_child(command_panel)
 var commands := HBoxContainer.new(); command_bar=commands; commands.add_theme_constant_override("separation",4); command_panel.add_child(commands)
 commands.add_theme_font_size_override("font_size",8)
 var movement := label(commands,"E W / S D / Z X  HEX MOVE",Color("a4e875"),9)
 movement.autowrap_mode=TextServer.AUTOWRAP_OFF
 aim_button=action(commands,"AIM",toggle_aim)
 action(commands,"WAIT")
 guard_button=action(commands,"GUARD",func():
  if manual_allowed() and view.controller.choose_guard():view.aim_only=false;view.refresh())
 guard_button.tooltip_text=""
 quick_button=action(commands,"QUICK COMMAND",func():
  if is_instance_valid(view):view.ai.enable_quick(Input.is_key_pressed(KEY_SHIFT)))
 quick_button.tooltip_text=""
 action(commands,"CAST")
 action(commands,"INVENTORY",func(): show_info(true))
 action(commands,"CHARACTER",func(): show_info(false))
 end_button=action(commands,"SPACE DONE",finish_turn)
 var spacer := Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; commands.add_child(spacer)
 return_button=action(commands,"ESC - MENU",escape_action)
 for child in commands.get_children():
  if child is Button: child.add_theme_font_size_override("font_size",8)
 banner.autowrap_mode=TextServer.AUTOWRAP_OFF; banner.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; banner.custom_minimum_size.y=16
 stats.autowrap_mode=TextServer.AUTOWRAP_OFF; stats.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; stats.custom_minimum_size.y=14
 escape_menu=preload("res://combat_video_menu.gd").new();escape_menu.hud=self;add_child(escape_menu)
 popup=AcceptDialog.new(); popup.title="Adventure Party"; popup.min_size=Vector2i(560,300); add_child(popup)

func environment_page(tabs:TabContainer,title:String)->VBoxContainer:
 var scroll:=ScrollContainer.new();scroll.name=title;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tabs.add_child(scroll)
 var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(box)
 return box

func set_native_fsr(value:bool)->void:
 if not is_instance_valid(view) or not is_instance_valid(view.outlines):return
 # Restore the ordinary native-resolution pipeline before selecting another AA.
 set_actor_taa(false)
 world.scaling_3d_scale=fsr_scale if value else 1.0
 world.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR2 if value else Viewport.SCALING_3D_MODE_BILINEAR
 world.msaa_3d=Viewport.MSAA_DISABLED if value else msaa_preference
 find_child("CombatFSR",true,false).set_pressed_no_signal(value)
 find_child("CombatFSR",true,false).text="FSR 2.2 NATIVE AA" if not value or is_equal_approx(fsr_scale,1.0) else "FSR 2.2 UPSCALING (%d%%)"%roundi(fsr_scale*100)
 find_child("CombatMSAA",true,false).text="MSAA: OFF (FSR)" if value else MSAA_LABELS[MSAA_MODES.find(msaa_preference)]

func set_actor_taa(value:bool)->void:
 if not is_instance_valid(view) or not is_instance_valid(view.outlines):return
 world.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
 world.scaling_3d_scale=1.0
 find_child("CombatFSR",true,false).set_pressed_no_signal(false)
 find_child("CombatTAA",true,false).set_pressed_no_signal(value)
 if taa_cleanup==null and value:
  taa_cleanup=preload("res://actor_taa_cleanup.gd").new()
  taa_cleanup.silhouette=view.outlines.viewport.get_texture().get_rid()
  taa_compositor=Compositor.new();taa_compositor.compositor_effects=[taa_cleanup];view.camera.compositor=taa_compositor
 if taa_cleanup!=null:taa_cleanup.enabled=value
 view.outlines.cleanup_falling=value
 world.msaa_3d=Viewport.MSAA_DISABLED if value else msaa_preference
 world.use_taa=value
 find_child("CombatMSAA",true,false).text=("MSAA: OFF (TAA)" if value else MSAA_LABELS[MSAA_MODES.find(msaa_preference)])

func toggle_environment()->void:
 environment_menu.visible=not environment_menu.visible
 if environment_menu.visible:environment_menu.move_to_front()
 else:
  var focus=get_viewport().gui_get_focus_owner()
  if focus!=null and environment_menu.is_ancestor_of(focus):focus.release_focus()

func sync_resolution() -> void:
 if not is_instance_valid(world): return
 # UI coordinates are stretched by the root Window. Render this embedded
 # battlefield at physical pixel density, then counter-scale its UI rectangle.
 var density := get_viewport().get_stretch_transform().get_scale()
 var reference_density:=maxf(1440.0/maxf(battlefield_area.size.x,1),900.0/maxf(battlefield_area.size.y,1))
 if legacy_render_floor:density=Vector2(maxf(reference_density,density.x),maxf(reference_density,density.y))
 frame.scale=Vector2.ONE/density
 frame.size=(battlefield_area.size*density).round()
 if is_instance_valid(banner): banner.size=Vector2(maxf(1,battlefield_area.size.x-20),24)
 if is_instance_valid(stats):
  stats.position=Vector2(10,battlefield_area.size.y-24)
  stats.size=Vector2(maxf(1,battlefield_area.size.x-20),20)

func bind(battlefield: Node) -> void:
 view=battlefield
 rain_overlay.view=view
 var wind_slider=find_child("WeatherWIND",true,false)
 if wind_slider:wind_slider.value=50
 sync_resolution()
 view.state_changed.connect(update_state)
 view.busy_changed.connect(func(_busy): update_state())
func manual_allowed() -> bool:
 return is_instance_valid(view) and view.ready_for_test and view.combat_started and not view.controller.busy and not view.ai.automated() and view.controller.state.phase!="finished"
func use_gate():
 if not manual_allowed():return
 var s=view.controller
 var error:=Gates.toggle(s.field,s.state.units,s.selected())
 if not error.is_empty():
  gate_button.text=error
  return
 s.ai_cost_cache.clear()
 view.visibility_key=""
 view.refresh()
 update_state()

func update_state() -> void:
 if not is_instance_valid(view) or not view.ready_for_test: return
 find_child("CombatTAA",true,false).disabled=false
 find_child("CombatFSR",true,false).disabled=false
 for toggle in layer_buttons: toggle.disabled=not is_instance_valid(view.outdoor_view)
 var s=view.controller; var unit: Dictionary=s.selected()
 if unit.is_empty(): return
 round_label.text="ROUND %d\n%s | %s" % [s.turns.round_number,unit.team.to_upper(),("QUICK" if unit.team=="friendly" else "ENEMY AI") if view.ai.automated() else "YOUR TURN"]
 banner.text=unit.combat.name+" - "+("ENCOUNTER FINISHED" if s.state.phase=="finished" else "ACTING" if s.busy else ("QUICK COMMAND" if unit.team=="friendly" else "ENEMY TURN") if view.ai.automated() else "YOUR TURN")
 details.text="%s\nHITPOINTS %d/%d\nAC %d   THAC0 %d\n%s\nMOVE %.1f / %.1f" % [unit.combat.name.to_upper(),unit.hp,unit.max_hp,unit.combat.ac,unit.combat.thaco,unit.combat.weapon.name.to_upper(),unit.move-unit.spent,unit.move]
 if unit.combat.get("ranged")!=null: details.text+="\nARROWS %d\nSHOTS LEFT %d" % [unit.ammo,unit.shots_remaining]
 else:details.text+="\nATTACKS LEFT %d" % unit.attacks_remaining
 results.text=s.last_result.to_upper()
 end_button.text="SPACE DONE" if view.combat_started else "SPACE START COMBAT"
 end_button.disabled=view.combat_started and not manual_allowed(); aim_button.disabled=not manual_allowed()
 if not view.combat_started:banner.text="F3 ENVIRONMENT - PRESS SPACE TO START COMBAT";round_label.text="ENVIRONMENT SETUP"
 var gate:=Gates.nearby(s.field,unit)
 gate_button.visible=not gate.is_empty()
 gate_button.disabled=not manual_allowed()
 gate_button.text="F  CLOSE GATE" if gate.get("open",false) else "F  OPEN GATE"
 guard_button.disabled=not manual_allowed() or not s.can_guard()
 quick_button.disabled=not manual_allowed() or unit.team!="friendly"
 return_button.text="ESC - MENU"
 aim_button.text="AIM: ON" if view.aim_only else "AIM"
func escape_action() -> void:
 if popup.visible:popup.hide();return
 environment_menu.hide()
 escape_menu.set_open(not escape_menu.visible)
func toggle_aim() -> void:
 if not manual_allowed(): return
 view.aim_only=not view.aim_only; view.refresh()
func finish_turn() -> void:
 if is_instance_valid(view) and view.ready_for_test and not view.combat_started:view.start_combat();return
 if manual_allowed(): view.aim_only=false; view.end_turn()
func show_info(inventory: bool) -> void:
 if not is_instance_valid(view) or not view.ready_for_test: return
 var unit: Dictionary=view.controller.selected()
 if is_instance_valid(inventory_controls):
  popup.remove_child(inventory_controls);inventory_controls.queue_free()
 var content := ""
 if inventory:
  for item in unit.combat.inventory: content+="%s x%d%s\n" % [item.name,unit.ammo if item.type=="Ammo" else item.qty," [EQUIPPED]" if item.equipped else ""]

 else: content=details.text+"\n\nFull character sheet is not migrated yet."
 popup.dialog_text=content
 if inventory:
  popup.dialog_text=""
  inventory_controls=VBoxContainer.new();popup.add_child(inventory_controls)
  label(inventory_controls,content)
  label(inventory_controls,"CHANGE HELD WEAPON")
  for item in unit.combat.inventory:
   if item.slot!="weapon" or item.type=="Ammo":continue
   var id: String=item.catalogItemId
   var button:=action(inventory_controls,item.name+ (" [EQUIPPED]" if item.equipped else ""),func():
    if manual_allowed() and view.switch_weapon(id):show_info(true))
   button.disabled=not manual_allowed() or not view.controller.can_switch_weapon(id)
 popup.popup_centered(Vector2i(620,400))
func _input(event: InputEvent) -> void:
 if not visible or not event is InputEventKey or not event.pressed or event.echo: return
 if escape_menu.visible:
  if event.keycode==KEY_ESCAPE:escape_menu.set_open(false)
  get_viewport().set_input_as_handled();return
 if event.keycode==KEY_F3 or event.physical_keycode==KEY_F3:
  toggle_environment();get_viewport().set_input_as_handled();return
 if environment_menu.visible:
  if event.keycode==KEY_ESCAPE:toggle_environment()
  if event.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_Q,KEY_I,KEY_C,KEY_A,KEY_D,KEY_W,KEY_E,KEY_S,KEY_Z,KEY_X]:get_viewport().set_input_as_handled()
  return
 if event.keycode==KEY_ESCAPE:
  escape_action();get_viewport().set_input_as_handled();return
 if event.keycode==KEY_Q and not event.alt_pressed and not event.meta_pressed:
  var focus:=get_viewport().gui_get_focus_owner()
  if focus is LineEdit or focus is TextEdit:return
  if event.ctrl_pressed and event.shift_pressed:return
  if is_instance_valid(view) and view.ready_for_test and view.ai.enable_quick(event.ctrl_pressed):popup.hide()
  get_viewport().set_input_as_handled();return
 if popup.visible: return
 if event.keycode==KEY_F and gate_button.visible:
  use_gate();get_viewport().set_input_as_handled();return
 if event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
  var focus=get_viewport().gui_get_focus_owner()
  if focus is LineEdit or focus is TextEdit:return
  if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:return
  if is_instance_valid(view):view.rotate_view(-1 if event.keycode==KEY_BRACKETLEFT else 1)
  get_viewport().set_input_as_handled();return
 if event.keycode==KEY_I: show_info(true)
 elif event.keycode==KEY_C: show_info(false)
 elif event.keycode==KEY_A: toggle_aim()
 elif event.keycode==KEY_SPACE: finish_turn()

 else:
  var directions := {KEY_D:Vector2i(1,0),KEY_W:Vector2i(1,-1),KEY_E:Vector2i(0,-1),KEY_S:Vector2i(-1,0),KEY_Z:Vector2i(-1,1),KEY_X:Vector2i(0,1)}
  if not directions.has(event.keycode) or not manual_allowed(): return
  if view.aim_only: get_viewport().set_input_as_handled(); return
  var unit: Dictionary=view.controller.selected()
  var cell: Vector2i=Vector2i(unit.x,unit.y)+directions[event.keycode]
  for target in view.controller.state.units:
   if Vector2i(target.x,target.y)==cell and view.controller.can_attack(target): view.attack_selected(target.id); get_viewport().set_input_as_handled(); return
  view.move_selected(cell)
 get_viewport().set_input_as_handled()
var elevation_slider:HSlider
var elevation_label:Label
func _process(delta: float) -> void:
 if elevation_slider.is_visible_in_tree() and is_instance_valid(view) and view.ready_for_test:
  var degrees:float=view.combat_camera.elevation_degrees()
  elevation_slider.set_value_no_signal(degrees)
  elevation_label.text="Camera elevation  %.3f\u00b0"%degrees
 var available:bool=is_instance_valid(view) and is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.snow_system) and view.outdoor_view.snow_system.ready_field
 var status=find_child("SnowStatus",true,false)
 if status:status.text="SNOW READY" if available else "PREPARING SNOW..."
 if status and available and view.outdoor_view.snow_system.gpu_trial!=null:status.text="BASELINE SNOW" if preload("res://snow_backend.gd").baseline_enabled() else "GPU SNOW TRIAL"
 var slider=find_child("WeatherSNOW",true,false)
 if slider:slider.editable=available
 for button in get_tree().get_nodes_in_group("snow_controls"):button.disabled=not available
 var hex_control=find_child("HexSurfaceTrial",true,false)
 if hex_control and is_instance_valid(view) and is_instance_valid(view.outdoor_view):hex_control.set_pressed_no_signal(view.outdoor_view.hex_trial_enabled)
 elapsed+=delta
 if elapsed<0.5 or not is_instance_valid(stats): return
 elapsed=0
 var cover_choice=find_child("RestoredCoverRepresentation",true,false)
 var cover_status=find_child("RestoredCoverStatus",true,false)
 if cover_choice and is_instance_valid(view) and is_instance_valid(view.outdoor_view):
  var active=view.outdoor_view.grass_construction==7
  var cover=view.outdoor_view.get_node("Grass")
  cover_choice.disabled=not active or not cover.setup_complete
  if active:
   cover_choice.select(cover.representation)
   cover_status.text=("Ready: %s plants | built in %.1fs" % [cover.instance_total,cover.setup_ms/1000.0]) if cover.setup_complete else "Preparing grass comparison..."
  else:cover_status.text="Select RESTORED FOUR-HABITAT COVER to compare"
 stats.text="FPS %.0f | DRAW CALLS %d | OBJECTS %d" % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.OBJECT_COUNT)]


func set_daylight_time(value:float)->void:
 if not is_instance_valid(view) or not is_instance_valid(view.lighting):return
 var hour:=fposmod(value,24.0)
 find_child("MeadowLighting",true,false).set_pressed_no_signal(false)
 view.lighting.set_meadow_reference(false)
 view.lighting.set_conditions(hour,view.lighting.cloud_cover)
 find_child("DaylightTime",true,false).set_value_no_signal(hour)
 var minutes:=int(round(hour*60.0))%1440
 find_child("TimeLabel",true,false).text="TIME %02d:%02d"%[minutes/60,minutes%60]

func show_attack_log()->void:
 if not is_instance_valid(view) or not view.ready_for_test:return
 var dialog:=AcceptDialog.new();dialog.title="Attack Log - select text or Copy All";dialog.exclusive=true
 add_child(dialog)
 var box:=VBoxContainer.new();dialog.add_child(box)
 var editor:=TextEdit.new();editor.editable=false;editor.name="AttackLogText"
 editor.custom_minimum_size=Vector2(720,400);editor.size_flags_vertical=Control.SIZE_EXPAND_FILL
 var font:=SystemFont.new();font.font_names=PackedStringArray(["Consolas","Courier New"])
 editor.add_theme_font_override("font",font);editor.add_theme_font_size_override("font_size",14)
 editor.text=view.controller.attack_log.text();box.add_child(editor)
 action(box,"Refresh",func():editor.text=view.controller.attack_log.text())
 action(box,"Copy All",func():
  editor.text=view.controller.attack_log.text()
  DisplayServer.clipboard_set(editor.text))
 dialog.confirmed.connect(dialog.queue_free);dialog.canceled.connect(dialog.queue_free)
 dialog.popup_centered_clamped(Vector2i(800,520),0.9)
