extends Node2D

const FONT = preload("res://fonts/press-start-2p.ttf")
var entries: Array[Dictionary] = []

func _ready():
 z_index=100
 get_parent().combat_event.connect(on_event)
 set_process(false)

func on_event(kind:String, _id:String, data:Dictionary):
 if kind!="impact":return
 var outcome:Dictionary=data.get("outcome",{})
 var amount:=int(outcome.get("damage",0))
 var target:Node3D=get_parent().views.get(outcome.get("target_id",""))
 if amount<=0 or not outcome.get("hit",false) or not is_instance_valid(target) or not target.is_visible_in_tree():return
 entries.append({"target":target,"text":"-%d dmg"%amount,"remaining":1.0})
 set_process(true)
 queue_redraw()

func _process(delta:float):
 for i in range(entries.size()-1,-1,-1):
  entries[i].remaining-=delta
  if entries[i].remaining<=0 or not is_instance_valid(entries[i].target):entries.remove_at(i)
 set_process(not entries.is_empty())
 queue_redraw()

func _draw():
 var camera:Camera3D=get_parent().camera
 var viewport:=get_viewport_rect().size
 var stacks:Dictionary={}
 for entry in entries:
  var actor=entry.target
  if not is_instance_valid(actor) or not actor.is_visible_in_tree():continue
  var head:Vector3=actor.global_position+Vector3.UP*float(actor.definition.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD
  if camera.is_position_behind(head):continue
  var point:=camera.unproject_position(head)
  if point.x<0 or point.x>viewport.x or point.y>viewport.y or point.y<0:continue
  var line:int=stacks.get(actor,0)
  stacks[actor]=line+1
  var width:=FONT.get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
  var pos:=Vector2(clampf(point.x-width*.5,4,viewport.x-width-4),maxf(20,point.y-8)-line*19)
  if pos.y<18:pos.y=20+line*19
  draw_string_outline(FONT,pos.round(),entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,3,Color("140204"))
  draw_string(FONT,pos.round(),entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ff4a52"))
