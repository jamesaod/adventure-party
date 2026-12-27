extends Node3D
const Job=preload("res://world_maps/trails/trail_job.gd")
var editor
var paths=[]
var draft=[]
var draft_redo=[]
var preview:MeshInstance3D
var controls:VBoxContainer
var feedback:Label
var width_control:HBoxContainer
var job
var thread:Thread
var busy=false
var requested=false
var revision=0
var running_revision=0
var bounds=Vector4(0,0,1,1)
var running_bounds=Vector4.ZERO
var mask:Image
var texture:ImageTexture
var grass_height:Image
var dirt_height:Image
func _ready():
 preview=MeshInstance3D.new();preview.name="TrailDraft";add_child(preview)
 grass_height=load("res://world_maps/assets/meshy_grass/height.png").get_image()
 dirt_height=load("res://world_maps/assets/meshy_dirt/height.png").get_image()
func make_ui(parent:Container):
 controls=VBoxContainer.new();parent.add_child(controls)
 editor.add_button(controls,"Place dirt trail",func():editor.set_tool(7))
 var label=Label.new();label.text="Trail width";controls.add_child(label)
 width_control=preload("res://world_maps/distance_control.gd").new();width_control.min_value=.15;width_control.max_value=3.;width_control.value=.5;controls.add_child(width_control)
 var row=HBoxContainer.new();controls.add_child(row)
 editor.add_button(row,"Finish trail",finish);editor.add_button(row,"Cancel",cancel_draft)
 feedback=Label.new();feedback.custom_minimum_size.x=280;feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;controls.add_child(feedback)
 feedback.text="Click at least two hexes, then Finish trail."
 editor.add_button(controls,"Apply width to last trail",apply_width)
 editor.add_button(controls,"Clear trails",clear_trails)
func add_point(c:Vector2i):
 if draft.size()>=64:editor.status.text="Maximum 64 trail points.";return
 var p=editor.gen.center(c)
 if not draft.is_empty() and Vector2(p.x,p.z).distance_to(Vector2(draft[-1].x,draft[-1].y))<.05:return
 draft.append({"x":p.x,"y":p.z});draft_redo.clear();draw_preview()
 editor.status.text="Trail: %d points. Finish places it; Esc cancels."%draft.size()
 feedback.text=editor.status.text
func draw_preview():
 if draft.is_empty():preview.mesh=null;return
 var points=Job.points_for({"points":draft}) if draft.size()>1 else PackedVector2Array([Vector2(draft[0].x,draft[0].y)])
 var mesh=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINES)
 var last=Vector3.ZERO
 for i in points.size():
  var p=Vector3(points[i].x,0,points[i].y);p.y=ground_height(p)+.04
  if i>0:mesh.surface_add_vertex(last);mesh.surface_add_vertex(p)
  else:
   mesh.surface_add_vertex(p-Vector3(.08,0,0));mesh.surface_add_vertex(p+Vector3(.08,0,0))
  last=p
 mesh.surface_end();preview.mesh=mesh
 var material=StandardMaterial3D.new();material.albedo_color=Color(1.,.6,.15);material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;material.no_depth_test=true;preview.material_override=material
func ground_height(p:Vector3)->float:
 var c=editor.gen.from_world(p)
 return editor.gen.height(c,p) if editor.gen.cells.has(editor.gen.key(c)) else 0.
func route_error(path:Dictionary)->String:
 var points=Job.points_for(path)
 var last=Vector3.ZERO
 for i in points.size():
  var p=Vector3(points[i].x,0,points[i].y)
  if not editor.inside_map(editor.gen.from_world(p)):return "Trail leaves the map. Choose points inside the board."
  p.y=ground_height(p)
  if editor.streams.grass_bank(p).y>.0005:return "Trail crosses water. Move its points onto dry ground or the bank."
  if i>0 and absf(p.y-last.y)>.18:return "Trail crosses a cliff. Route it over a ramp."
  last=p
 return ""
