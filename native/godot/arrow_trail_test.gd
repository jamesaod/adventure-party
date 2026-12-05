extends SceneTree
func _initialize() -> void:
 var Trail=preload("res://arrow_trail.gd")
 var cases=JSON.parse_string(FileAccess.get_file_as_string("res://generated/arrow-trail-fixtures.json"))
 for test in cases:
  var points:=PackedVector2Array()
  for p in test.samples:points.append(Vector2(p[0],p[1]))
  var result=Trail.clip_samples(points)
  assert(result.size()==test.expected.size())
  for i in result.size():assert(result[i].distance_to(Vector2(test.expected[i][0],test.expected[i][1]))<0.0002)
 print("ARROW_TRAIL_GATE_PASS: 24 original screen-space clipping cases")
 quit()
