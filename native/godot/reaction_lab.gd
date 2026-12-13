extends Node3D
# Standalone rig; never changes saved MOBs or combat assignments.
const WEAPON_BLOCKS={"One-handed left":"Parry1H01_L","One-handed right":"Parry1H01_R","Dual wield":"ParryDW01","Two-handed":"Parry2H01","Polearm":"ParryPolearm01"}
var units:Array=[]
var actor
var camera:Camera3D
var current:="Idle01"
var clock:=0.0
var speed:=1.0
var playing:=true
var looping:=true
var upper_only:=false
var blend_enabled:=true
var source_pose:Array=[]
var blend_time:=1.0
var sequence:Array=[]
var sequence_left:=0.0
var lower:Array[int]=[]
var status:Label
var equipment_note:Label
var timeline:HSlider
var clip_choice:OptionButton
var pause:CheckButton
var blend_toggle:CheckButton
var yaw:=.45
var pitch:=.12
var distance:=2.6
var height:=1.0
func _ready():
 get_window().title="Reaction Animation Lab - RIG-03"
 get_viewport().msaa_3d=Viewport.MSAA_8X;get_viewport().use_taa=false
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("26333c");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.55;add_child(env)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,-35,0);sun.light_energy=1.5;sun.shadow_enabled=true;add_child(sun)
 var floor:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(30,30);floor.mesh=plane
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("46545c");mat.roughness=1;floor.material_override=mat;add_child(floor)
 camera=Camera3D.new();camera.fov=35;camera.current=true;add_child(camera)
 var canvas:=CanvasLayer.new();add_child(canvas)
 var panel:=PanelContainer.new();panel.position=Vector2(16,16);canvas.add_child(panel)
 var ui_theme:=Theme.new();ui_theme.default_font_size=13;panel.theme=ui_theme
 var fit_panel:=func():panel.size=Vector2(310,maxf(200,get_viewport().get_visible_rect().size.y-32))
 get_viewport().size_changed.connect(fit_panel);fit_panel.call()
 var skin:=StyleBoxFlat.new();skin.bg_color=Color(.06,.08,.11,.88);skin.set_content_margin_all(10);panel.add_theme_stylebox_override("panel",skin)
 var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;panel.add_child(scroll)
 var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_theme_constant_override("separation",5);scroll.add_child(box)
 label(box,"REACTIONS / SHIELD BLOCKS - RIG-03")
 label(box,"Standalone | full-size models | 8x MSAA")
 units=JSON.parse_string(FileAccess.get_file_as_string("res://generated/reaction-lab/manifest.json")).units
 var models:=OptionButton.new();box.add_child(models)
 for unit in units:models.add_item(unit.name)
 models.item_selected.connect(select_model)
 clip_choice=OptionButton.new();clip_choice.fit_to_longest_item=false;clip_choice.custom_minimum_size.x=285;box.add_child(clip_choice)
 clip_choice.item_selected.connect(func(index):play_clip(clip_choice.get_item_text(index)))
 var actions:=HBoxContainer.new();box.add_child(actions)
 button(actions,"Replay",func():play_clip(current))
 button(actions,"Idle",func():play_clip("Idle01"))
 pause=CheckButton.new();pause.text="Pause";box.add_child(pause);pause.toggled.connect(func(value):playing=not value)
 var loop:=CheckButton.new();loop.text="Loop clip";loop.button_pressed=true;box.add_child(loop);loop.toggled.connect(func(value):looping=value)
 var upper:=CheckButton.new();upper.text="Upper body only (idle legs)";box.add_child(upper);upper.toggled.connect(func(value):upper_only=value;source_pose.clear();sample_pose())
 var blend:=CheckButton.new();blend_toggle=blend;blend.text="Blend transitions (0.18 seconds)";blend.button_pressed=true;box.add_child(blend);blend.toggled.connect(func(value):blend_enabled=value;if_not_blending())
 button(box,"Shield hold > impact > idle",func():start_sequence(["BlockShield01 - Loop","BlockShield01 - Hit","Idle01"]))
 button(box,"Shield Hold Dmg 1 to Idle (blended)",func():start_shield_damage("CombatDamage01"))
 button(box,"Shield Hold Dmg 2 to Idle (blended)",func():start_shield_damage("CombatDamage02"))
 button(box,"Idle > damage 1 > idle",func():start_sequence(["Idle01","CombatDamage01","Idle01"]))
 button(box,"Idle > damage 2 > idle",func():start_sequence(["Idle01","CombatDamage02","Idle01"]))
 label(box,"Weapon block sequence (hold / impact / idle)")
 var blocks:=OptionButton.new();blocks.name="WeaponBlockSequence";box.add_child(blocks)
 for key in WEAPON_BLOCKS:blocks.add_item(key)
 blocks.select(2)
 button(box,"Play blended weapon block",func():start_weapon_block(WEAPON_BLOCKS[blocks.get_item_text(blocks.selected)]))
 label(box,"Weapon clips use the current test loadout.")
 var speed_label:=label(box,"Playback speed: 1.00x")
 var rate:=HSlider.new();rate.min_value=.1;rate.max_value=2;rate.step=.05;rate.value=1;box.add_child(rate);rate.value_changed.connect(func(value):speed=value;speed_label.text="Playback speed: %.2fx"%value)
 label(box,"Scrub (pauses playback)")
 timeline=HSlider.new();timeline.min_value=0;timeline.max_value=1;timeline.step=.001;box.add_child(timeline)
 timeline.value_changed.connect(func(value):sequence.clear();pause.button_pressed=true;clock=value*duration();source_pose.clear();sample_pose())
 status=label(box,"")
 button(box,"Front view",func():yaw=0;pitch=.1;update_camera())
 button(box,"Shield-side view",func():yaw=-PI*.5;pitch=.1;update_camera())
 button(box,"Reset camera",func():yaw=.45;pitch=.12;distance=2.6;update_camera())
 equipment_note=label(box,"");equipment_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;equipment_note.custom_minimum_size.x=285
 label(box,"Right-drag: orbit | Wheel: zoom\nTest loadouts do not change saved MOBs.")
 select_model(0)
 if "--reaction-lab-test" in OS.get_cmdline_user_args():call_deferred("test_lab")
