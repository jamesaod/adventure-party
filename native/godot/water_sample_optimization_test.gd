extends SceneTree
const Field=preload("res://outdoor_field.gd")
func _initialize():call_deferred("run")
func reference_sample(x: float,z: float) -> Vector2:
 if x<Field.field_bounds.x or z<Field.field_bounds.y or x>Field.field_bounds.x+Field.field_bounds.z or z>Field.field_bounds.y+Field.field_bounds.w: return Vector2.ZERO
 var fx: float=(x-Field.field_bounds.x)/Field.field_bounds.z*Field.field_size-0.5; var fz: float=(z-Field.field_bounds.y)/Field.field_bounds.w*Field.field_size-0.5
 var ix:=int(floor(fx)); var iz:=int(floor(fz)); var u:=fx-ix; var v:=fz-iz
 var result:=Vector2.ZERO
 for c in 2:
  var a:=Field.values[(clampi(iz,0,Field.field_size-1)*Field.field_size+clampi(ix,0,Field.field_size-1))*4+c]
  var b:=Field.values[(clampi(iz,0,Field.field_size-1)*Field.field_size+clampi(ix+1,0,Field.field_size-1))*4+c]
  var d:=Field.values[(clampi(iz+1,0,Field.field_size-1)*Field.field_size+clampi(ix,0,Field.field_size-1))*4+c]
  var e:=Field.values[(clampi(iz+1,0,Field.field_size-1)*Field.field_size+clampi(ix+1,0,Field.field_size-1))*4+c]
  result[c]=lerpf(lerpf(a,b,u),lerpf(d,e,u),v)
 return result

func run():
 preload("res://movement_test.gd").run()
 Field.load_field()
 var rng:=RandomNumberGenerator.new();rng.seed=8276
 var points:Array[Vector2]=[]
 for i in 20000:points.append(Vector2(rng.randf_range(-65,65),rng.randf_range(-65,65)))
 for x in [-64.,-63.9375,0.,63.9375,64.,64.001]:
  for z in [-64.,-63.9375,0.,63.9375,64.,64.001]:points.append(Vector2(x,z))
 for point in points:assert(Field.sample(point.x,point.y)==reference_sample(point.x,point.y))
 var reports:Array=[];var checksum:=Vector2.ZERO
 for repeat in 5:
  var started:=Time.get_ticks_usec()
  for point in points:checksum+=reference_sample(point.x,point.y)
  var old_us:=Time.get_ticks_usec()-started
  started=Time.get_ticks_usec()
  for point in points:checksum+=Field.sample(point.x,point.y)
  reports.append({"original_us":old_us,"optimized_us":Time.get_ticks_usec()-started})
 print("WATER_SAMPLE_OPTIMIZATION_PASS exact_samples=",points.size()," timings=",JSON.stringify(reports)," checksum=",checksum)
 quit()
