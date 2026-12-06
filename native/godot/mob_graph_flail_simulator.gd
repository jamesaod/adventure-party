extends PanelContainer
var editor:Control
var length:SpinBox
var mass:SpinBox
var radius:SpinBox
var damping:SpinBox
var body_part:OptionButton
var body_size:SpinBox
var show_body:CheckBox
var body_overlay:MeshInstance3D
var body_scales:Dictionary={}
var show_envelope:CheckBox
var envelope:MeshInstance3D
var orbit_yaw:=0.588
var orbit_pitch:=0.615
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
 var boundary:=HBoxContainer.new();body.add_child(boundary)
 editor.label(boundary,"Envelope radius (cm)");radius=SpinBox.new();radius.min_value=1;radius.max_value=50;radius.step=.5;boundary.add_child(radius)
 radius.value_changed.connect(func(_v):invalidate())
 show_envelope=CheckBox.new();show_envelope.text="Show envelope";show_envelope.button_pressed=true;boundary.add_child(show_envelope)
 show_envelope.toggled.connect(func(value):if is_instance_valid(envelope):envelope.visible=value)
 var drag_row:=HBoxContainer.new();body.add_child(drag_row)
 editor.label(drag_row,"Motion damping ×");damping=SpinBox.new();damping.min_value=0;damping.max_value=10;damping.step=.1;drag_row.add_child(damping);damping.value_changed.connect(func(_v):invalidate())
 show_body=CheckBox.new();show_body.text="Body envelopes";show_body.button_pressed=true;drag_row.add_child(show_body);show_body.toggled.connect(func(value):if is_instance_valid(body_overlay):body_overlay.visible=value)
 var body_row:=HBoxContainer.new();body.add_child(body_row)
 body_part=OptionButton.new();body_part.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body_row.add_child(body_part)
 for pair in [["hips:chest","Lower torso"],["chest:neck","Upper torso"],["head:head","Head"]]:body_part.add_item(pair[1]);body_part.set_item_metadata(body_part.item_count-1,pair[0])
 for side in ["left","right"]:
  for pair in [["chest",side+"UpperArm","Shoulder"],[side+"Hand",side+"Hand","Hand"],[side+"Foot",side+"Foot","Foot"],[side+"UpperArm",side+"ForeArm","Upper arm"],[side+"ForeArm",side+"Hand","Forearm"],[side+"UpperLeg",side+"LowerLeg","Thigh"],[side+"LowerLeg",side+"Foot","Shin"]]:
   body_part.add_item(side.capitalize()+" "+pair[2]);body_part.set_item_metadata(body_part.item_count-1,pair[0]+":"+pair[1])
 editor.label(body_row,"Radius %");body_size=SpinBox.new();body_size.min_value=10;body_size.max_value=200;body_size.step=5;body_row.add_child(body_size)
 body_part.item_selected.connect(func(_i):body_size.set_value_no_signal(float(body_scales.get(body_key(),1))*100);update_body_overlay())
 body_size.value_changed.connect(func(value):body_scales[body_key()]=value/100.0;invalidate())
 var actions:=HBoxContainer.new();body.add_child(actions)
 simulate_button=editor.button(actions,"Simulate",simulate);apply_button=editor.button(actions,"Apply to MOB",apply_tuning)
 display=TextureRect.new();display.custom_minimum_size=Vector2(380,300);display.size_flags_vertical=Control.SIZE_EXPAND_FILL;display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;body.add_child(display)
 display.mouse_filter=Control.MOUSE_FILTER_STOP;display.gui_input.connect(orbit_input)
 var playback:=HBoxContainer.new();body.add_child(playback);play_button=editor.button(playback,"Pause",func():playing=not playing;play_button.text="Pause" if playing else "Play")
 editor.button(playback,"Restart",func():seek(0);playing=true;play_button.text="Pause")
 timeline=HSlider.new();timeline.step=.001;timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL;playback.add_child(timeline);timeline.value_changed.connect(func(value):playing=false;play_button.text="Play";seek(value))
 status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_child(status);hide()