func label(parent:Node,text:String)->Label:
 var n:=Label.new();n.text=text;parent.add_child(n);return n
func button(parent:Node,text:String,callback:Callable):
 var n:=Button.new();n.text=text;n.pressed.connect(callback);parent.add_child(n)
func select_model(index:int):
 sequence.clear();source_pose.clear()
 if is_instance_valid(actor):remove_child(actor);actor.queue_free()
 var directory:="res://generated/reaction-lab"
 if not OS.has_feature("editor"):directory=OS.get_executable_path().get_base_dir().path_join("reaction-assets")
 var loaded:=preload("res://workshop_assets.gd").open_definition(units[index].duplicate(true),directory)
 assert(not loaded.is_empty())
 actor=preload("res://actor.gd").new();add_child(actor);actor.setup(loaded.scene,loaded.definition,0,true)
 lower.clear()
 for bone in actor.skeleton.get_bone_count():
  var n:String=actor.skeleton.get_bone_name(bone).to_lower()
  if "hip" in n or "pelvis" in n or "leg" in n or "thigh" in n or "calf" in n or "foot" in n or "toe" in n:lower.append(bone)
 clip_choice.clear()
 for key in actor.definition.reactionLab:clip_choice.add_item(key)
 height=float(actor.definition.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 update_camera();choose("Idle01")
 equipment_note.text="Test equipment: "
 for slot in ["main","shield"]:
  var item:Dictionary=actor.definition.reactionLabEquipment[slot]
  equipment_note.text+="\n"+str(item.label)+" - "+str(item.source)
func play_clip(key:String):
 sequence.clear();pause.button_pressed=false;playing=true;choose(key)
func duration()->float:return actor.player.get_animation(actor.definition.reactionLab[current]).length
func pose()->Array:
 var values:Array=[]
 for bone in actor.skeleton.get_bone_count():values.append([actor.skeleton.get_bone_pose_position(bone),actor.skeleton.get_bone_pose_rotation(bone),actor.skeleton.get_bone_pose_scale(bone)])
 return values
func choose(key:String):
 if actor.player.current_animation!="" and blend_enabled:source_pose=pose()
 else:source_pose.clear()
 blend_time=0;clock=0;current=key
 for index in clip_choice.item_count:
  if clip_choice.get_item_text(index)==key:clip_choice.select(index)
 sample_pose()
func if_not_blending():
 if not blend_enabled:source_pose.clear();sample_pose()
func sample_pose():
 var base:Array=[]
 if upper_only:
  actor.player.play(actor.definition.reactionLab.Idle01);actor.player.seek(0,true);base=pose()
 actor.player.play(actor.definition.reactionLab[current]);actor.player.seek(clampf(clock,0,duration()-.00001),true)
 if upper_only:
  for bone in lower:
   actor.skeleton.set_bone_pose_position(bone,base[bone][0]);actor.skeleton.set_bone_pose_rotation(bone,base[bone][1]);actor.skeleton.set_bone_pose_scale(bone,base[bone][2])
 if not source_pose.is_empty() and blend_enabled:
  var weight:=smoothstep(0,.18,blend_time)
  for bone in source_pose.size():
   actor.skeleton.set_bone_pose_position(bone,source_pose[bone][0].lerp(actor.skeleton.get_bone_pose_position(bone),weight))
   actor.skeleton.set_bone_pose_rotation(bone,source_pose[bone][1].slerp(actor.skeleton.get_bone_pose_rotation(bone),weight))
   actor.skeleton.set_bone_pose_scale(bone,source_pose[bone][2].lerp(actor.skeleton.get_bone_pose_scale(bone),weight))
  if blend_time>=.18:source_pose.clear()
 actor.skeleton.force_update_all_bone_transforms()
 for mount in actor.equipment.values():mount.root.transform=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit
 timeline.set_value_no_signal(clock/maxf(duration(),.001))
 status.text="%s\n%.2f / %.2f seconds"%[current,clock,duration()]
func start_weapon_block(prefix:String):
 blend_toggle.button_pressed=true;blend_enabled=true
 start_sequence([prefix+" - Loop",prefix+" - Hit","Idle01"])
func start_shield_damage(clip:String):
 blend_toggle.button_pressed=true;blend_enabled=true
 start_sequence(["BlockShield01 - Loop",clip,"Idle01"])
func start_sequence(steps:Array):
 sequence=steps.duplicate();pause.button_pressed=false;playing=true;next_step()
func next_step():
 if sequence.is_empty():return
 choose(sequence.pop_front());sequence_left=1.2 if current=="Idle01" or current.ends_with(" - Loop") else duration()
func advance(delta:float):
 clock+=delta;blend_time+=delta
 if not sequence.is_empty():
  sequence_left-=delta
  if sequence_left<=0:next_step()
 if clock>=duration():
  if looping or not sequence.is_empty():clock=fposmod(clock,duration())
  else:clock=duration();playing=false;pause.set_pressed_no_signal(true)
 sample_pose()
func _process(delta:float):
 if is_instance_valid(actor) and playing:advance(delta*speed)
func update_camera():
 var target:=Vector3(0,height*.5,0)
 camera.position=target+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*height*distance;camera.look_at(target)
 camera.near=.01;camera.far=100
func _unhandled_input(event:InputEvent):
 if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):yaw-=event.relative.x*.008;pitch=clampf(pitch+event.relative.y*.008,-.2,1.2);update_camera()
 if event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:distance=maxf(1,distance*.9);update_camera()
  elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:distance=minf(6,distance*1.1);update_camera()
