extends VBoxContainer
signal clip_dropped(id:String)
var valid_clip:Callable
func _init():mouse_filter=Control.MOUSE_FILTER_STOP
func _can_drop_data(_position:Vector2,data:Variant)->bool:
 return data is Dictionary and data.get("type")=="application/x-workshop-clip" and data.get("clipId") is String and valid_clip.is_valid() and valid_clip.call(data.clipId)
func _drop_data(position:Vector2,data:Variant):
 if _can_drop_data(position,data):
  clip_dropped.emit(data.clipId)
