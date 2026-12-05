extends Node
var failed:=false
func check(ok:bool,message:String):
 if not ok:failed=true;push_error("GRAPH_CHARACTERISTICS_FAIL "+message)
func same(a,b)->bool:return JSON.parse_string(JSON.stringify(a))==JSON.parse_string(JSON.stringify(b))
func _ready():call_deferred("run")
func run():
 var timer:=Timer.new();timer.wait_time=180;timer.one_shot=true;add_child(timer);timer.timeout.connect(func():push_error("GRAPH_CHARACTERISTICS_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown());timer.start()
 var e=load("res://mob_graph_editor.gd").new();add_child(e)
 while e.client.busy:await get_tree().process_frame
 e.client.library=ProjectSettings.globalize_path("user://graph-characteristics-test-"+str(Time.get_ticks_usec()));e.layout_path=e.client.library+"-layout.json";e.positions={}
 for mob in ["orc-warrior","wood-elf-archer"]:
  await e.open_project(mob)
  var original:Dictionary=e.document.duplicate(true);var fits:Dictionary=e.fits.duplicate(true);var actor_id:int=e.actor.get_instance_id();var c=e.characteristics_tools
  e.reveal(["stats"]);await get_tree().process_frame
  var card=e.graph.get_node("group_3")
  check(card.get_child_count()==1 and card.get_child(0) is VBoxContainer,"inline form replaces Expand/Properties")
  check(same(original,e.document),"view preserves authored data")
  for item in c.NUMBERS:
   check(c.fields[item[0]].value==original.stats[item[0]],"saved number displayed "+item[0])
  c.fields.str.value=original.stats.str+2
  c.fields.hp.value=original.stats.hp+1
  var notes:TextEdit=c.fields.notes;notes.grab_focus();notes.set_caret_column(notes.text.length())
  for letter in " QA":
   var event:=InputEventKey.new();event.pressed=true;event.unicode=letter.unicode_at(0);get_viewport().push_input(event,true);await get_tree().create_timer(.25).timeout
  check(e.document.stats.notes==original.stats.notes+" QA","real keyboard notes edit")
  check(is_instance_valid(notes) and notes.has_focus(),"typing retains control across debounce")
  c.fields.abilities.text="test ability";c.fields.abilities.text_changed.emit()
  check(e.document.stats.abilities=="test ability","abilities edit")
  c.add_class("fighter");var count:int=e.document.classes.size();c.add_class("fighter")
  check(e.document.classes.size()==count,"duplicate class rejected")
  c.fields["class_level_"+str(count-1)].value=7
  check(e.document.classes[count-1].level==7,"inline class level")
  c.add_class("mage");check(e.document.classes.size()==count+1,"multiclass add")
  c.remove_class(count);e.undo_edit(false);check(e.document.classes.size()==count+1,"class removal undo")
  e.undo_edit(true);check(e.document.classes.size()==count,"class removal redo")
  c.fields.morale.value=17
  check(e.document.stats.morale==17 and e.document.moraleOverride==17 and e.identity_tools.fields.morale.value==17,"inline morale syncs root")
  e.identity_tools.race_edit("race","elf")
  check(c.fields.morale.value==13 and c.fields.species.text=="Elf" and not c.fields.species.editable,"root race syncs characteristics")
  e.set_fields_editable(false);check(not c.fields.str.editable and c.fields.add_class.disabled,"busy lock")
  e.set_fields_editable(true);check(not c.fields.species.editable,"race species remains derived")
  while not e.undo_stack.is_empty():e.undo_edit(false)
  check(same(original,e.document),"full undo restores original document")
  c.fields.dex.value=original.stats.dex+1;c.add_class("fighter");c.fields.class_level_0.value=3
  var expected:Dictionary=e.document.duplicate(true)
  await e.save_project();await e.open_project(mob)
  check(same(expected,e.document) and same(fits,e.fits),"save/reopen complete document and fits")
  check(e.document.step==original.step and e.document.moduleOrderVersion==original.moduleOrderVersion,"hidden metadata retained")
  e.find_node("Characteristics");await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://graph-characteristics-"+mob+".png")
  print("GRAPH_CHARACTERISTICS_FIXTURE ",mob)
 print("GRAPH_CHARACTERISTICS_RESULT ","FAIL" if failed else "PASS")
 e.free();get_node("/root/EvaluationShutdown").shutdown()
