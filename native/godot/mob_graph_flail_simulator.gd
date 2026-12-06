extends PanelContainer
var editor:Control
var length:SpinBox
var mass:SpinBox
var motions:OptionButton
var display:TextureRect
var timeline:HSlider
var status:Label
var play_button:Button
var simulate_button:Button
var apply_button:Button
var entry:Dictionary={}
var choices:Array=[]
var playing:=false
var working:=false
var duration:=0.0
var elapsed:=0.0
var owner_id:=""
var token:=0
func _ready():
 position=Vector2(350,110);custom_minimum_size=Vector2(400,420);size=Vector2(440,540);theme=editor.animation_library.theme.duplicate();theme.default_font_size=11
 var style:=StyleBoxFlat.new();style.bg_color=Color("10283f");style.border_color=Color("bfa66b");style.set_border_width_all(2);style.set_content_margin_all(6);add_theme_stylebox_override("panel",style)
 var body:=VBoxContainer.new();body.add_theme_constant_override("separation",4);add_child(body)
 var header:=HBoxContainer.new();body.add_child(header)
 var title:=Label.new();title.text="Flail Simulator";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.mouse_filter=Control.MOUSE_FILTER_STOP;header.add_child(title)
 title.gui_input.connect(func(event):
  if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:position+=event.relative)
 editor.button(header,"Close",close)
 motions=OptionButton.new();motions.fit_to_longest_item=false;body.add_child(motions);motions.item_selected.connect(func(_i):invalidate())
 var tuning:=HBoxContainer.new();body.add_child(tuning)
 editor.label(tuning,"Chain (m)");length=SpinBox.new();length.min_value=.25;length.max_value=1.2;length.step=.01;tuning.add_child(length)
 editor.label(tuning,"Head (kg)");mass=SpinBox.new();mass.min_value=.25;mass.max_value=8;mass.step=.05;tuning.add_child(mass)
 length.value_changed.connect(func(_v):invalidate());mass.value_changed.connect(func(_v):invalidate())
 var actions:=HBoxContainer.new();body.add_child(actions)
 simulate_button=editor.button(actions,"Simulate",simulate);apply_button=editor.button(actions,"Apply to MOB",apply_tuning)
 display=TextureRect.new();display.custom_minimum_size=Vector2(380,300);display.size_flags_vertical=Control.SIZE_EXPAND_FILL;display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;body.add_child(display)
 var playback:=HBoxContainer.new();body.add_child(playback);play_button=editor.button(playback,"Pause",func():playing=not playing;play_button.text="Pause" if playing else "Play")
 editor.button(playback,"Restart",func():seek(0);playing=true;play_button.text="Pause")
 timeline=HSlider.new();timeline.step=.001;timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL;playback.add_child(timeline);timeline.value_changed.connect(func(value):playing=false;play_button.text="Play";seek(value))
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(status);hide()
func tuning()->Dictionary:return {"length":length.value,"mass":mass.value}
func open():
 if editor.document.is_empty():editor.status.text="Open a MOB first.";return
 close();owner_id=editor.mob_id;show();move_to_front();choices.clear();motions.clear()
 var saved:Dictionary=editor.document.get("flailPhysics",{}).get("tuning",{})
 length.set_value_no_signal(float(saved.get("length",.5)));mass.set_value_no_signal(float(saved.get("mass",1.5)))
 var preferred:=0
 for slot in editor.document.assignments:
  for assignment in editor.document.assignments[slot]:
   for clip in editor.document.clips:
    if clip.id==assignment.get("clipId",""):
     if slot=="flail":preferred=choices.size()
     choices.append({"slot":slot,"assignment":assignment.duplicate(true)})
     motions.add_item(str(slot)+" · "+str(clip.name))
 if not choices.is_empty():motions.select(preferred)
 simulate_button.disabled=choices.is_empty();status.text="Choose an animation, then Simulate." if not choices.is_empty() else "Assign an animation to this MOB first."
func clear_preview():
 display.texture=null
 if not entry.is_empty():entry.viewport.queue_free()
 entry={};playing=false
func invalidate():
 token+=1;clear_preview();status.text="Settings changed — Simulate to rebuild."
func close():token+=1;clear_preview();hide()
func apply_tuning():
 if working or editor.client.busy or owner_id!=editor.mob_id:return
 var physics:Dictionary=editor.document.get("flailPhysics",{"version":1,"bakes":{}}).duplicate(true);physics.tuning=tuning()
 editor.epoch+=1;editor.edit_value(["flailPhysics"],physics);editor.render_graph();status.text="Tuning applied. Save draft to retain."
func simulate():
 if working or editor.client.busy or choices.is_empty() or owner_id!=editor.mob_id:return
 working=true;token+=1;var generation:=token;clear_preview();simulate_button.disabled=true;apply_button.disabled=true;length.editable=false;mass.editable=false;motions.disabled=true;status.text="Preparing original flail physics…"
 var selected:Dictionary=choices[motions.selected]
 var operation:Dictionary=editor.payload("set-equipment");operation.setId=selected.slot;operation.selection={"main":"flail","off":"none","shield":"none"};operation.previewAssignment=selected.assignment
 var physics:Dictionary=operation.draft.get("flailPhysics",{"version":1,"bakes":{}}).duplicate(true);physics.tuning=tuning();operation.draft.flailPhysics=physics
 var result:Dictionary=await editor.request(operation)
 working=false;simulate_button.disabled=false;apply_button.disabled=false;length.editable=true;mass.editable=true;motions.disabled=false
 if generation!=token or not visible or owner_id!=editor.mob_id:return
 if not result.has("equipment"):status.text=editor.status.text;return
 entry=editor.animation_previews.create_preview(selected.assignment,"",result)
 if entry.is_empty():status.text="Preview model is not ready.";return
 entry.viewport.reparent(self);entry.viewport.size=Vector2i(400,340);entry.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;display.texture=entry.viewport.get_texture()
 duration=maxf(.001,(float(selected.assignment.end)-float(selected.assignment.start))/maxf(.01,float(selected.assignment.get("speed",1))))
 timeline.max_value=duration;timeline.set_value_no_signal(0);playing=true;play_button.text="Pause";status.text="Simulating · %.2f m · %.2f kg"%[length.value,mass.value];editor.status.text="Flail simulation ready."
func seek(value:float):
 if entry.is_empty():return
 entry.actor.clock=value;entry.actor.sample();timeline.set_value_no_signal(value)
func _process(delta:float):
 if visible and owner_id!=editor.mob_id:close()
 if not visible or entry.is_empty() or not playing:return
 elapsed+=delta
 if elapsed<1.0/30.0:return
 seek(fposmod(entry.actor.clock+elapsed,duration));elapsed=0