func tuning()->Dictionary:return {"length":length.value,"mass":mass.value,"radius":radius.value/100.0,"damping":damping.value,"bodyScales":body_scales.duplicate(true)}
func open():
 if editor.document.is_empty():editor.status.text="Open a MOB first.";return
 close();owner_id=editor.mob_id;show();move_to_front();choices.clear();motions.clear()
 var saved:Dictionary=editor.document.get("flailPhysics",{}).get("tuning",{})
 length.set_value_no_signal(float(saved.get("length",.5)));mass.set_value_no_signal(float(saved.get("mass",1.5)))
 radius.set_value_no_signal(float(saved.get("radius",.15))*100.0)
 damping.set_value_no_signal(float(saved.get("damping",1)));body_scales=saved.get("bodyScales",{}).duplicate(true);body_size.set_value_no_signal(float(body_scales.get(body_key(),1))*100)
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
 entry={};envelope=null;body_overlay=null;playing=false
func invalidate():
 token+=1;clear_preview();status.text="Settings changed — Simulate to rebuild."
func close():token+=1;clear_preview();hide()
func apply_tuning():
 if working or editor.client.busy or owner_id!=editor.mob_id:return
 var physics:Dictionary=editor.document.get("flailPhysics",{"version":1,"bakes":{}}).duplicate(true);physics.tuning=tuning()
 editor.epoch+=1;editor.edit_value(["flailPhysics"],physics);editor.render_graph();status.text="Tuning applied. Save draft to retain."
func simulate():
 if working or editor.client.busy or choices.is_empty() or owner_id!=editor.mob_id:return
 working=true;token+=1;var generation:=token;clear_preview();simulate_button.disabled=true;apply_button.disabled=true;length.editable=false;mass.editable=false;radius.editable=false;damping.editable=false;body_size.editable=false;motions.disabled=true;status.text="Preparing original flail physics…"
 var selected:Dictionary=choices[motions.selected]
 var operation:Dictionary=editor.payload("set-equipment");operation.setId=selected.slot;operation.selection={"main":"flail","off":"none","shield":"none"};operation.previewAssignment=selected.assignment;operation.draft._flailDebug=true
 var physics:Dictionary=operation.draft.get("flailPhysics",{"version":1,"bakes":{}}).duplicate(true);physics.tuning=tuning();operation.draft.flailPhysics=physics
 var result:Dictionary=await editor.request(operation)
 working=false;simulate_button.disabled=false;apply_button.disabled=false;length.editable=true;mass.editable=true;radius.editable=true;damping.editable=true;body_size.editable=true;motions.disabled=false
 if generation!=token or not visible or owner_id!=editor.mob_id:return
 if not result.has("equipment"):status.text=editor.status.text;return
 entry=editor.animation_previews.create_preview(selected.assignment,"",result)
 if entry.is_empty():status.text="Preview model is not ready.";return
 entry.viewport.reparent(self);entry.viewport.size=Vector2i(400,340);entry.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;display.texture=entry.viewport.get_texture()
 create_envelope();create_body_overlay();update_camera();update_envelope();update_body_overlay()
 duration=maxf(.001,(float(selected.assignment.end)-float(selected.assignment.start))/maxf(.01,float(selected.assignment.get("speed",1))))
 timeline.max_value=duration;timeline.set_value_no_signal(0);playing=true;play_button.text="Pause";status.text="Simulating · %.2f m · %.2f kg"%[length.value,mass.value];editor.status.text="Flail simulation ready."
func seek(value:float):
 if entry.is_empty():return
 entry.actor.clock=value;entry.actor.sample();update_envelope();update_body_overlay();timeline.set_value_no_signal(value)
func _process(delta:float):
 if visible and owner_id!=editor.mob_id:close()
 if not visible or entry.is_empty() or not playing:return
 elapsed+=delta
 if elapsed<1.0/30.0:return
 seek(fposmod(entry.actor.clock+elapsed,duration));elapsed=0

func orbit_input(event:InputEvent):
 if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
  orbit_yaw-=event.relative.x*.01;orbit_pitch=clampf(orbit_pitch+event.relative.y*.01,-1.3,1.3);update_camera();display.accept_event()
