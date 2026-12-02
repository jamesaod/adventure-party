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
var stats_overlay: Control
var end_button: Button
var aim_button: Button
var quick_button: Button
var guard_button: Button
var return_button: Button
var popup: AcceptDialog
var inventory_controls: VBoxContainer
var elapsed := 0.0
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
	label(title,"ADVENTURE PARTY — AD&D 2ND EDITION RULES TEST",Color("72e6ed"),10)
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
	world=SubViewport.new(); world.own_world_3d=true; world.size=Vector2i(900,550); world.render_target_update_mode=SubViewport.UPDATE_ALWAYS; world.msaa_3d=Viewport.MSAA_4X; frame.add_child(world)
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
	var time_row := HBoxContainer.new(); env.add_child(time_row)
	var time_label := label(time_row,"TIME 11:00",Color("f4d779"),9)
	time_label.name="TimeLabel"; time_label.autowrap_mode=TextServer.AUTOWRAP_OFF; time_label.custom_minimum_size.x=100
	var time_slider := HSlider.new(); time_slider.max_value=24; time_slider.value=11; time_slider.step=0.25; time_slider.editable=true; time_slider.name="DaylightTime"; time_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; time_row.add_child(time_slider)
	time_slider.value_changed.connect(func(value:float):
		var minutes:=int(round(value*60.0))%1440
		time_label.text="TIME %02d:%02d"%[minutes/60,minutes%60]
		if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.set_conditions(value,view.lighting.cloud_cover)
	)
	label(env,"N      NE      E      SE",Color("72e6ed"),10)
	label(env,"MAP FACING",Color("aaa7b9"),9)
	for weather in ["SNOW","RAIN","CLOUDINESS","WIND"]:
		var weather_row := HBoxContainer.new(); env.add_child(weather_row)
		var weather_label := label(weather_row,weather,Color("72e6ed"),9)
		weather_label.autowrap_mode=TextServer.AUTOWRAP_OFF; weather_label.custom_minimum_size.x=94
		var slider := HSlider.new(); slider.max_value=100; slider.editable=false; slider.tooltip_text="Environmental simulation has not been migrated."; slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL; weather_row.add_child(slider)
		var amount := label(weather_row,"0%",Color("72e6ed"),9); amount.autowrap_mode=TextServer.AUTOWRAP_OFF; amount.custom_minimum_size.x=27; amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		if weather=="CLOUDINESS":
			slider.name="DaylightClouds";slider.editable=true;slider.tooltip_text="Cloud cover changes direct sunlight and diffuse sky illumination."
			slider.value_changed.connect(func(value:float):
				amount.text="%d%%"%int(value)
				if is_instance_valid(view) and is_instance_valid(view.lighting):view.lighting.set_conditions(view.lighting.hour,value/100.0)
			)
	var snow := HBoxContainer.new(); env.add_child(snow)
	action(snow,"PAUSE SNOW"); action(snow,"CLEAR SNOW")
	var snow_depth := HBoxContainer.new(); env.add_child(snow_depth)
	action(snow_depth,"-3 INCHES"); action(snow_depth,"+3 INCHES")
	var stats_button := action(env,"STATS: ON")
	stats_button.disabled=false
	stats_button.tooltip_text="Native FPS, draw calls and object count. Hold F2 for CPU/GPU diagnostics."
	stats_button.pressed.connect(func(): stats.modulate.a=0.0 if stats.modulate.a>0 else 1.0; stats_button.text="STATS: ON" if stats.modulate.a>0 else "STATS: OFF")
	var sound_button:=action(env,"SOUND: ON")
	sound_button.pressed.connect(func():
		if is_instance_valid(view) and is_instance_valid(view.audio):
			view.audio.set_enabled(not view.audio.enabled)
			sound_button.text="SOUND: ON" if view.audio.enabled else "SOUND: OFF")
	action(env,"Ranged framing: OFF")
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
	label(debug,"Native combat test\nFive maple variants • Seasonal test • G062",Color("aaa7b9"),9)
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
	return_button=action(commands,"ESC — RETURN",escape_action)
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
	density=Vector2(maxf(1,density.x),maxf(1,density.y))
	frame.scale=Vector2.ONE/density
	frame.size=(battlefield_area.size*density).round()
	if is_instance_valid(banner): banner.size=Vector2(maxf(1,battlefield_area.size.x-20),24)
	if is_instance_valid(stats):
		stats.position=Vector2(10,battlefield_area.size.y-24)
		stats.size=Vector2(maxf(1,battlefield_area.size.x-20),20)

func bind(battlefield: Node) -> void:
	view=battlefield
	sync_resolution()
	view.state_changed.connect(update_state)
	view.busy_changed.connect(func(_busy): update_state())
func manual_allowed() -> bool:
	return is_instance_valid(view) and view.ready_for_test and not view.controller.busy and not view.ai.automated() and view.controller.state.phase!="finished"
func update_state() -> void:
	if not is_instance_valid(view) or not view.ready_for_test: return
	for toggle in layer_buttons: toggle.disabled=not is_instance_valid(view.outdoor_view)
	var s=view.controller; var unit: Dictionary=s.selected()
	if unit.is_empty(): return
	round_label.text="ROUND %d\n%s • %s" % [s.turns.round_number,unit.team.to_upper(),("QUICK" if unit.team=="friendly" else "ENEMY AI") if view.ai.automated() else "YOUR TURN"]
	banner.text=unit.combat.name+" — "+("ENCOUNTER FINISHED" if s.state.phase=="finished" else "ACTING" if s.busy else ("QUICK COMMAND" if unit.team=="friendly" else "ENEMY TURN") if view.ai.automated() else "YOUR TURN")
	details.text="%s\nHITPOINTS %d/%d\nAC %d   THAC0 %d\n%s\nMOVE %.1f / %.1f" % [unit.combat.name.to_upper(),unit.hp,unit.max_hp,unit.combat.ac,unit.combat.thaco,unit.combat.weapon.name.to_upper(),unit.move-unit.spent,unit.move]
	if unit.combat.get("ranged")!=null: details.text+="\nARROWS %d\nSHOTS LEFT %d" % [unit.ammo,unit.shots_remaining]
	else:details.text+="\nATTACKS LEFT %d" % unit.attacks_remaining
	results.text=s.last_result.to_upper()
	end_button.disabled=not manual_allowed(); aim_button.disabled=not manual_allowed()
	guard_button.disabled=not manual_allowed() or not s.can_guard()
	quick_button.disabled=not manual_allowed() or unit.team!="friendly"
	return_button.text="ESC — CANCEL ALL QUICK" if not view.ai.quick_units.is_empty() else "ESC — RETURN"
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
	if manual_allowed(): view.aim_only=false; view.end_turn()
func show_info(inventory: bool) -> void:
	if not is_instance_valid(view) or not view.ready_for_test: return
	var unit: Dictionary=view.controller.selected()
	if is_instance_valid(inventory_controls):
		popup.remove_child(inventory_controls);inventory_controls.queue_free()
	var content := ""
	if inventory:
		for item in unit.combat.inventory: content+="%s ×%d%s\n" % [item.name,unit.ammo if item.type=="Ammo" else item.qty," [EQUIPPED]" if item.equipped else ""]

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
	elapsed+=delta
	if elapsed<0.5 or not is_instance_valid(stats): return
	elapsed=0
	stats.text="FPS %.0f | DRAW CALLS %d | OBJECTS %d" % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.OBJECT_COUNT)]


