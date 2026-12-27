extends HBoxContainer
var data:Dictionary
var map:Dictionary
var cell:Vector2i
var facing:int
var steps:=0
var previous:=Vector2i.ZERO
var entering:=false
var patrol_cleared:=false
var doors:Dictionary={}
var opened:Dictionary={}
var camera:=Camera3D.new()
var world:=Node3D.new()
var motion:Tween
var status:=Label.new()
var message:=Label.new()
var mats:Dictionary={}
var scale_m:float
var eye:float
var app
const DIRS=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const KEYS={KEY_W:"forward",KEY_UP:"forward",KEY_S:"back",KEY_DOWN:"back",KEY_A:"west",KEY_D:"east",KEY_LEFT:"left",KEY_Q:"left",KEY_RIGHT:"right",KEY_E:"right",KEY_F:"door",KEY_ESCAPE:"exit"}

func texture(id:String)->Texture2D:
 var image:=Image.new()
 image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://exploration/"+id+".bin"))
 image.generate_mipmaps()
 return ImageTexture.create_from_image(image)

func block(parent:Node3D,pos:Vector3,dim:Vector3,id:String):
 var item:=MeshInstance3D.new()
 var mesh:=BoxMesh.new()
 mesh.size=dim
 item.mesh=mesh
 item.material_override=mats[id]
 parent.add_child(item)
 item.position=pos

func point(p:Vector2i,y:float)->Vector3:
 return Vector3(p.x*scale_m,y,p.y*scale_m)

func build():
 for id in ["wall","floor","door","wood-ceiling"]:
  var mat:=StandardMaterial3D.new()
  mat.albedo_texture=texture(id)
  if id=="wall":
   mat.normal_enabled=true
   mat.normal_texture=texture("wall-normal")
  mats[id]=mat
 var h:float=data.style.wallMetres
 var d:Dictionary=data.style.door
 for z in int(map.height):
  for x in int(map.width):
   var p:=Vector2i(x,z)
   if map.grid[z][x]=="#":
    block(world,point(p,h/2),Vector3(scale_m,h,scale_m),"wall")
   else:
    block(world,point(p,-.05),Vector3(scale_m,.1,scale_m),"floor")
    block(world,point(p,h+.05),Vector3(scale_m,.1,scale_m),"wood-ceiling")
 for door in map.doors:
  var p:=Vector2i(door.x,door.z)
  var frame:=Node3D.new()
  world.add_child(frame)
  frame.position=point(p,0)
  if door.axis=="x":frame.rotation.y=PI/2
  for side in [-1,1]:
   block(frame,Vector3(side*(d.width+d.frameWidth)/2,h/2,0),Vector3(d.frameWidth,h,d.frameDepth),"wood-ceiling")
  block(frame,Vector3(0,(h+d.height)/2,0),Vector3(d.width,h-d.height,d.frameDepth),"wood-ceiling")
  var pivot:=Node3D.new()
  frame.add_child(pivot)
  pivot.position.x=d.hingeX
  block(pivot,Vector3(d.width/2,d.height/2,0),Vector3(d.width,d.height,d.depth),"door")
  doors[p]=pivot
 var flame:=StandardMaterial3D.new()
 flame.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 flame.albedo_color=Color("ffdf80")
 mats.fire=flame
 for t in data.lights:
  var light:=OmniLight3D.new()
  world.add_child(light)
  light.position=Vector3(t.x,data.style.torch.height,t.z)
  light.light_color=Color("ffa64d")
  light.light_energy=2.4
  light.omni_range=data.style.torch.range
  light.shadow_enabled=true
  block(world,light.position-Vector3.UP*.38,Vector3(.09,.6,.09),"wood-ceiling")
  block(world,light.position,Vector3(.12,.24,.12),"fire")
 world.add_child(camera)
 camera.current=true
 var lamp:=OmniLight3D.new()
 camera.add_child(lamp)
 lamp.light_color=Color("ffdca1")
 lamp.light_energy=4
 lamp.omni_range=data.style.lantern.range
 lamp.shadow_enabled=true
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("c6b69b")
 env.ambient_light_energy=.32
 camera.environment=env

