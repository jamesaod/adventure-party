extends Button
var clip_data:Dictionary={}
func _get_drag_data(_position:Vector2):
 var label:=Label.new();label.text=text;set_drag_preview(label)
 return clip_data.duplicate(true)
