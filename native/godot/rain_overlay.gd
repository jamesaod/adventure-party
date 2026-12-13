extends Control
## Browser drawRainWeather port: bounded 660 cached soft streaks, viewport space.
var view:Node
var intensity:=0.0
var wind:=0.0
var elapsed:=0.0
var drift:=0.0
var seeds:Array[Vector4]=[]
var sprite:ImageTexture
var audio_layers:Array[AudioStreamPlayer]=[]
var wind_audio:Array[AudioStreamPlayer]=[]
var gust_rng:=RandomNumberGenerator.new()
var gust_wait:=2.0
var gust_age:=0.0
var gust_rise:=1.0
var gust_fall:=1.0
var gust_start:=0.72
var gust_peak:=0.72
var gust_settle:=0.72
var audio_gust:=0.72
func hash_value(value:float)->float:return fposmod(sin(value*12.9898+78.233)*43758.5453123,1.0)
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE;clip_contents=true
 var image:=Image.create(8,64,false,Image.FORMAT_RGBA8)
 for y in 64:
  var t:=float(y)/63
  var a:=lerpf(0,0.35,t/0.35) if t<0.35 else lerpf(0.35,1,(t-0.35)/0.43) if t<0.78 else (1-t)/0.22
  for x in 8:image.set_pixel(x,y,Color(1,1,1,a*(1-abs(float(x)/7*2-1))))
 sprite=ImageTexture.create_from_image(image)
 gust_rng.seed=8276
 for layer in ["low","mid","high"]:
  var player:=AudioStreamPlayer.new()
  var stream:AudioStreamWAV=load("res://generated/audio/wind-"+layer+".wav").duplicate()
  stream.loop_mode=AudioStreamWAV.LOOP_FORWARD;stream.loop_begin=0;stream.loop_end=96000
  player.stream=stream;player.volume_linear=0;add_child(player);wind_audio.append(player)
 for layer in ["body","hiss"]:
  var player:=AudioStreamPlayer.new()
  var stream:AudioStreamWAV=load("res://generated/audio/rain-"+layer+".wav").duplicate()
  stream.loop_mode=AudioStreamWAV.LOOP_FORWARD;stream.loop_begin=0;stream.loop_end=96000
  player.stream=stream;player.volume_linear=0;add_child(player);audio_layers.append(player)
 for i in 660:seeds.append(Vector4(hash_value(i+11.3),hash_value(i+91.7),hash_value(i+213.1),0.7+0.3*hash_value(i+74.1)))
func wind_sound(delta:float)->void:
 var active:bool=wind>0 and is_instance_valid(view) and is_instance_valid(view.audio) and view.audio.enabled
 if active:
  gust_wait-=delta;gust_age+=delta
  if gust_wait<=0:
   gust_wait=gust_rng.randf_range(1.2,4.4);gust_age=0;gust_start=audio_gust
   gust_rise=gust_rng.randf_range(0.55,1.7);gust_fall=gust_rng.randf_range(0.8,2.6)
   gust_peak=0.88+gust_rng.randf()*(0.38+0.25*wind);gust_settle=gust_rng.randf_range(0.62,0.8)
  audio_gust=lerpf(gust_start,gust_peak,clampf(gust_age/gust_rise,0,1)) if gust_age<gust_rise else lerpf(gust_peak,gust_settle,clampf((gust_age-gust_rise)/gust_fall,0,1))
 for i in wind_audio.size():
  var weight:=maxf(0,1-abs(wind*2-i))
  var gain:float=weight*(0.18+0.14*wind)*(0.72+(0.24+0.08*wind)*sin(elapsed*TAU*(0.055+0.035*wind)))*audio_gust*(0.125+0.11*wind)*0.52*(2.0/3.0) if active else 0.0
  var player:=wind_audio[i]
  player.volume_linear=move_toward(player.volume_linear,gain,delta*0.1)
  if active and not player.playing:player.play()
  elif not active and player.volume_linear<0.00001:player.stop()
func update_audio(delta:float)->void:
 wind_sound(delta)
 var active:bool=intensity>0 and is_instance_valid(view) and is_instance_valid(view.audio) and view.audio.enabled
 for i in audio_layers.size():
  var player:=audio_layers[i]
  var gain:float=(0.17+0.18*intensity if i==0 else 0.035+0.06*intensity)*(0.0375+0.03*intensity)*0.52 if active else 0.0
  player.volume_linear=move_toward(player.volume_linear,gain,delta*0.05)
  if active and not player.playing:player.play()
  elif not active and player.volume_linear<=0.00001:player.stop()
func _process(delta:float)->void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Rain / screen effects",stamp)

func _profiled_process(delta:float)->void:
 update_audio(delta)
 if intensity<=0 and wind<=0:
  if visible:hide()
  return
 show();elapsed+=minf(delta,0.05)
 drift+=minf(delta,0.05)*145*wind*(0.78+0.17*sin(elapsed*0.75)+0.05*sin(elapsed*1.83))
 queue_redraw()
func _draw()->void:
 if sprite==null:return
 if intensity<=0:return
 var daylight:=1.0;var warmth:=0.0
 if is_instance_valid(view) and is_instance_valid(view.lighting):
  daylight=view.lighting.last_state.get("daylight",1.0)
  warmth=(1.0-view.lighting.last_state.get("warmth",1.0))*daylight
 var color:=Color8(224,214,192) if warmth>0.25 else Color8(151,174,197) if daylight<0.2 else Color8(194,213,225)
 draw_rect(Rect2(Vector2.ZERO,size),Color(28.0/255,38.0/255,54.0/255,0.035+intensity*0.045))
 var speed:=145*wind*(0.78+0.17*sin(elapsed*0.75)+0.05*sin(elapsed*1.83))
 for i in int(round(660*intensity)):
  var s:=seeds[i];var depth:=0.55+s.z*0.75
  var fall:float=(0.20+s.y*0.11)*depth*(0.85+intensity*0.35)
  var motion:=Vector2(speed*0.001*depth,fall)
  var pos:=Vector2(fposmod(s.x*size.x+drift*depth,size.x+120)-60,fposmod(s.y*size.y+elapsed*1000*fall,size.y+70)-35)
  color.a=(0.09+0.23*daylight)*s.w*(0.6+0.4*intensity)
  var width:=1.1+1.15*s.z
  draw_set_transform(pos,-atan2(motion.x,motion.y))
  draw_texture_rect(sprite,Rect2(-width/2,0,width,motion.length()*(30+s.z*12)),false,color)
 draw_set_transform(Vector2.ZERO)