func show_error(message:String):
 editor.status.text=message;feedback.text=message
func finish():
 if draft.size()<2:show_error("Place at least two trail points.");return
 if paths.size()>=32:show_error("Maximum 32 trails.");return
 if editor.streams.busy or not editor.pending.is_empty():show_error("Wait for terrain regeneration, then Finish trail.");return
 var path={"points":draft.duplicate(true),"width":width_control.value}
 var error=route_error(path)
 if not error.is_empty():show_error(error);return
 editor.snapshot();paths.append(path);discard_draft();request();editor.set_tool(0)
 editor.status.text="Trail placed. Undo removes it."
func apply_width():
 if paths.is_empty():editor.status.text="Place a trail first.";return
 editor.snapshot();paths[-1].width=width_control.value;request()
func clear_trails():
 if paths.is_empty():discard_draft();return
 editor.snapshot();paths.clear();discard_draft();request()
func undo_point():
 if draft.is_empty():editor.status.text="No trail points to undo. Esc exits placement.";return
 draft_redo.append(draft.pop_back());draw_preview()
func redo_point():
 if draft_redo.is_empty():return
 draft.append(draft_redo.pop_back());draw_preview()
func discard_draft():
 draft.clear();draft_redo.clear()
 if preview:preview.mesh=null
func cancel_draft():
 discard_draft();editor.set_tool(0);editor.status.text="Trail placement cancelled."
func request():
 revision+=1;requested=true;busy=true
 if paths.is_empty():mask=null;texture=null;bind();editor.stack.update_paths()
func bind():
 if not editor.material:return
 var materials=[editor.material]
 if editor.streams.bed and editor.streams.bed.material_override:materials.append(editor.streams.bed.material_override)
 for mat in materials:
  mat.set_shader_parameter("trails_enabled",not editor.stack.uses_path() and not paths.is_empty() and texture!=null)
  mat.set_shader_parameter("trail_coverage",texture)
  mat.set_shader_parameter("trail_bounds",bounds)
  for kind in ["albedo","normal","height","ao"]:
   mat.set_shader_parameter("trail_"+kind,load("res://world_maps/assets/meshy_dirt/"+kind+".png"))
func _process(_delta):
 if thread and not thread.is_alive():
  var image=thread.wait_to_finish();thread=null;job=null
  if running_revision==revision:
   mask=image;texture=ImageTexture.create_from_image(image);bounds=running_bounds;bind();editor.stack.update_paths()
   editor.combat_grass.rebuild(editor)
 if requested and thread==null:
  requested=false
  if paths.is_empty():editor.combat_grass.rebuild(editor)
  else:
   var lo=Vector2(INF,INF);var hi=-lo
   for c in editor.map_coords():
    for edge in 6:
     var p=editor.gen.corner(c,edge);lo=lo.min(Vector2(p.x,p.z));hi=hi.max(Vector2(p.x,p.z))
   running_bounds=Vector4(lo.x,lo.y,hi.x-lo.x,hi.y-lo.y);running_revision=revision
   job=Job.new();job.paths=paths.duplicate(true);job.bounds=running_bounds
   job.resolution=clampi(maxi(editor.map_width,editor.map_length)*48,512,2048)
   thread=Thread.new()
   if thread.start(job.run)!=OK:thread=null;editor.status.text="Could not start trail mask worker."
 busy=requested or thread!=null
func _exit_tree():
 if thread:thread.wait_to_finish()
static func sample(image:Image,uv:Vector2,repeat=false)->float:
 if repeat:uv=Vector2(fposmod(uv.x,1.),fposmod(uv.y,1.))
 var p=uv*Vector2(image.get_width(),image.get_height())-Vector2(.5,.5)
 var x=floori(p.x);var y=floori(p.y);var f=p-Vector2(x,y)
 var v=[]
 for dy in 2:
  for dx in 2:
   var ix=posmod(x+dx,image.get_width()) if repeat else clampi(x+dx,0,image.get_width()-1)
   var iy=posmod(y+dy,image.get_height()) if repeat else clampi(y+dy,0,image.get_height()-1)
   v.append(image.get_pixel(ix,iy).r)
 return lerpf(lerpf(v[0],v[1],f.x),lerpf(v[2],v[3],f.x),f.y)