func test_lab():
 playing=false;blend_enabled=false
 for index in units.size():
  select_model(index)
  assert(actor.equipment.size()>=2 and lower.size()>=6)
  for key in actor.definition.reactionLab:
   choose(key);clock=duration()*.15;sample_pose();var first=actor.pose_signature()
   clock=duration()*.6;sample_pose();assert(first!=actor.pose_signature(),"Static clip: "+key)
   for mount in actor.equipment.values():assert(mount.root.global_transform.is_equal_approx(actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit))
  upper_only=true;choose("CombatDamage01");clock=.4;sample_pose();var mixed=pose()
  actor.player.play(actor.definition.reactionLab.Idle01);actor.player.seek(0,true)
  for bone in lower:assert(mixed[bone][1].is_equal_approx(actor.skeleton.get_bone_pose_rotation(bone)))
  upper_only=false;start_sequence(["BlockShield01 - Loop","BlockShield01 - Hit","Idle01"]);advance(1.21);assert(current=="BlockShield01 - Hit");advance(duration()+.01);assert(current=="Idle01");playing=false
  for damage in ["CombatDamage01","CombatDamage02"]:
   blend_toggle.button_pressed=false;blend_enabled=false
   start_shield_damage(damage)
   assert(blend_enabled and blend_toggle.button_pressed and current=="BlockShield01 - Loop")
   advance(1.0);var held=pose();advance(.21)
   assert(current==damage and not source_pose.is_empty() and blend_time==0)
   for bone in held.size():assert(held[bone][1].is_equal_approx(actor.skeleton.get_bone_pose_rotation(bone)),"Blend must begin at displayed shield pose")
   advance(.09);assert(not source_pose.is_empty())
   advance(duration());assert(current=="Idle01" and not source_pose.is_empty())
   advance(.2);assert(source_pose.is_empty())
   playing=false
  for prefix in WEAPON_BLOCKS.values():
   blend_toggle.button_pressed=false;blend_enabled=false
   start_weapon_block(prefix)
   assert(blend_enabled and current==prefix+" - Loop")
   advance(1.0);var held=pose();advance(.21)
   assert(current==prefix+" - Hit" and not source_pose.is_empty())
   for bone in held.size():assert(held[bone][1].is_equal_approx(actor.skeleton.get_bone_pose_rotation(bone)))
   advance(.09);assert(not source_pose.is_empty())
   advance(duration());assert(current=="Idle01" and not source_pose.is_empty())
   advance(.2);assert(source_pose.is_empty())
   playing=false
  blend_enabled=false
  print("REACTION_LAB_MODEL_PASS ",units[index].id," clips=",actor.definition.reactionLab.size())
 select_model(0);choose("BlockShield01 - Loop");clock=.35;source_pose.clear();sample_pose();playing=false
 await get_tree().process_frame;await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("user://reaction-lab.png")
 print("REACTION_LAB_PASS clips, equipment sockets, upper-body mask, shield sequence, both blended shield-to-damage sequences, five blended weapon-block sequences")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
