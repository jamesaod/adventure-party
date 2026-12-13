extends VBoxContainer
var hud
var size_label:Label
var last_size:=Vector2i.ZERO
func choice(title:String,items:Array,callback:Callable)->OptionButton:
 var o:=OptionButton.new();o.name=title
 for item in items:o.add_item(item)
 add_child(o);o.item_selected.connect(callback);return o
func _ready():
 name="Experiments"
 hud.label(self,"Optional rendering tests",Color.WHITE,16)
 choice("VideoResolution",["Resolution: Previous minimum","Resolution: Match display pixels"],func(i):hud.legacy_render_floor=i==0;hud.sync_resolution();update_size())
 size_label=hud.label(self,"",Color("b9c9d9"),12);update_size()
 choice("VideoFSRQuality",["FSR: Off (restore MSAA)","FSR: Native AA (100%)","FSR: Quality (67%)","FSR: Balanced (59%)","FSR: Performance (50%)"],func(i):
  hud.fsr_scale=[1.,1.,1./1.5,1./1.7,.5][i];hud.set_native_fsr(i!=0);update_size())
 var vrs:=choice("VideoVRS",["VRS: Off","VRS: Conservative outer region","VRS: 2x2 shading everywhere"],set_vrs)
 # Pinned 4.6.1 RD Features enum: SUPPORTS_ATTACHMENT_VRS=2; not bound by name.
 var rd=RenderingServer.get_rendering_device()
 if rd==null or not rd.has_feature(2):
  vrs.disabled=true;vrs.tooltip_text="This GPU/renderer does not support attachment VRS."
 hud.label(self,"VRS reduces shading detail; it does not remove polygons.",Color("b9c9d9"),12)
 var lod_status=hud.label(self,"Original tree meshes",Color("b9c9d9"),12)
 choice("VideoTreeLOD",["Tree LOD: Original","Tree LOD: Automatic","Tree LOD: Aggressive test"],func(i):
  if not is_instance_valid(hud.view) or not is_instance_valid(hud.view.outdoor_view):return
  var outdoor=hud.view.outdoor_view;outdoor.tree_lod_mode=i
  var count=preload("res://tree_lod_experiment.gd").apply(outdoor,i)
  if is_instance_valid(outdoor.object_snow):outdoor.object_snow.rebind()
  lod_status.text="%d mesh instances: %s"%[count,"original restored" if i==0 else "LOD enabled"])
 choice("VideoTexturedGrass",["Grass: Original geometry","Grass: Normal-mapped texture only","Grass: Texture + existing blades"],func(i):
  if is_instance_valid(hud.view) and is_instance_valid(hud.view.outdoor_view):hud.view.outdoor_view.set_textured_grass(i))
 for setting in [["Grass texture scale",.75,6.,3.,"textured_grass_scale"],["Grass relief",0.,1.5,.8,"textured_grass_relief"]]:
  var title=hud.label(self,setting[0],Color("b9c9d9"),12)
  var slider:=HSlider.new();slider.min_value=setting[1];slider.max_value=setting[2];slider.step=.05;slider.value=setting[3];add_child(slider)
  slider.value_changed.connect(func(value):
   title.text=setting[0]+": %.2f"%value
   if is_instance_valid(hud.view) and is_instance_valid(hud.view.outdoor_view):hud.view.outdoor_view.ground_material.set_shader_parameter(setting[4],value))
 var async_button:=CheckButton.new();async_button.text="Async compute: requires engine work";async_button.disabled=true;add_child(async_button)
 async_button.tooltip_text="No safe runtime async-queue switch exists for our effects. This is not an active test."
 hud.label(self,"Change one setting at a time. Defaults remain unchanged.",Color("b9c9d9"),12)
func update_size():
 if size_label!=null:size_label.text="3D output: %d x %d | internal scale: %d%%"%[hud.world.size.x,hud.world.size.y,roundi(hud.world.scaling_3d_scale*100)]
func set_vrs(mode:int):
 if mode==0:hud.world.vrs_mode=Viewport.VRS_DISABLED;hud.world.vrs_texture=null;return
 var map:=Image.create(64,64,false,Image.FORMAT_RGBA8)
 for y in 64:
  for x in 64:
   var outer:=Vector2((x-31.5)/32.,(y-31.5)/32.).length()>.85
   map.set_pixel(x,y,Color(1./3.,1./3.,0) if mode==2 else (Color(1./3.,0,0) if outer else Color.BLACK))
 hud.world.vrs_texture=ImageTexture.create_from_image(map);hud.world.vrs_mode=Viewport.VRS_TEXTURE
func _process(_delta):
 if not is_visible_in_tree():return
 update_size()
 var fsr=hud.find_child("CombatFSR",true,false)
 var selected:=0
 if fsr.button_pressed:
  selected=1
  for i in range(2,5):
   if is_equal_approx(hud.world.scaling_3d_scale,[1.,1.,1./1.5,1./1.7,.5][i]):selected=i
 get_node("VideoFSRQuality").select(selected)