func update_camera():
 if entry.is_empty():return
 var camera:Camera3D=entry.viewport.get_camera_3d()
 var height:float=float(entry.actor.definition.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 var target:=Vector3(0,height*.5,0)
 camera.position=target+Vector3(sin(orbit_yaw)*cos(orbit_pitch),sin(orbit_pitch),cos(orbit_yaw)*cos(orbit_pitch))*height*4
 camera.look_at(target)
func create_envelope():
 envelope=MeshInstance3D.new();entry.viewport.add_child(envelope)
 var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINES)
 for plane in 3:
  for i in 64:
   for angle in [TAU*i/64.0,TAU*(i+1)/64.0]:
    var p:=Vector3(cos(angle),sin(angle),0)
    if plane==1:p=Vector3(p.x,0,p.y)
    elif plane==2:p=Vector3(0,p.x,p.y)
    mesh.surface_add_vertex(p)
 mesh.surface_end();envelope.mesh=mesh
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.albedo_color=Color("63e9ff");envelope.material_override=material;envelope.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;envelope.visible=show_envelope.button_pressed
func update_envelope():
 if entry.is_empty() or not is_instance_valid(envelope) or entry.actor.flails.is_empty():return
 var flail=entry.actor.flails[0]
 envelope.global_position=flail.head.global_position
 var world_radius:float=float(flail.data.get("radius",.15))*float(flail.data.metresToModel)*entry.actor.model.global_basis.get_scale().abs().x
 envelope.scale=Vector3.ONE*world_radius

func body_key()->String:return str(body_part.get_item_metadata(body_part.selected))
func create_body_overlay():
 body_overlay=MeshInstance3D.new();entry.viewport.add_child(body_overlay);body_overlay.mesh=ImmediateMesh.new()
 var material:=StandardMaterial3D.new();material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.vertex_color_use_as_albedo=true;material.no_depth_test=true
 body_overlay.material_override=material;body_overlay.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;body_overlay.visible=show_body.button_pressed
func update_body_overlay():
 if entry.is_empty() or not is_instance_valid(body_overlay) or entry.actor.flails.is_empty():return
 var flail=entry.actor.flails[0]
 var frames:Array=flail.data.frames.get(entry.actor.action,[])
 if frames.size()<2:return
 var t:float=fposmod(entry.actor.clock,float(frames[-1].t));var index:=mini(frames.size()-2,int(t/float(frames[-1].t)*(frames.size()-1)))
 var a:Dictionary=frames[index];var b:Dictionary=frames[index+1]
 var weight:=clampf((t-float(a.t))/maxf(.000001,float(b.t)-float(a.t)),0,1)
 var caps:Array=a.get("capsules",[]);var next:Array=b.get("capsules",[])
 var mesh:ImmediateMesh=body_overlay.mesh;mesh.clear_surfaces()
 if caps.is_empty() or caps.size()!=next.size():return
 mesh.surface_begin(Mesh.PRIMITIVE_LINES)
 for i in caps.size():
  var cap:Dictionary=caps[i];var other:Dictionary=next[i]
  var start:=Vector3(cap.a[0],cap.a[1],cap.a[2]).lerp(Vector3(other.a[0],other.a[1],other.a[2]),weight)
  var end:=Vector3(cap.b[0],cap.b[1],cap.b[2]).lerp(Vector3(other.b[0],other.b[1],other.b[2]),weight)
  var axis:Vector3=(end-start).normalized();var half:float=start.distance_to(end)*.5
  if axis.length_squared()<.5:axis=Vector3.UP
  var basis:=Basis(Quaternion(Vector3.UP,axis));var center:Vector3=(start+end)*.5;var r:float=cap.radius
  mesh.surface_set_color(Color("fff365") if cap.get("id","")==body_key() else Color("e89044"))
  for azimuth in [0.0,PI*.5]:
   for n in 32:
    for angle in [TAU*n/32.0,TAU*(n+1)/32.0]:
     var local:=Vector3(cos(angle)*r*cos(azimuth),sin(angle)*r+(half if sin(angle)>=0 else -half),cos(angle)*r*sin(azimuth))
     mesh.surface_add_vertex(entry.actor.model.to_global((center+basis*local)*float(flail.data.metresToModel)))
  for y in [-half,half]:
   for n in 32:
    for angle in [TAU*n/32.0,TAU*(n+1)/32.0]:
     mesh.surface_add_vertex(entry.actor.model.to_global((center+basis*Vector3(cos(angle)*r,y,sin(angle)*r))*float(flail.data.metresToModel)))
 mesh.surface_end()
