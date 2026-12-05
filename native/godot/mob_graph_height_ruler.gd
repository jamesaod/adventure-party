extends Control
# Screen-space ruler calibrated against the preview camera and authored standing height.
var editor:Control
func _ready():clip_contents=true;mouse_filter=Control.MOUSE_FILTER_IGNORE;custom_minimum_size.x=65
func _draw():
 if not is_instance_valid(editor.actor) or editor.document.is_empty():return
 var metres:float=float(editor.document.height)
 var world_height:float=float(editor.actor.definition.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD*editor.actor.scale.y
 var bottom:Vector2=editor.camera.unproject_position(editor.actor.global_position)
 var top:Vector2=editor.camera.unproject_position(editor.actor.global_position+Vector3.UP*world_height)
 var factor:float=size.y/maxf(1,editor.preview.size.y)
 var y0:float=bottom.y*factor;var y1:float=top.y*factor
 var color:=Color("d7b66b");var font=ThemeDB.fallback_font;var x:float=size.x-12
 draw_line(Vector2(x,y0),Vector2(x,y1),color,1)
 var feet:float=metres/.3048
 var label_every:int=maxi(1,int(ceil(16.0/maxf(1.0,absf(y0-y1)/maxf(.01,feet)))))
 for tick in range(int(floor(feet))+1):
  var y:float=lerpf(y0,y1,tick/maxf(.001,feet))
  draw_line(Vector2(x-6,y),Vector2(x+5,y),color,1)
  if tick%label_every==0:draw_string(font,Vector2(3,y+4),str(tick)+" ft",HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)
 draw_line(Vector2(x-8,y1),Vector2(x+5,y1),Color.WHITE,2)
 draw_string(font,Vector2(1,maxf(14,y1-7)),"%d′ %.1f″"%[int(feet),fmod(metres/.0254,12)],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
