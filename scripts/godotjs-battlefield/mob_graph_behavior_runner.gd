extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_BEHAVIOR_FAIL "+message)
func same(a,b):return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timeout:=Timer.new();timeout.one_shot=true;timeout.wait_time=180;add_child(timeout);timeout.timeout.connect(func():push_error("GRAPH_BEHAVIOR_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timeout.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-behavior-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json";e.positions={}
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  var original:Dictionary=e.document.duplicate(true);var fits:Dictionary=e.fits.duplicate(true);var actor_id:int=e.actor.get_instance_id();var b=e.behavior_tools
  e.reveal(["creature"]);await get_tree().process_frame
  check(e.graph.get_node("group_6").title=="AI Behavior","node renamed")
  check(e.graph.get_node("group_6").get_child(0) is ScrollContainer,"fields live in node")
  var card:GraphNode=e.graph.get_node("group_6");var before:=card.size
  check(card.resizable,"corner resizing enabled")
  card.resize_request.emit(before+Vector2(180,220));await get_tree().process_frame
  check(card.size.x>=before.x+179 and card.size.y>=before.y+219,"node grows in both dimensions")
  check(b.scroll.size.y>440,"inline scroll area expands with node")
  check(same(original,e.document),"render preserves all saved settings")
  for section in ["identity","body","combat","behavior","encounter"]:
   for field in original.creature[section]:
    var path:=JSON.stringify(["creature",section,field]);var owner=b
    if section=="body":owner=e.body_fields
    elif section=="combat":owner=e.combat_fields
    elif section=="encounter":owner=e.encounter_tools
    var hidden:bool=(section=="identity" and field=="subtype") or (section=="body" and field in ["fly","swim","climb","burrow","maneuverability"])
    check(owner.fields.has(path)!=hidden,"field placement "+section+"."+field)
    if owner!=b:check(not b.fields.has(path),"removed from AI "+path)
  check(e.graph.get_node("encounter_data").title=="Encounter Data","encounter title")
  var target:OptionButton=b.fields[JSON.stringify(["creature","behavior","target"])];var next:=(target.selected+1)%target.item_count;target.select(next);target.item_selected.emit(next)
  var memory:CheckBox=b.fields[JSON.stringify(["creature","behavior","memory"])];memory.button_pressed=not memory.button_pressed
  check(e.document.creature.behavior.target==target.get_item_metadata(next),"target selection writes original field")
  check(e.document.creature.behavior.memory!=original.creature.behavior.memory,"memory toggle")
  var text:LineEdit=b.fields[JSON.stringify(["creature","identity","description"])];text.grab_focus()
  for letter in "QA":
   var event:=InputEventKey.new();event.pressed=true;event.unicode=letter.unicode_at(0);get_viewport().push_input(event,true);await get_tree().create_timer(.25).timeout
  check(e.document.creature.identity.description=="QA" and is_instance_valid(text) and text.has_focus(),"inline typing retains focus")
  e.combat_fields.fields[JSON.stringify(["creature","combat","naturalArmorClass"])].text="-2";e.combat_fields.fields[JSON.stringify(["creature","combat","naturalArmorClass"])].text_changed.emit("-2")
  check(e.document.creature.combat.naturalArmorClass==-2,"optional number editing")
  b.add_entry(["creature","traits"]);check(e.document.creature.traits.size()==original.creature.traits.size()+1,"inline array entry add")
  e.undo_edit(false);check(e.document.creature.traits.size()==original.creature.traits.size(),"array undo")
  while not e.undo_stack.is_empty():e.undo_edit(false)
  check(same(original,e.document),"full undo restores entire document")
  b.fields[JSON.stringify(["creature","behavior","retreat"])].button_pressed=not original.creature.behavior.retreat
  var expected:Dictionary=e.document.duplicate(true)
  check(e.actor.get_instance_id()==actor_id,"inline edits retain preview actor")
  await e.save_project();await e.open_project(mob)
  check(same(expected,e.document) and same(fits,e.fits),"full save/reopen and fit preservation")
  e.find_node("AI Behavior");await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-behavior-"+mob+".png")
  print("GRAPH_BEHAVIOR_FIXTURE ",mob)
 print("GRAPH_BEHAVIOR_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
