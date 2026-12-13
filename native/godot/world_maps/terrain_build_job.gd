extends RefCounted
var revision=0
var generator_script
var cells={}
var seed=0
var rock_size=.24
var flush_cut=true
var support=true
var mutex=Mutex.new()
var cancelled=false
func cancel():
 mutex.lock();cancelled=true;mutex.unlock()
func is_cancelled():
 mutex.lock();var value=cancelled;mutex.unlock();return value
func run()->Dictionary:
 var began=Time.get_ticks_usec()
 var g=generator_script.new()
 g.cells=cells;g.seed=seed;g.rock_size=rock_size
 if g.get("flush_cut_enabled")!=null:
  g.flush_cut_enabled=flush_cut;g.support_enabled=support
 var flat=g.get("flush_cut_enabled")!=null and flush_cut
 for cell in cells.values():
  if absf(float(cell.h))>.00001 or cell.has("ramp"):flat=false;break
 var meshes={};var metadata={}
 for k in cells:
  if is_cancelled():return {"cancelled":true,"revision":revision}
  if flat:
   var c=g.coord(k);var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
   var outline=PackedVector2Array()
   for i in 6:
    var v=g.corner(c,i);outline.append(Vector2(v.x,v.z))
   var indices=Geometry2D.triangulate_polygon(outline)
   for index in indices:
    var uv=outline[index];g.emit_vertex(st,Vector3(uv.x,0.,uv.y),Vector3.UP,c,false)
   meshes[k]=st.commit();g.triangle_count=indices.size()/3;g.accepted=0;g.rejected=0
  else:meshes[k]=g.build(g.coord(k))
  metadata[k]={"triangles":g.triangle_count,"rocks":g.accepted,"rejected":g.rejected}
 if is_cancelled():return {"cancelled":true,"revision":revision}
 var edge={}
 if not flat and g.has_method("is_cut_rock") and g.flush_cut_enabled and not cells.is_empty():
  edge=preload("res://world_maps/cut_edge_mask.gd").calculate(g)
 if is_cancelled():return {"cancelled":true,"revision":revision}
 return {"revision":revision,"generator":g,"meshes":meshes,"meta":metadata,"edge":edge,"elapsed_ms":(Time.get_ticks_usec()-began)/1000.}
