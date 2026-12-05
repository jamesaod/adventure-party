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
var snow_gauge:Control
var stats_overlay: Control
var end_button: Button
var aim_button: Button
var quick_button: Button
var guard_button: Button
var return_button: Button
var popup: AcceptDialog
var inventory_controls: VBoxContainer
var elapsed := 0.0
var rain_overlay:Control
var layer_buttons: Array[CheckButton]=[]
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
	else: b.disabled=true; b.tooltip_text="Not yet migrated to native combat."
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
	label(title,"ADVENTURE PARTY â€” AD&D 2ND EDITION RULES TEST",Color("72e6ed"),10)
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
	world=SubViewport.new(); world.own_world_3d=true; world.size=Vector2i(900,550); world.render_target_update_mode=SubViewport.UPDATE_ALWAYS; world.msaa_3d=Viewport.MSAA_DISABLED; world.use_taa=true; frame.add_child(world)
	rain_overlay=preload("res://rain_overlay.gd").new();rain_overlay.name="RainOverlay";rain_overlay.view=view;battlefield_area.add_child(rain_overlay);rain_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner=label(battlefield_area,"PREPARING BATTLEFIELD",Color("85b7ff"),14)
	banner.z_index=2; banner.position=Vector2(10,10); banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stats=label(battlefield_area,"",Color("b2d8bc"),10)
	stats.z_index=2; stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); stats.position=Vector2(10,-24); stats.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stats_overlay=preload("res://combat_stats_overlay.gd").new()
	stats_overlay.world=world
	battlefield_area.add_child(stats_overlay)
	if preload("res://snow_backend.gd").baseline_enabled():
		snow_gauge=preload("res://world_snow_gauge.gd").new();battlefield_area.add_child(snow_gauge)
	var side := VBoxContainer.new(); side.name="CombatSidebar"; side.custom_minimum_size.x=300; side.size_flags_vertical=Control.SIZE_EXPAND_FILL; body.add_child(side)
	var summary := panel(side)
	summary.get_parent().name="UnitSummary"
	summary.get_parent().size_flags_vertical=Control.SIZE_FILL
	summary.get_parent().custom_minimum_size.y=220
	summary.get_parent().clip_contents=true
	details=label(summary,"",Color("a4e875"),13); details.max_lines_visible=8
	results=label(summary,"",Color("f4d779"),10); results.max_lines_visible=4; results.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var env_scroll := ScrollContainer.new(); env_scroll.name="EnvironmentScroll"; env_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; env_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; side.add_child(env_scroll)
	var env := panel(env_scroll); env.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL; env.get_parent().size_flags_vertical=Control.SIZE_FILL
	env.add_theme_constant_override("separation",3)
	label(env,"ENVIRONMENT / TEST",Color("72e6ed"),11)
	var tools := HBoxContainer.new(); env.add_child(tools)
	action(tools,"GOD TOOL"); action(tools,"BREAK: TORN")
	action(env,"RESET TREES")
	var season_row := HBoxContainer.new(); env.add_child(season_row)
	label(season_row,"SEASON",Color("f4d779"),10).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var season := OptionButton.new(); season.name="TreeSeason"; season.add_item("Summer"); season.add_item("Fall"); season.add_item("Winter"); season.tooltip_text="Seasonal trees and solar elevation."; season.item_selected.connect(func(index:int):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):
			view.outdoor_view.set_season(season.get_item_text(index))
			view.lighting.set_conditions(view.lighting.hour,view.lighting.cloud_cover,season.get_item_text(index))
	); season_row.add_child(season)
	var lighting_compare:=CheckButton.new();lighting_compare.name="MeadowLighting";lighting_compare.text="FIXED REFERENCE LIGHTING";lighting_compare.button_pressed=true;env.add_child(lighting_compare)
	lighting_compare.tooltip_text="Fixed comparison sun and ambient light. Adjusting time switches to time-of-day lighting; re-enable this to restore the reference."
	lighting_compare.toggled.connect(func(enabled):
		if is_instance_valid(view):view.lighting.set_meadow_reference(enabled))
	var time_row := HBoxContainer.new(); env.add_child(time_row)
	var time_label := label(time_row,"TIME 12:00",Color("f4d779"),9)
	time_label.name="TimeLabel"; time_label.autowrap_mode=TextServer.AUTOWRAP_OFF; time_label.custom_minimum_size.x=100
	var time_slider := HSlider.new(); time_slider.max_value=24; time_slider.value=12; time_slider.step=0.25; time_slider.editable=true; time_slider.name="DaylightTime"; time_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; time_row.add_child(time_slider)
	time_slider.tooltip_text="24-hour clock in 15-minute steps. Adjusting this disables fixed reference lighting."
	time_slider.value_changed.connect(set_daylight_time)
	var time_presets:=HBoxContainer.new();env.add_child(time_presets)
	for preset in [["06:00",6.0],["NOON",12.0],["18:00",18.0],["MIDNIGHT",0.0]]:
		var time_button:=action(time_presets,preset[0]);time_button.name="TimePreset"+str(int(preset[1]))
		time_button.pressed.connect(func():set_daylight_time(preset[1]))
	label(env,"N      NE      E      SE",Color("72e6ed"),10)
	label(env,"MAP FACING",Color("aaa7b9"),9)
	var snow_status:=label(env,"PREPARING SNOWâ€¦",Color("d9c982"),9);snow_status.name="SnowStatus"
	for weather in ["SNOW","RAIN","CLOUDINESS","WIND"]:
		var weather_row := HBoxContainer.new(); env.add_child(weather_row)
		var weather_label := label(weather_row,weather,Color("72e6ed"),9)
		weather_label.autowrap_mode=TextServer.AUTOWRAP_OFF; weather_label.custom_minimum_size.x=94
		var slider := HSlider.new(); slider.max_value=100; slider.editable=false; slider.tooltip_text="Environmental simulation has not been migrated."; slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; weather_row.add_child(slider)
		var amount := label(weather_row,"0%",Color("72e6ed"),9); amount.autowrap_mode=TextServer.AUTOWRAP_OFF; amount.custom_minimum_size.x=40; amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if weather=="SNOW":
			slider.name="WeatherSNOW";slider.max_value=300;slider.editable=false;slider.tooltip_text="Persistent snowfall and worker-thread ground accumulation."
			slider.value_changed.connect(func(value:float):
				amount.text="%d%%"%int(value)
				if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.intensity=value/100.0
			)
		if weather in ["RAIN","WIND"]:
			slider.name="Weather"+weather;slider.editable=true;slider.tooltip_text="Rainfall and wind: independent of cloud cover. Wet soil dries gradually after rain stops."
			slider.value_changed.connect(func(value:float):
				amount.text="%d%%"%int(value)
				if weather=="RAIN":
					rain_overlay.intensity=value/100.0
					if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_rain(value/100.0)
				else:
					rain_overlay.wind=value/100.0
					if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_wind(value/100.0)
			)
		if weather=="CLOUDINESS":
			slider.name="DaylightClouds";slider.editable=true;slider.tooltip_text="Cloud cover changes direct sunlight and diffuse sky illumination."
			slider.value_changed.connect(func(value:float):
				amount.text="%d%%"%int(value)
				if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.set_conditions(view.lighting.hour,value/100.0)
			)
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
	object_choice.tooltip_text="Switch object accumulation method while retaining the snowfall history. Current test: bare maples."
	env.add_child(object_choice)
	object_choice.item_selected.connect(func(index:int):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.object_snow):view.outdoor_view.object_snow.select(index))
	var snowfall_style:=OptionButton.new();snowfall_style.name="SnowfallAppearance"
	for label in ["Snow: Original", "Snow: Gentle", "Snow: Steady", "Snow: Wind-driven"]:snowfall_style.add_item(label)
	snowfall_style.select(2);snowfall_style.tooltip_text="Particle appearance only; accumulation rate remains controlled by the snow slider."
	env.add_child(snowfall_style)
	snowfall_style.item_selected.connect(func(index:int):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.set_snowfall_style(index))
	var flakes_toggle:=CheckButton.new();flakes_toggle.text="FALLING FLAKES";flakes_toggle.button_pressed=true;env.add_child(flakes_toggle)
	flakes_toggle.toggled.connect(func(value:bool):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.snow_system.show_flakes=value)
	var stats_button := action(env,"STATS: ON")
	stats_button.disabled=false
	stats_button.tooltip_text="Native FPS, draw calls and object count. Hold F2 for CPU/GPU diagnostics."
	stats_button.pressed.connect(func(): stats.modulate.a=0.0 if stats.modulate.a>0 else 1.0; stats_button.text="STATS: ON" if stats.modulate.a>0 else "STATS: OFF")
	var sound_button:=action(env,"SOUND: ON")
	sound_button.pressed.connect(func():
		if is_instance_valid(view) and is_instance_valid(view.audio):
			view.audio.set_enabled(not view.audio.enabled)
			sound_button.text="SOUND: ON" if view.audio.enabled else "SOUND: OFF")
	var ranged_button:=action(env,"Ranged framing: ON" if preload("res://combat_camera.gd").ranged_preference else "Ranged framing: OFF")
	ranged_button.tooltip_text="Frame attacker and target together; restore zoom on the next actor.";ranged_button.name="RangedFraming";ranged_button.disabled=false;ranged_button.toggle_mode=true;ranged_button.button_pressed=preload("res://combat_camera.gd").ranged_preference
	ranged_button.toggled.connect(func(value:bool):
		ranged_button.text="Ranged framing: ON" if value else "Ranged framing: OFF"
		if is_instance_valid(view) and is_instance_valid(view.combat_camera):view.combat_camera.set_enabled(value))
	var rotate := HBoxContainer.new(); env.add_child(rotate)
	action(rotate,"ROTATE LEFT",func(): if is_instance_valid(view): view.rotate_view(-1))
	action(rotate,"ROTATE RIGHT",func(): if is_instance_valid(view): view.rotate_view(1))
	var debug := VBoxContainer.new(); debug.visible=false; env.add_child(debug)
	var debug_button := action(env,"NATIVE DIAGNOSTICS",func(): debug.visible=not debug.visible)
	debug_button.tooltip_text="Native renderer layer switches and build information"
	for layer in ["Water","Grass","Trees"]:
		var toggle:=CheckButton.new(); toggle.text=layer; toggle.button_pressed=true; toggle.disabled=true; debug.add_child(toggle); layer_buttons.append(toggle)
		toggle.toggled.connect(func(enabled):
			if is_instance_valid(view) and is_instance_valid(view.outdoor_view): view.outdoor_view.get_node(layer).visible=enabled)
	var grass_choice:=OptionButton.new();grass_choice.name="GrassConstruction";grass_choice.tooltip_text="Whole-map construction comparison. Same ground and shadow policy. Shell layers may take about 5 seconds to prepare. Hold F2 for timings.";debug.add_child(grass_choice)
	for method_name in preload("res://grass_constructions.gd").NAMES:grass_choice.add_item("Grass: "+method_name)
	grass_choice.item_selected.connect(func(index):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_grass_construction(index))
	var restored_button:=action(debug,"RESTORED FOUR-HABITAT COVER");restored_button.name="RestoredCoverExample";restored_button.tooltip_text="Original four-habitat plant meshes and blended ground in a bounded 40-world-unit review area. Full-detail plants, simplified shadows. Allow a few seconds to populate."
	restored_button.pressed.connect(func():
		view.outdoor_view.set_grass_construction(7);grass_choice.select(7);view.outdoor_view.set_grass_height(1.0)
		view.outdoor_view.get_node("Grass").set_representation(0);view.outdoor_view.get_node("Grass").set_detail(0);view.outdoor_view.get_node("Grass").set_shadows(1)
		find_child("RestoredCoverRepresentation",true,false).select(0);find_child("RestoredCoverDetail",true,false).select(0);find_child("RestoredCoverShadows",true,false).select(1)
		var height_control=find_child("GrassHeight",true,false)
		if height_control!=null:height_control.value=100
		view.combat_camera.manual();view.stop_rotation();view.camera.position=Vector3(-15,30,39.7942286);view.camera.look_at(Vector3(-15,0,7.7942286));view.camera.size=view.combat_camera.maximum_zoom_size(view.camera))
	var cover_representation:=OptionButton.new();cover_representation.name="RestoredCoverRepresentation";debug.add_child(cover_representation)
	for label in ["Grass: plant clumps (11 blades + seed heads)","Grass: individual blades (5 per clump)","Grass: individual blades (11 per clump)","Grass: clumps (7 blades + seed heads)","Grass: clumps (5 blades + seed heads)"]:cover_representation.add_item(label)
	cover_representation.tooltip_text="Clump options switch immediately and retain every seed head. Individual options rebuild grass. Companion plants stay fixed."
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
	var fresh_season:=HSlider.new();fresh_season.name="FreshGrassDryness";fresh_season.min_value=0;fresh_season.max_value=1;fresh_season.step=0.01;fresh_season.tooltip_text="Fresh field palette: green to dry gold";debug.add_child(fresh_season)
	fresh_season.value_changed.connect(func(value):
		if is_instance_valid(view) and view.outdoor_view.grass_construction==6:view.outdoor_view.get_node("Grass").season_mix=value)
	var hex_toggle:=CheckButton.new();hex_toggle.name="HexSurfaceTrial";hex_toggle.text="HEX TRANSITIONS TEST";debug.add_child(hex_toggle)
	hex_toggle.tooltip_text="Existing bare-patch soil on hex regions, with grass-free interiors and dense edges. On/off both use curved ribbons."
	hex_toggle.toggled.connect(func(enabled):
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):
			view.outdoor_view.set_hex_trial(enabled);grass_choice.select(2))
	action(debug,"FOCUS HEX TEST",func():
		if is_instance_valid(view):
			view.combat_camera.manual();view.stop_rotation();view.camera.size=20
			view.camera.position=Vector3(-15,30,39.7942286);view.camera.look_at(Vector3(-15,0,7.7942286)))
	var height_row:=HBoxContainer.new();debug.add_child(height_row)
	var height_label:=label(height_row,"HEIGHT 100%",Color("aaa7b9"),9);height_label.custom_minimum_size.x=100
	var height_slider:=HSlider.new();height_slider.name="GrassHeight";height_slider.min_value=25;height_slider.max_value=200;height_slider.step=5;height_slider.value=100;height_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;height_row.add_child(height_slider)
	height_slider.value_changed.connect(func(value):
		height_label.text="HEIGHT %d%%"%int(value)
		if is_instance_valid(view) and is_instance_valid(view.outdoor_view):view.outdoor_view.set_grass_height(value/100.0))
	label(debug,"Native combat test\nSource snow - G076"+(" / V8 TEST" if OS.get_cmdline_user_args().has("--snow-v8") else " / GDScript"),Color("aaa7b9"),9)
	# Compact only the environment controls; preserve the command bar and unit text.
	for control in env.find_children("*","Button",true,false):
		control.add_theme_font_size_override("font_size",9)
		control.custom_minimum_size.y=20
	var command_panel := PanelContainer.new(); layout.add_child(command_panel)
	var commands := HBoxContainer.new(); command_bar=commands; commands.add_theme_constant_override("separation",4); command_panel.add_child(commands)
	commands.add_theme_font_size_override("font_size",8)
	var movement := label(commands,"E W / S D / Z X  HEX MOVE",Color("a4e875"),9)
	movement.autowrap_mode=TextServer.AUTOWRAP_OFF
	aim_button=action(commands,"AIM",toggle_aim)
	action(commands,"WAIT")
	guard_button=action(commands,"GUARD",func():
		if manual_allowed() and view.controller.choose_guard():view.aim_only=false;view.refresh())
	guard_button.tooltip_text="Hold position and strike a newly entering enemy. Requires an equipped melee weapon in this native build."
	quick_button=action(commands,"QUICK COMMAND",func():
		if is_instance_valid(view):view.ai.enable_quick(Input.is_key_pressed(KEY_SHIFT)))
	quick_button.tooltip_text="Automate this friendly unit. Shift-click: all friendlies. Escape cancels all Quick units."
	action(commands,"CAST")
	action(commands,"INVENTORY",func(): show_info(true))
	action(commands,"CHARACTER",func(): show_info(false))
	end_button=action(commands,"SPACE DONE",finish_turn)
	var spacer := Control.new(); spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL; commands.add_child(spacer)
	return_button=action(commands,"ESC â€” RETURN",escape_action)
	for child in commands.get_children():
		if child is Button: child.add_theme_font_size_override("font_size",8)
	banner.autowrap_mode=TextServer.AUTOWRAP_OFF; banner.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; banner.custom_minimum_size.y=16
	stats.autowrap_mode=TextServer.AUTOWRAP_OFF; stats.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; stats.custom_minimum_size.y=14
	popup=AcceptDialog.new(); popup.title="Adventure Party"; popup.min_size=Vector2i(560,300); add_child(popup)

