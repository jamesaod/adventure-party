extends SceneTree
var actor
var layers
var units:Array=[]
var gait:String='Idle'
var elapsed:float=0.0
var speed:float=1.0
var natural:bool=true
var playing:bool=true
var turning:float=0.0
var turn_time:float=0.0
var turn_start:float=0.0
var world:Node3D
var camera:Camera3D
var label:Label
func _initialize()->void:call_deferred('start')
func start()->void:
 root.title='Adventure Party — Native Godot Movement Lab'
 root.size=Vector2i(1200,800)
 world=Node3D.new();root.add_child(world)
 var environment:=WorldEnvironment.new();environment.environment=Environment.new()
 environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color('#26333c')
 environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=0.65
 world.add_child(environment)
 var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-45,-30,0);light.light_energy=1.5;world.add_child(light)
 var ground:=MeshInstance3D.new();var mesh:=PlaneMesh.new();mesh.size=Vector2(12,12);ground.mesh=mesh
 var material:=StandardMaterial3D.new();material.albedo_color=Color('#45545b');ground.material_override=material;world.add_child(ground)
 camera=Camera3D.new();world.add_child(camera);camera.position=Vector3(1.0,0.8,1.4);camera.look_at(Vector3(0,0.48,0));camera.current=true;camera.fov=35
 var canvas:=CanvasLayer.new();root.add_child(canvas)
 var panel:=VBoxContainer.new();panel.position=Vector2(18,18);canvas.add_child(panel)
 label=Label.new();label.text='Native Godot • saved MOB equipment';panel.add_child(label)
 var models:=OptionButton.new();models.add_item('Orc Warrior');models.add_item('Elf Archer');panel.add_child(models);models.item_selected.connect(select_model)
 var modes:=HBoxContainer.new();panel.add_child(modes)
 for mode in ['Idle','Walk','Jog','Run']:
  var button:=Button.new();button.text=mode;modes.add_child(button);button.pressed.connect(func():gait=mode;elapsed=0.0)
 var turns:=HBoxContainer.new();panel.add_child(turns)
 for direction in [-1,1]:
  var button:=Button.new();button.text='Turn left 90°' if direction==-1 else 'Turn right 90°';turns.add_child(button);button.pressed.connect(func():begin_turn(direction))
 var toggle:=CheckButton.new();toggle.text='Moving weapon / shield arms';toggle.button_pressed=true;panel.add_child(toggle);toggle.toggled.connect(func(value):natural=value)
 var pause:=CheckButton.new();pause.text='Pause';panel.add_child(pause);pause.toggled.connect(func(value):playing=not value)
 var slider:=HSlider.new();slider.min_value=0.25;slider.max_value=2.0;slider.step=0.05;slider.value=1.0;slider.custom_minimum_size=Vector2(250,25);panel.add_child(slider);slider.value_changed.connect(func(value):speed=value)
 var note:=Label.new();note.text='Speed: 0.25–2× • mouse wheel: zoom\nJog = Run01 • Run = Sprint01\nArm layer preserves locomotion torso and head';panel.add_child(note)
 var manifest=JSON.parse_string(FileAccess.get_file_as_string('res://generated/movement-lab/manifest.json'));units=manifest.units
 select_model(0)
 if '--test' in OS.get_cmdline_user_args():call_deferred('test_lab')
func select_model(index:int)->void:
 if actor!=null:world.remove_child(actor);actor.queue_free()
 var loaded:Dictionary=preload('res://workshop_assets.gd').open_definition(units[index].duplicate(true),ProjectSettings.globalize_path('res://generated/movement-lab'))
 actor=preload('res://actor.gd').new();actor.workshop_preview=true;world.add_child(actor);actor.setup(loaded.scene,loaded.definition,0);actor.paused=true
 var info:Dictionary=loaded.definition.movementLabEquipment
 label.text='Native Godot • saved MOB equipment'
 for slot in ['main','shield']:
  var entry:Dictionary=info[slot]
  label.text+='\n%s · %s%% · %s' % [entry.label,str(entry.fit.sizePercent),entry.source]
 layers=preload('res://movement_animation_layers.gd').new();layers.setup(actor);elapsed=0;turning=0;layers.sample(gait,0,natural)
func begin_turn(direction:int)->void:
 if turning!=0:return
 turning=float(direction);turn_time=0;turn_start=actor.rotation.y
func _process(delta:float)->bool:
 if actor==null or not playing:return false
 elapsed+=delta*speed
 if turning!=0:
  turn_time+=delta*speed
  var key:String='Left' if turning<0 else 'Right'
  var duration:float=layers.length(key)
  layers.sample(key,minf(turn_time,duration-0.0001),natural,true)
  actor.rotation.y=turn_start-turning*PI/2*smoothstep(0,1,minf(turn_time/duration,1))
  if turn_time>=duration:turning=0
 else:layers.sample(gait,elapsed,natural)
 return false
func _input(event:InputEvent)->void:
 if event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:camera.position*=0.9
  if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:camera.position*=1.1
func test_lab()->void:
 playing=false
 for index in 2:
  select_model(index)
  assert(actor.equipment.size()>=2,'Weapon and shield must be attached')
  for key in ['Idle','Walk','Jog','Run','Left','Right']:
   assert(layers.length(key)>0)
   layers.sample(key,0,true);var first=actor.pose_signature()
   layers.sample(key,layers.length(key)*0.35,true);var second=actor.pose_signature()
   assert(first!=second,'Clip must move: '+key)
   for mount in actor.equipment.values():
    var expected:Transform3D=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit
    assert(mount.root.global_transform.is_equal_approx(expected),'Equipment must retain saved socket position, rotation and scale')
   var p:Vector3=actor.to_local(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(layers.hips).origin))
   assert(Vector2(p.x,p.z).length()<0.001,'Actor must remain centered')
  gait='Walk';playing=true
  begin_turn(-1);_process(layers.length('Left')+0.01)
  assert(turning==0 and absf(actor.rotation.y-PI/2)<0.001,'Left turn must finish at 90 degrees')
  begin_turn(1);_process(layers.length('Right')+0.01)
  assert(turning==0 and absf(actor.rotation.y)<0.001,'Right turn must restore heading')
  _process(0.1);assert(actor.player.current_animation==actor.definition.movementLab.Walk,'Must resume selected gait')
  playing=false
  print('MOVEMENT_LAB_MODEL_PASS ',units[index].id)
 select_model(0)
 await process_frame
 await process_frame
 root.get_texture().get_image().save_png(ProjectSettings.globalize_path('user://movement-lab.png'))
 print('MOVEMENT_LAB_PASS screenshot=',ProjectSettings.globalize_path('user://movement-lab.png'))
 quit()


