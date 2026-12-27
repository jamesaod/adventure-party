extends Node
var failed:=false
func check(value:bool,message:String)->void:
 if not value:failed=true;push_error("FOREST_CHECK_FAILED "+message)
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(240).timeout.connect(func():print("FOREST_TIMEOUT");get_node("/root/EvaluationShutdown").shutdown())
 var Rules=preload("res://movement_rules.gd")
 var field:Dictionary=preload("res://outdoor_field.gd").load_field()
 var border:Dictionary={};var occupied:Dictionary={};var counts:Dictionary={}
 for c in field.cells:
  var p:=Vector2i(c[0],c[1])
  for d in Rules.DIRS:
   if not field.domain.has(Rules.key(p+d)):border[Rules.key(p)]=p;break
 var inner:Dictionary=border.duplicate()
 for p in border.values():
  for d in Rules.DIRS:
   if field.domain.has(Rules.key(p+d)):inner[Rules.key(p+d)]=p+d
 var center:=0;var center_cells:=0
 for c in field.cells:
  if Rules.distance(Vector2i(c[0],c[1]),Vector2i.ZERO)<10:center_cells+=1
 for site in field.trees:
  var k:String=Rules.key(Vector2i(site.cell[0],site.cell[1]))
  check(not occupied.has(k),"duplicate root");occupied[k]=true
  check(preload("res://outdoor_field.gd").dry_tree_site(site.x,site.z),"tree in stream or wet bank "+k)
  counts[site.species]=int(counts.get(site.species,0))+1
  if Rules.distance(Vector2i(site.cell[0],site.cell[1]),Vector2i.ZERO)<10:center+=1
  for season in ["Summer","Fall","Winter"]:
   check(ResourceLoader.exists("res://generated/outdoor/"+site.species+("/" if season=="Summer" else "/"+season.to_lower()+"/")+"tree.gltf"),"missing seasonal asset")
 var dry_border:=0;var occupied_border:=0
 for k in inner:
  var point:Vector3=Rules.world(inner[k])
  if preload("res://outdoor_field.gd").dry_tree_site(point.x,point.z):
   dry_border+=1
   if occupied.has(k):occupied_border+=1
  else:check(not occupied.has(k),"water border occupied "+k)
 check(occupied_border==0,"clear border")
 check(field.trees.size()==ceili(field.tree_evaluation.before_thinning*.5),"half density")
 print("BEFORE_THINNING ",field.tree_evaluation.before_thinning)
 check(counts.size()==6 and not counts.has("fir"),"six SpeedTree models")
 check(float(center)/center_cells<.05,"sparse center")
 print("FOREST_PLACEMENT ",JSON.stringify({"trees":field.trees.size(),"border":inner.size(),"dry_border":dry_border,"occupied_border":occupied_border,"center":center,"center_cells":center_cells,"species":counts}))
 var app=load("res://app.tscn").instantiate();add_child(app)
 var start:=Time.get_ticks_msec();app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var v=app.preview;v.ai.enabled=false;var outdoor=v.outdoor_view
 while not outdoor.snow_system.ready_field:await get_tree().process_frame
 print("FOREST_READY_MS ",Time.get_ticks_msec()-start)
 outdoor.snow_system.paused=true
 for u in v.controller.state.units:check(not occupied.has(Rules.key(Vector2i(u.x,u.y))),"spawn blocked")
 check(outdoor.get_node("Trees").get_child_count()==field.trees.size(),"rendered tree count")
 v.combat_camera.manual();v.combat_camera.set_process(false)
 v.lighting.set_meadow_reference(true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
 v.camera.far=200.;v.camera.near=.05
 var results:Array=[]
 for view in [["combat",Vector3.ZERO,28.],["border",Vector3(-30,0,-22),32.],["whole-map",Vector3.ZERO,112.]]:
  var target:Vector3=view[1];v.camera.position=target+Vector3(0,65,65);v.camera.look_at(target);v.camera.size=view[2]
  for trees_visible in [false,true]:
   outdoor.get_node("Trees").visible=trees_visible
   for i in 40:await get_tree().process_frame
   var times:Array=[];var last:=Time.get_ticks_usec()
   for i in 180:
    await get_tree().process_frame
    var now:=Time.get_ticks_usec();times.append((now-last)/1000.);last=now
   times.sort();var result={"view":view[0],"trees":trees_visible,"median_ms":times[90],"p95_ms":times[171],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}
   results.append(result);print("FOREST_PERFORMANCE ",JSON.stringify(result))
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("user://forest-24-43-"+str(view[0])+".png")
 # Exercise seasonal loads; new species must never receive a maple snow mesh.
 for season in ["Fall","Winter","Summer"]:
  check(outdoor.set_season(season),"season load "+season)
  await get_tree().create_timer(.2).timeout
  for tree in outdoor.get_node("Trees").get_children():
   check(str(tree.get_meta("tree_asset")).begins_with("res://generated/outdoor/") and not tree.has_node("ObjectSnow"),"SpeedTree asset and snow")
 var report=FileAccess.open("user://forest-24-43-performance.json",FileAccess.WRITE);report.store_string(JSON.stringify(results,"  "));report.close()
 app.show_setup();await get_tree().process_frame;await get_tree().process_frame
 print("FOREST_EVALUATION_FAIL" if failed else "FOREST_EVALUATION_PASS")
 get_node("/root/EvaluationShutdown").shutdown()