func sample_grass_height(uv:Vector2)->float:
 if editor.texture_style!=7:return sample(grass_height,uv,true)
 var cell=uv.floor();var f=uv-cell
 var cells:Array;var weights:Vector3
 if f.x+f.y<1.:
  cells=[cell,cell+Vector2(1,0),cell+Vector2(0,1)];weights=Vector3(1.-f.x-f.y,f.x,f.y)
 else:
  cells=[cell+Vector2.ONE,cell+Vector2(0,1),cell+Vector2(1,0)];weights=Vector3(f.x+f.y-1.,1.-f.x,1.-f.y)
 weights=weights*weights*weights*weights;weights/=weights.x+weights.y+weights.z
 var value=0.
 for i in 3:
  var c=cells[i]
  var nx=posmod(int(c.x)*127+int(c.y)*311,4093);var ny=posmod(int(c.x)*269+int(c.y)*183,4093)
  var offset=Vector2(posmod(nx*nx+7*nx+23,4093),posmod(ny*ny+7*ny+23,4093))/4093.
  value+=sample(grass_height,uv+offset,true)*weights[i]
 return value
func weight(p:Vector3)->float:
 if mask==null or paths.is_empty():return 0.
 var uv=(Vector2(p.x,p.z)-Vector2(bounds.x,bounds.y))/Vector2(bounds.z,bounds.w)
 if uv.x<0 or uv.y<0 or uv.x>1 or uv.y>1:return 0.
 var coverage=sample(mask,uv)
 if coverage<=.001:return 0.
 if coverage>=.999:return 1.
 var c=editor.gen.from_world(p)
 var surface_uv=editor.gen.grass_uv(c,p)/1.5
 var hg=sample_grass_height(surface_uv) if editor.texture_style>=3 else .5
 var hd=sample(dirt_height,surface_uv,true)
 var score=2.*(coverage-.5)+(hd-hg)*2.8*4.*coverage*(1.-coverage)
 return smoothstep(-.04,.04,score)
func excludes_grass(p:Vector3)->bool:
 if paths.is_empty() or mask==null:return false
 var state=editor.streams.grass_bank(p)/.4921259843
 var mud=editor.streams.bank_mud_coverage(p)
 return state.y<=.0005 and weight(p)*(1.-mud)>.5
static func valid(value)->bool:
 if not value is Array or value.size()>32:return false
 for path in value:
  if not path is Dictionary or not path.has_all(["points","width"]):return false
  if not (path.width is int or path.width is float) or not is_finite(float(path.width)) or path.width<.15 or path.width>3.:return false
  if not path.points is Array or path.points.size()<2 or path.points.size()>64:return false
  for p in path.points:
   if not p is Dictionary or not p.has_all(["x","y"]):return false
   for key in ["x","y"]:
    if not (p[key] is float or p[key] is int) or not is_finite(float(p[key])) or absf(p[key])>150.:return false
 return true

static func same_recipe(a,b)->bool:
 # JSON number formatting may round the final binary digits; this tolerance is
 # less than one ten-thousandth of an inch and does not skip actual map edits.
 if (a is int or a is float) and (b is int or b is float):return absf(float(a)-float(b))<.000001
 if a is Dictionary and b is Dictionary:
  if a.size()!=b.size():return false
  for key in a:
   if not b.has(key) or not same_recipe(a[key],b[key]):return false
  return true
 if a is Array and b is Array:
  if a.size()!=b.size():return false
  for i in a.size():
   if not same_recipe(a[i],b[i]):return false
  return true
 return a==b
