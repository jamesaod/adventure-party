extends SceneTree
func _initialize() -> void:
 var mask=load("res://water_distance_mask.gd").new()
 mask.put(1,[[Vector2(-1,0.0625),Vector2(1,0.0625)]])
 mask.update()
 assert(mask.image.get_width()==1024 and mask.image.get_format()==Image.FORMAT_RF)
 assert(mask.image.get_pixel(512,512).r<0.3)
 assert(mask.image.get_pixel(512,515).r==1.0)
 assert(absf(mask.image.get_pixel(512,511).r-mask.image.get_pixel(512,513).r)<0.00001)
 var revision:int=mask.revision;mask.update();assert(mask.revision==revision)
 mask.remove(1);mask.update();assert(mask.image.get_pixel(512,512).r==1.0)
 print("WATER_MASK_GATE_PASS: source dimensions/encoding, round-segment coverage, symmetry, retained update and removal")
 quit()