func setup(owner_app):
 app=owner_app
 data=JSON.parse_string(FileAccess.get_file_as_string("res://exploration/walk.json"))
 map=data.map
 scale_m=data.style.cellMetres
 eye=data.style.eyeMetres
 var holder:=SubViewportContainer.new()
 holder.stretch=true
 holder.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 add_child(holder)
 var vp:=SubViewport.new()
 vp.own_world_3d=true
 holder.add_child(vp)
 vp.add_child(world)
 build()
 var scroll:=ScrollContainer.new()
 scroll.custom_minimum_size.x=280
 add_child(scroll)
 var panel:=VBoxContainer.new()
 scroll.add_child(panel)
 panel.custom_minimum_size.x=260
 panel.add_child(Control.new())
 panel.add_theme_constant_override("separation",10)
 app.text(panel,map.name,14,Color("f3d477"))
 panel.add_child(status)
 status.modulate=Color("73dce0")
 app.text(panel,"PARTY",10,Color("f3d477"))
 app.text(panel,"2 Wood Elf Archers",10)
 app.button(panel,"Start near Orc Patrol",near_patrol)
 var grid:=GridContainer.new()
 grid.columns=2
 panel.add_child(grid)
 for pair in [["Q Turn left","left"],["E Turn right","right"],["W Forward","forward"],["S Back","back"],["A Left","west"],["D Right","east"]]:
  app.button(grid,pair[0],command.bind(pair[1]))
 app.button(panel,"F   Open / Close",command.bind("door"))
 app.button(panel,"Restart walk",command.bind("restart"))
 app.button(panel,"Esc   Return to title",command.bind("exit"))
 panel.add_child(message)
 message.add_theme_constant_override("line_spacing",6)
 message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 message.modulate=Color("f3d477")
 command("restart")

func _input(event):
 if event is InputEventKey and event.pressed and event.keycode in KEYS and is_visible_in_tree():
  get_viewport().set_input_as_handled()
  if not event.echo or event.keycode!=KEY_F:command(KEYS[event.keycode])

func near_patrol():
 if entering:return
 command("restart")
 cell=Vector2i(3,8)
 camera.position=point(cell,eye)
 describe()
 message.text="Orc Patrol ahead. Press F to open the door, then W twice."

func resume_walk(saved:Dictionary):
 cell=saved.cell
 facing=saved.facing
 steps=saved.steps
 opened=saved.opened
 patrol_cleared=saved.cleared
 for p in doors:doors[p].rotation.y=PI/2 if opened.get(p,false) else 0.
 camera.position=point(cell,eye)
 camera.rotation.y=-facing*PI/2
 describe()
 message.text="Patrol defeated." if patrol_cleared else "Back outside the patrol area."

func describe():
 status.text="%s   %d steps"%[data.facings[facing],steps]
 message.text=""
 for l in map.landmarks:
  if cell==Vector2i(l.x,l.z):message.text=l.text
 if cell==Vector2i(3,8):message.text="Orc Patrol ahead. F opens the door."
 if patrol_cleared:return
 for encounter in map.encounters:
  if encounter.enabled and Rect2i(encounter.x,encounter.z,encounter.width,encounter.height).has_point(cell):
   message.text=encounter.name+"! Entering combat…"
   entering=true
   var saved={"cell":cell,"previous":previous,"facing":facing,"steps":steps,"opened":opened.duplicate(),"cleared":false}
   motion.tween_interval(.35)
   motion.tween_callback(app.start_patrol.bind(saved,encounter))

func command(action:String):
 if entering:return
 if action=="exit":
  app.show_title()
  return
 if action=="restart":
  if motion:motion.kill()
  cell=Vector2i(map.start.x,map.start.z)
  facing=int(map.start.facing)
  steps=0
  patrol_cleared=false
  opened.clear()
  for door in doors.values():door.rotation.y=0
  camera.position=point(cell,eye)
  camera.rotation.y=-facing*PI/2
  describe()
  return
 if motion and motion.is_running():return
 if action in ["left","right"]:
  var turn:=1 if action=="right" else -1
  facing=posmod(facing+turn,4)
  motion=create_tween().set_trans(Tween.TRANS_SINE)
  motion.tween_property(camera,"rotation:y",camera.rotation.y-turn*PI/2,.2)
 elif action=="door":
  var p:Vector2i=cell+DIRS[facing]
  if not doors.has(p):
   message.text="There is no door directly ahead."
   return
  opened[p]=not opened.get(p,false)
  motion=create_tween().set_trans(Tween.TRANS_SINE)
  motion.tween_property(doors[p],"rotation:y",PI/2 if opened[p] else 0.,.24)
  message.text="The door swings open." if opened[p] else "You close the door."
  return
 else:
  var dir:=posmod(facing+int({"forward":0,"back":2,"west":3,"east":1}[action]),4)
  var route:Array=data.routes.get("%d,%d,%d"%[cell.x,cell.y,dir],[])
  if route.is_empty():
   message.text="A stone wall blocks the way."
   return
  var dest:=Vector2i(route[0],route[1])
  if doors.has(dest) and not opened.get(dest,false):
   message.text="A closed door blocks the way. Press F."
   return
  previous=cell
  cell=dest
  steps+=1
  motion=create_tween().set_trans(Tween.TRANS_SINE)
  motion.tween_property(camera,"position",point(cell,eye),.21)
 describe()

