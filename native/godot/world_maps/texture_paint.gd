extends Node3D
var editor
var image:Image
var texture:ImageTexture
var active=false
var cached_data={}
var dirty=true
var last=Vector3(INF,0,0)
var target=1
var radius_feet=4.
var strength=.6
var hardness=.5
var erase=false
var cursor:MeshInstance3D
var targets:OptionButton
const BOUNDS=Vector4(-64.,-64.,128.,128.)
const RESOLUTION=2048
func _ready():
 image=Image.create(RESOLUTION,RESOLUTION,false,Image.FORMAT_RGBA8)
 texture=ImageTexture.create_from_image(image)
 cursor=MeshInstance3D.new();add_child(cursor)
 var mat=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color(1.,.8,.2);mat.no_depth_test=true;cursor.material_override=mat
func build(box):
 var actions=HBoxContainer.new();box.add_child(actions)
 editor.add_button(actions,"Paint",func():erase=false;editor.set_tool(8))
 editor.add_button(actions,"Erase",func():erase=true;editor.set_tool(8))
 editor.add_button(actions,"Done",func():editor.set_tool(0))
 targets=OptionButton.new()
 for title in ["Base material","Layer A","Layer B"]:targets.add_item(title)
 targets.select(target);targets.item_selected.connect(func(i):target=i);box.add_child(targets)
 add_slider(box,"Brush radius (ft)",.5,20.,.5,radius_feet,func(v):radius_feet=v)
 add_slider(box,"Strength",.05,1.,.05,strength,func(v):strength=v)
 add_slider(box,"Hardness",0.,1.,.05,hardness,func(v):hardness=v)
 var row=HBoxContainer.new();box.add_child(row)
 editor.add_button(row,"Fill target",fill_target)
 editor.add_button(row,"Clear paint",clear_paint)
 var note=Label.new();note.text="Drag to paint. Shift temporarily erases. Esc exits.\nOne stroke = one Undo. Erase restores automatic variation.";note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(note)
func add_slider(box,title,low,high,step,value,callback):
 var label=Label.new();label.text=title+": "+str(value);box.add_child(label)
 var slider=HSlider.new();slider.min_value=low;slider.max_value=high;slider.step=step;slider.value=value;box.add_child(slider)
 slider.value_changed.connect(func(v):label.text=title+": "+str(v);callback.call(v))
func bind():
 for mat in [editor.material,editor.streams.bed.material_override]:
  if mat:mat.set_shader_parameter("grass_paint_mask",texture);mat.set_shader_parameter("grass_paint_bounds",BOUNDS)
func data():
 if dirty:cached_data={"png":Marshalls.raw_to_base64(image.save_png_to_buffer())};dirty=false
 return cached_data.duplicate()
func restore(data):
 end_stroke()
 var restored=Image.new()
 if data is Dictionary and data.has("png") and str(data.png).length()<24000000 and restored.load_png_from_buffer(Marshalls.base64_to_raw(data.png))==OK and restored.get_size()==Vector2i(RESOLUTION,RESOLUTION):
  restored.convert(Image.FORMAT_RGBA8);image=restored
 else:image.fill(Color(0,0,0,0))
 dirty=true;texture.update(image);bind()
func fill_target():
 editor.snapshot();var color=Color(0,0,0,1);color[target]=1.;image.fill(color);upload()
func clear_paint():
 editor.snapshot();image.fill(Color(0,0,0,0));upload()
func point(screen):
 var c=editor.pick(screen)
 if not editor.inside_map(c):return Vector3(INF,0,0)
 var origin=editor.camera.project_ray_origin(screen);var direction=editor.camera.project_ray_normal(screen)
 var center=editor.gen.center(c);center.y=editor.gen.height(c,center)
 var n=editor.gen.normal(c);var denom=n.dot(direction)
 if absf(denom)<.00001:return Vector3(INF,0,0)
 return origin+direction*(n.dot(center-origin)/denom)
func handle(event):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   var p=point(event.position)
   if is_finite(p.x):editor.snapshot();active=true;last=p;stamp(p,erase or event.shift_pressed);upload()
  else:end_stroke()
  get_viewport().set_input_as_handled()
 if event is InputEventMouseMotion and active:
  var p=point(event.position)
  if is_finite(p.x):
   var spacing=maxf(.04,radius_feet*.15*.2);var distance=last.distance_to(p)
   if distance>=spacing:
    var count=ceili(distance/spacing)
    for i in range(1,count+1):stamp(last.lerp(p,float(i)/count),erase or event.shift_pressed)
    last=p;upload()
  get_viewport().set_input_as_handled()
func upload():dirty=true;texture.update(image);bind()
func end_stroke():active=false;last=Vector3(INF,0,0)
func stamp(p,erasing):
 var radius=radius_feet*.15
 var center=(Vector2(p.x,p.z)-Vector2(BOUNDS.x,BOUNDS.y))/BOUNDS.z*RESOLUTION
 var pixels=radius/BOUNDS.z*RESOLUTION
 for y in range(maxi(0,floori(center.y-pixels)),mini(RESOLUTION,ceili(center.y+pixels)+1)):
  for x in range(maxi(0,floori(center.x-pixels)),mini(RESOLUTION,ceili(center.x+pixels)+1)):
   var distance=Vector2(x+.5,y+.5).distance_to(center)/pixels
   if distance>1.:continue
   var amount=strength*(1.-smoothstep(minf(hardness,.999),1.,distance))
   var old=image.get_pixel(x,y)
   if erasing:old*=1.-amount
   else:
    var desired=Color(0,0,0,1);desired[target]=1.;old=old.lerp(desired,amount)
   image.set_pixel(x,y,old)
func _process(_delta):
 cursor.visible=editor.mode==8 and not editor.video_settings.is_open() and get_viewport().gui_get_hovered_control()==null
 if not cursor.visible:return
 var p=point(get_viewport().get_mouse_position())
 if not is_finite(p.x):cursor.hide();return
 var mesh=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
 for i in 65:
  var q=p+Vector3(cos(i*TAU/64.),0,sin(i*TAU/64.))*radius_feet*.15
  var c=editor.gen.from_world(q);q.y=editor.gen.height(c,q)+.025;mesh.surface_add_vertex(q)
 mesh.surface_end();cursor.mesh=mesh
