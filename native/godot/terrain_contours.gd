extends RefCounted
# Presentation-only trial. Launch without AP_GENTLE_CONTOURS to restore flat land.
const SIZE=256
const SPAN=128.0
const STEP=SPAN/SIZE
const MAX_RISE=.28 # world units: approximately 57 cm at the authored conversion
static var enabled:bool=OS.get_environment("AP_GENTLE_CONTOURS")=="1" or bool(ProjectSettings.get_setting("terrain_trial/gentle_contours",false))
static var distances:=PackedFloat32Array()
static func build(sample:Callable)->void:
 distances=PackedFloat32Array()
 if not enabled:return
 distances.resize(SIZE*SIZE);distances.fill(10000.)
 var found:=false
 for z in SIZE:
  for x in SIZE:
   var state:Vector2=sample.call(-64.+(x+.5)*STEP,-64.+(z+.5)*STEP)
   if state.x>.005 or state.y>.001:distances[z*SIZE+x]=0.;found=true
 if not found:distances.fill(0.);return
 for z in SIZE:
  for x in SIZE:
   var i:int=z*SIZE+x
   if x>0:distances[i]=minf(distances[i],distances[i-1]+STEP)
   if z>0:distances[i]=minf(distances[i],distances[i-SIZE]+STEP)
   if x>0 and z>0:distances[i]=minf(distances[i],distances[i-SIZE-1]+STEP*sqrt(2.))
   if x<SIZE-1 and z>0:distances[i]=minf(distances[i],distances[i-SIZE+1]+STEP*sqrt(2.))
 for z in range(SIZE-1,-1,-1):
  for x in range(SIZE-1,-1,-1):
   var i:int=z*SIZE+x
   if x<SIZE-1:distances[i]=minf(distances[i],distances[i+1]+STEP)
   if z<SIZE-1:distances[i]=minf(distances[i],distances[i+SIZE]+STEP)
   if x<SIZE-1 and z<SIZE-1:distances[i]=minf(distances[i],distances[i+SIZE+1]+STEP*sqrt(2.))
   if x>0 and z<SIZE-1:distances[i]=minf(distances[i],distances[i+SIZE-1]+STEP*sqrt(2.))
static func lift(x:float,z:float)->float:
 if not enabled or distances.is_empty():return 0.
 var p:=Vector2((x+64.)/STEP-.5,(z+64.)/STEP-.5)
 var ix:=floori(p.x);var iz:=floori(p.y);var f:=p-Vector2(ix,iz)
 var a:float=distances[clampi(iz,0,SIZE-1)*SIZE+clampi(ix,0,SIZE-1)]
 var b:float=distances[clampi(iz,0,SIZE-1)*SIZE+clampi(ix+1,0,SIZE-1)]
 var c:float=distances[clampi(iz+1,0,SIZE-1)*SIZE+clampi(ix,0,SIZE-1)]
 var d:float=distances[clampi(iz+1,0,SIZE-1)*SIZE+clampi(ix+1,0,SIZE-1)]
 var distance:float=lerpf(lerpf(a,b,f.x),lerpf(c,d,f.x),f.y)
 var rise:float=smoothstep(.8,12.,distance)
 var wave:float=.032*sin(x*.34+z*.13)+.018*sin(z*.49-x*.19)
 return rise*(MAX_RISE+wave)
static func deform(source:ArrayMesh)->ArrayMesh:
 if not enabled:return source
 var result:=ArrayMesh.new()
 for surface in source.get_surface_count():
  var arrays:Array=source.surface_get_arrays(surface)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
  for i in vertices.size():
   var p:Vector3=vertices[i];vertices[i].y+=lift(p.x,p.z)
   if normals.size()==vertices.size():
    var dx:float=(lift(p.x+.1,p.z)-lift(p.x-.1,p.z))/.2
    var dz:float=(lift(p.x,p.z+.1)-lift(p.x,p.z-.1))/.2
    normals[i]=(normals[i]+Vector3(-dx,0,-dz)).normalized()
  arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
  result.add_surface_from_arrays(source.surface_get_primitive_type(surface),arrays)
  result.surface_set_material(surface,source.surface_get_material(surface))
 return result
