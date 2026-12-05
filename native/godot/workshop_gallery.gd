extends ScrollContainer
# Static cards and one serial source-pose renderer, as in workshop-model-gallery.mjs.
signal selected(id:String)
var strip:HBoxContainer
var cards:Dictionary={}
var chosen:=""
var pressed_at:=Vector2.ZERO
var start_scroll:=0
var pointer_down:=false
var dragged:=false
var pending:Array=[]
var rendering:=false
var waiting:Array=[]
func _ready():
 vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 strip=HBoxContainer.new();add_child(strip)
func populate(entries:Array):
 if not cards.is_empty():return
 for entry in entries:
  var card:=Button.new();card.toggle_mode=true;card.custom_minimum_size=Vector2(164,224);card.tooltip_text=entry.label;strip.add_child(card)
  var body:=VBoxContainer.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);body.offset_left=8;body.offset_right=-8;body.offset_top=8;body.offset_bottom=-8;card.add_child(body)
  var picture:=TextureRect.new();picture.custom_minimum_size=Vector2(148,172);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.add_child(picture)
  var title:=Label.new();title.text=entry.label;title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;title.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.add_child(title)
  cards[entry.id]={"button":card,"picture":picture}
  card.pressed.connect(func():if not dragged:select(entry.id))
  card.gui_input.connect(func(event):navigate(entry.id,event))
  waiting.append(entry)
 queue_visible.call_deferred()
func _process(_delta:float):
 if not waiting.is_empty():queue_visible()
func queue_visible():
 if not is_visible_in_tree():return
 # Original IntersectionObserver uses a 240px horizontal prefetch margin.
 var visible_rect:=get_global_rect().grow_individual(240,0,240,0)
 for index in range(waiting.size()-1,-1,-1):
  var entry:Dictionary=waiting[index]
  if visible_rect.intersects(cards[entry.id].button.get_global_rect()):
   pending.push_front(entry);waiting.remove_at(index)
 if not pending.is_empty() and not rendering:pump()
func select(id:String):
 chosen=id
 for key in cards:cards[key].button.set_pressed_no_signal(key==id)
 selected.emit(id)
func navigate(id:String,event:InputEvent):
 if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END]:
  var ids:=cards.keys();var index:int=ids.find(id)
  index=0 if event.keycode==KEY_HOME else ids.size()-1 if event.keycode==KEY_END else clampi(index+(-1 if event.keycode==KEY_LEFT else 1),0,ids.size()-1)
  cards[ids[index]].button.grab_focus();ensure_control_visible(cards[ids[index]].button);accept_event()
func _input(event:InputEvent):
 if not is_visible_in_tree():pointer_down=false;return
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   pointer_down=get_global_rect().has_point(event.position);pressed_at=event.position;start_scroll=scroll_horizontal;dragged=false
  elif pointer_down:
   pointer_down=false
   if dragged:
    for key in cards:cards[key].button.set_pressed_no_signal(key==chosen)
    get_viewport().set_input_as_handled()
 elif event is InputEventMouseMotion and pointer_down:
  var dx:float=event.position.x-pressed_at.x
  if absf(dx)>5:dragged=true
  if dragged:scroll_horizontal=start_scroll-int(dx);get_viewport().set_input_as_handled()
func page(direction:int):
 create_tween().tween_property(self,"scroll_horizontal",clampi(scroll_horizontal+direction*480,0,int(get_h_scroll_bar().max_value-get_h_scroll_bar().page)),0.2)
func pump():
 if rendering:return
 rendering=true
 var view:=SubViewport.new();view.size=Vector2i(240,280);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(view)
 var world:=Node3D.new();view.add_child(world)
 world.add_child(preload("res://workshop_lighting.gd").environment(Color("182c43")))
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;world.add_child(camera)
 while not pending.is_empty():
  var entry:Dictionary=pending.pop_front();var doc:=GLTFDocument.new();var state:=GLTFState.new()
  if doc.append_from_file(entry.get("sourcePath",""),state)!=OK:
   cards[entry.id].button.tooltip_text=entry.label+" — Preview unavailable";continue
  var model=doc.generate_scene(state)
  if model==null:continue
  world.add_child(model)
  preload("res://workshop_lighting.gd").apply(model)
  model.quaternion=source_orientation(entry.get("upAxis","Y"))
  await get_tree().process_frame
  var bounds:=AABB();var found:=false
  for mesh in model.find_children("*","MeshInstance3D",true,false):
   var source_bounds:AABB=mesh.get_aabb()
   if mesh.skin!=null and mesh.has_method("bake_mesh_from_current_skeleton_pose"):
    var baked=mesh.call("bake_mesh_from_current_skeleton_pose")
    if baked!=null:source_bounds=baked.get_aabb()
   var box:AABB=mesh.global_transform*source_bounds
   bounds=box if not found else bounds.merge(box);found=true
  if found and bounds.size.y>0:
   var center:=bounds.get_center();camera.size=maxf(bounds.size.y,bounds.size.x/(240.0/280.0))*1.12;camera.far=maxf(100,bounds.size.length()*10)
   camera.position=Vector3(center.x,center.y,bounds.end.z+bounds.size.length()*2+1);camera.look_at(center)
   await get_tree().process_frame
   view.render_target_update_mode=SubViewport.UPDATE_ONCE
   await RenderingServer.frame_post_draw
   cards[entry.id].picture.texture=ImageTexture.create_from_image(view.get_texture().get_image())
  model.free();await get_tree().process_frame
 view.queue_free();rendering=false

static func source_orientation(axis:String)->Quaternion:
 var directions:Dictionary={"Y":Vector3.UP,"Z":Vector3.BACK,"X":Vector3.RIGHT,"-Y":Vector3.DOWN,"-Z":Vector3.FORWARD,"-X":Vector3.LEFT}
 # THREE.setFromUnitVectors chooses the negative Z axis for -Y -> Y.
 if axis=="-Y":return Quaternion(Vector3.FORWARD,PI)
 return Quaternion(directions.get(axis,Vector3.UP),Vector3.UP)
