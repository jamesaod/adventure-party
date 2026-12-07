extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(90).timeout.connect(func():quit(2))
 var Field=preload("res://outdoor_field.gd")
 var C=preload("res://terrain_contours.gd")
 C.enabled=true
 C.build(func(x:float,_z:float)->Vector2:return Vector2(.1,.1) if absf(x)<2. else Vector2.ZERO)
 assert(C.lift(0,0)==0. and C.lift(2,0)==0.)
 for x in [4.,7.,10.,16.]:
  assert(C.lift(x,0)>0. and C.lift(-x,0)>0.)
 assert(C.lift(16,0)<.34)
 var source:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(10,0,0),Vector3(10,0,1),Vector3(11,0,0)])
 arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP]);source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 var altered:ArrayMesh=C.deform(source)
 assert(source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0].y==0.)
 assert(is_equal_approx(altered.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0].y,C.lift(10,0)))
 C.enabled=false;assert(C.lift(10,0)==0. and C.deform(source)==source)
 var field:Dictionary=Field.load_field();var snapshot:String=JSON.stringify(field)
 var flat:float=Field.elevation(-10,0)
 C.enabled=true;C.build(Field.sample)
 assert(is_equal_approx(Field.elevation(-10,0)-flat,C.lift(-10,0)))
 assert(JSON.stringify(field)==snapshot)
 for z in range(-20,21):
  for x in range(-20,21):
   if Field.sample(x,z).y>.001:assert(C.lift(x,z)<.0001,"Waterline changed")
 C.enabled=false;assert(Field.elevation(-10,0)==flat)
 print("TERRAIN_CONTOURS_PASS");quit()