func sync_resolution() -> void:
	if not is_instance_valid(world): return
	# UI coordinates are stretched by the root Window. Render this embedded
	# battlefield at physical pixel density, then counter-scale its UI rectangle.
	var density := get_viewport().get_stretch_transform().get_scale()
	var reference_density:=maxf(1440.0/maxf(battlefield_area.size.x,1),900.0/maxf(battlefield_area.size.y,1))
	density=Vector2(maxf(reference_density,density.x),maxf(reference_density,density.y))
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
func update_state() -> void:
	if not is_instance_valid(view) or not view.ready_for_test: return
	for toggle in layer_buttons: toggle.disabled=not is_instance_valid(view.outdoor_view)
	var s=view.controller; var unit: Dictionary=s.selected()
	if unit.is_empty(): return
	round_label.text="ROUND %d\n%s â€¢ %s" % [s.turns.round_number,unit.team.to_upper(),("QUICK" if unit.team=="friendly" else "ENEMY AI") if view.ai.automated() else "YOUR TURN"]
	banner.text=unit.combat.name+" â€” "+("ENCOUNTER FINISHED" if s.state.phase=="finished" else "ACTING" if s.busy else ("QUICK COMMAND" if unit.team=="friendly" else "ENEMY TURN") if view.ai.automated() else "YOUR TURN")
	details.text="%s\nHITPOINTS %d/%d\nAC %d   THAC0 %d\n%s\nMOVE %.1f / %.1f" % [unit.combat.name.to_upper(),unit.hp,unit.max_hp,unit.combat.ac,unit.combat.thaco,unit.combat.weapon.name.to_upper(),unit.move-unit.spent,unit.move]
	if unit.combat.get("ranged")!=null: details.text+="\nARROWS %d\nSHOTS LEFT %d" % [unit.ammo,unit.shots_remaining]
	else:details.text+="\nATTACKS LEFT %d" % unit.attacks_remaining
	results.text=s.last_result.to_upper()
	end_button.text="SPACE DONE" if view.combat_started else "SPACE START COMBAT"
	end_button.disabled=view.combat_started and not manual_allowed(); aim_button.disabled=not manual_allowed()
	if not view.combat_started:banner.text="SET UP ENVIRONMENT - PRESS SPACE TO START COMBAT";round_label.text="ENVIRONMENT SETUP"
	guard_button.disabled=not manual_allowed() or not s.can_guard()
	quick_button.disabled=not manual_allowed() or unit.team!="friendly"
	return_button.text="ESC â€” CANCEL ALL QUICK" if not view.ai.quick_units.is_empty() else "ESC â€” RETURN"
	aim_button.text="AIM: ON" if view.aim_only else "AIM"
