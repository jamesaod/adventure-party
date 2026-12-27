extends Sprite3D

const SHEET = preload("res://hit_yellow.png")
const FPS := 45.0
var elapsed := 0.0

func _init():
 texture = SHEET
 hframes = 4
 vframes = 4
 frame = 1 # Cell zero is empty.
 pixel_size = 0.65 / (SHEET.get_width() / 4.0)
 billboard = BaseMaterial3D.BILLBOARD_ENABLED
 shaded = false
 cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta):
 elapsed += delta
 var cell := 1 + int(elapsed * FPS)
 if cell >= hframes * vframes:
  queue_free()
 else:
  frame = cell
