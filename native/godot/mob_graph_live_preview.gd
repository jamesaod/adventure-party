extends Node
var editor:Control
var baseline_height:float=1
var baseline_axis:String="Y"
var materials:Array[ShaderMaterial]=[]
var rebuild_timer:Timer
var applied_key:String=""
var full_builds:int=0
var last_live_us:int=0
func _ready():
 rebuild_timer=Timer.new();rebuild_timer.one_shot=true;rebuild_timer.wait_time=.15;add_child(rebuild_timer);rebuild_timer.timeout.connect(rebuild)
func capture():
 materials.clear();baseline_height=float(editor.document.height);baseline_axis=str(editor.document.get("modelUpAxis","Y"));applied_key="";full_builds+=1
 # Isolate mutable uniforms from the shared material cache and all other actors.
 for mesh in editor.actor.model.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null:continue
  var ancestor:Node=mesh;var equipment:=false
  while ancestor!=editor.actor.model and ancestor!=null:
   if ancestor.get_meta("workshop_equipment",false):equipment=true;break
   ancestor=ancestor.get_parent()
  if equipment:continue
  for surface in mesh.mesh.get_surface_count():
   var source=mesh.get_active_material(surface)
   if source is ShaderMaterial and source.get_meta("workshop_noon",false):
    var material:ShaderMaterial=source.duplicate()
    if mesh.material_override!=null:mesh.material_override=material
    else:mesh.set_surface_override_material(surface,material)
    materials.append(material)
    if mesh.material_override!=null:break
 apply()
func apply():
 if not is_instance_valid(editor.actor) or editor.document.is_empty():return
 var tone:Dictionary=editor.document.get("modelAppearance",{})
 var key:=JSON.stringify([editor.document.height,tone,editor.document.get("modelUpAxis","Y")])
 if key==applied_key:return
 var start:=Time.get_ticks_usec()
 editor.actor.scale=Vector3.ONE*float(editor.document.height)/maxf(.001,baseline_height)
 var value:=Vector3(deg_to_rad(float(tone.get("hue",0))),float(tone.get("contrast",1)),float(tone.get("brightness",1)))
 for material in materials:material.set_shader_parameter("tone",value)
 applied_key=key;last_live_us=Time.get_ticks_usec()-start
 if str(editor.document.get("modelUpAxis","Y"))!=baseline_axis:rebuild_timer.start()
 else:rebuild_timer.stop()
func rebuild():
 if editor.client.busy:rebuild_timer.start();return
 if str(editor.document.get("modelUpAxis","Y"))!=baseline_axis:await editor.build_preview()