func escape_action() -> void:
	if is_instance_valid(view) and view.ai.cancel_quick():return
	if popup.visible:popup.hide();return
	if is_instance_valid(view) and view.aim_only:view.aim_only=false;view.refresh()
	else:return_requested.emit()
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
		for item in unit.combat.inventory: content+="%s Ã—%d%s\n" % [item.name,unit.ammo if item.type=="Ammo" else item.qty," [EQUIPPED]" if item.equipped else ""]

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
	if event.keycode==KEY_ESCAPE:
		escape_action();get_viewport().set_input_as_handled();return
	if event.keycode==KEY_Q and not event.alt_pressed and not event.meta_pressed:
		var focus:=get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:return
		if event.ctrl_pressed and event.shift_pressed:return
		if is_instance_valid(view) and view.ready_for_test and view.ai.enable_quick(event.ctrl_pressed):popup.hide()
		get_viewport().set_input_as_handled();return
	if popup.visible: return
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
func _process(delta: float) -> void:
	var available:bool=is_instance_valid(view) and is_instance_valid(view.outdoor_view) and is_instance_valid(view.outdoor_view.snow_system) and view.outdoor_view.snow_system.ready_field
	if is_instance_valid(snow_gauge):
		snow_gauge.system=view.outdoor_view.snow_system if available else null;snow_gauge.update_value()
	var status=find_child("SnowStatus",true,false)
	if status:status.text="SNOW READY" if available else "PREPARING SNOWâ€¦"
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
