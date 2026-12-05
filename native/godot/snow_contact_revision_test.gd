extends SceneTree
func _initialize():call_deferred("run")
func run():
 var k=preload("res://snow_kernel.gd").new()
 var size:=128;var n:=size*size
 var stream:=PackedFloat32Array();stream.resize(n*4)
 var wear:=PackedByteArray();wear.resize(n*4)
 var shore:=PackedFloat32Array();shore.resize(n);shore.fill(1)
 k.configure({"size":size,"bounds":Vector4(-2,-2,4,4),"rect":Rect2(-2,-2,4,4),"stream":stream,"wear":wear,"shore":shore,"brushes":JSON.parse_string(FileAccess.get_file_as_string("res://generated/outdoor/snow-brushes.json"))})
 k.adjust(2)
 var before:PackedByteArray=k.coats.duplicate()
 for step in 21:
  k.stamp_foot({"id":"fall","x":-0.5+step*0.05,"z":0.0,"angle":step*0.04,"length":0.35,"width":0.16,"clearance":0.5-step*0.025,"time":step*0.03})
 assert(k.track_records.size()>1,"Falling body did not sweep")
 for i in n:
  for c in 3:assert(k.coats[i*4+c]==before[i*4+c],"Contacts removed base snow")
 assert(k.coats[(64*size+48)*4+3]==0,"Airborne body cut snow")
 assert(k.coats[(64*size+78)*4+3]>0,"Landing failed to compact")
 # Water's dry margin is graded, while dry/no-water coverage stays intact.
 k.depths[0]=0.0;k.depths[1]=0.0024;k.depths[2]=0.0124;k.depths[3]=0.0224
 k.update_water(0.13)
 assert(k.puddle_margin(0)>0.99 and k.puddle_margin(1)>0.99)
 assert(k.puddle_margin(2)>0.45 and k.puddle_margin(2)<0.55)
 assert(k.puddle_margin(3)==0)
 k.update_water(0);assert(k.puddle_margin(3)==1)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false
 var actor=v.views[v.controller.selected().id]
 actor.rotation.y=0.0
 var start:float=actor.rotation.y
 v.turn_toward(actor,actor.position+Vector3.RIGHT)
 await create_timer(0.08).timeout
 assert(actor.rotation.y>start and actor.rotation.y<PI/2,"Turn snapped or did not begin")
 await create_timer(0.4).timeout
 assert(absf(actor.rotation.y-PI/2)<0.001,"Turn failed to reach target")
 v.begin_death(actor)
 var body_contacts:=0;var positions:Array=[];var started:=Time.get_ticks_usec()
 for step in 41:
  actor.clock=step*0.1;actor.sample()
  var contacts:Array=actor.snow_contacts()
  for contact in contacts:
   assert(contact.clearance>=0 and contact.length>0 and contact.width>0)
   if ":body:" in contact.id:body_contacts+=1;positions.append(Vector2(contact.x,contact.z))
 assert(body_contacts>0,"Death stopped sending body contacts")
 actor.action="prone"
 assert(not actor.snow_contacts().is_empty(),"Prone body stopped sending contacts")
 actor.action="death"
 var elapsed:float=(Time.get_ticks_usec()-started)/1000.0
 print("SNOW_CONTACT_REVISION_PASS contacts=",body_contacts," sample41_ms=",elapsed," turn, height-aware sweep, retained base, graded puddles")
 app.show_setup();await process_frame;await process_frame
 root.get_node("EvaluationShutdown").shutdown()
