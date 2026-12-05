extends Button
var clip_id:=""
var loaded:=false
func _get_drag_data(_position:Vector2)->Variant:
 if not loaded:return null
 var preview:=Label.new();preview.text=text;set_drag_preview(preview)
 return {"type":"application/x-workshop-clip","clipId":clip_id}
