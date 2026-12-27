extends RefCounted
const Library=preload("res://world_maps/material_library.gd")
const BLENDS=["Hard boundary","Soft blend","Height fringe","Noise dissolve","Height dissolve"]
const PLACEMENT=["Brush","Hex","Fill","Noise","Elevation","Slope","Near water","Trail path","Imported mask"]
const N=1024
const LIMIT=8
var editor
var layers=[]
var masks=[]
var selected=-1
var pages:Texture2DArray
var arrays={}
var ids=[]
var array_cache={}
var panel
var list
var search
var shelf
var props
var dialog
var painting=false
var last=Vector3.INF
var legacy_switch
var actions={}
var legacy_panel
var legacy=false
var last_pages=0
func make_layer(id):
 var item=Library.ITEMS[id]
 return {"id":id,"visible":true,"locked":false,"placement":0,"blend":4,"opacity":1.,"repeat_ft":item.get("repeat_ft",10.),"normal":item.get("normal_strength",1.3),"rough":item.get("roughness_floor",.66),"ao":item.get("ao_strength",.7),"spec":item.get("specular",.01),"relief":item.get("relief_in",.7),"cluster":8.,"bias":.22,"seed":17,"size":45.,"coverage":.3,"threshold":1.,"png":""}
func data():
 for i in layers.size():
  if layers[i].png=="":layers[i].png=Marshalls.raw_to_base64(masks[i].save_png_to_buffer())
 return {"version":1,"layers":layers.duplicate(true),"legacy":legacy}
func decode(text):
 var im=Image.new()
 if not text is String or text.length()>4000000:return null
 var bytes=Marshalls.base64_to_raw(text)
 if bytes.size()<24 or bytes.slice(16,24)!=PackedByteArray([0,0,4,0,0,0,4,0]):return null
 if im.load_png_from_buffer(bytes)!=OK or im.get_size()!=Vector2i(N,N):return null
 im.convert(Image.FORMAT_R8)
 return im
func valid(recipe):
 if not recipe is Dictionary or not recipe.get("legacy",false) is bool or recipe.get("version")!=1 or not recipe.get("layers") is Array or recipe.layers.size()>LIMIT:return false
 for l in recipe.layers:
  if not l is Dictionary or not Library.ITEMS.has(l.get("id")):return false
  var defaults=make_layer(l.id)
  for k in defaults:
   if not l.has(k):return false
   if defaults[k] is bool:
    if not l[k] is bool:return false
   elif defaults[k] is float or defaults[k] is int:
    if not (l[k] is float or l[k] is int) or not is_finite(l[k]) or abs(l[k])>100000:return false
  if int(l.placement)!=l.placement or int(l.blend)!=l.blend or l.opacity<0. or l.opacity>1. or l.cluster<=0 or l.repeat_ft<=0 or l.size<=0 or l.placement<0 or l.placement>=PLACEMENT.size() or l.blend<0 or l.blend>=BLENDS.size() or decode(l.png)==null:return false
 return true
func restore(recipe):
 layers=recipe.get("layers",[]).duplicate(true);legacy=recipe.get("legacy",true)
 masks.clear()
 for l in layers:
  l.placement=int(l.placement);l.blend=int(l.blend);masks.append(decode(l.png))
 selected=layers.size()-1
 rebuild()
func add(id):
 editor.set_tool(0)
 if layers.size()>=LIMIT:editor.status.text="Eight overlays maximum. Remove a layer first.";return
 editor.snapshot()
 layers.append(make_layer(id));masks.append(Image.create(N,N,false,Image.FORMAT_R8))
 selected=layers.size()-1;rebuild()
func change(action):
 if selected<0:return
 var l=layers[selected]
 if l.locked and action!="Lock":return
 editor.set_tool(0)
 if action=="Duplicate" and layers.size()>=LIMIT:return
 editor.snapshot()
 match action:
  "Show":l.visible=not l.visible
  "Lock":l.locked=not l.locked
  "Duplicate":
   layers.insert(selected+1,l.duplicate(true));masks.insert(selected+1,masks[selected].duplicate());selected+=1
  "Delete":
   layers.remove_at(selected);masks.remove_at(selected);selected=mini(selected,layers.size()-1)
  "Up","Down":
   var dest=clampi(selected+(1 if action=="Up" else -1),0,layers.size()-1)
   if layers[dest].locked:return
   layers.insert(dest,layers.pop_at(selected));masks.insert(dest,masks.pop_at(selected));selected=dest
 rebuild()
func tile(im,x,y):
 var result=Image.create(130,130,false,Image.FORMAT_R8)
 var origin=Vector2i(x*128-1,y*128-1)
 var rect=Rect2i(origin,Vector2i(130,130)).intersection(Rect2i(0,0,N,N))
 result.blit_rect(im,rect,rect.position-origin)
 return result
func rebuild():
 var active=[]
 var slices:Array[Image]=[]
 for i in layers.size():
  var l=layers[i]
  if not l.visible:continue
  if not active.has(l.id):active.append(l.id)
  for y in 8:
   for x in 8:slices.append(tile(masks[i],x,y))
 active.sort()
 pages=null
 if slices.size()>0:
  pages=Texture2DArray.new()
  if pages.create_from_images(slices)!=OK:editor.status.text="Could not build terrain masks";return
 if ids!=active:
  ids=active;arrays={}
  if not ids.is_empty():
   var signature="|".join(ids)
   if not array_cache.has(signature):
    if array_cache.size()>=2:array_cache.erase(array_cache.keys()[0])
    for k in ["albedo","normal","height","roughness","ao"]:arrays[k]=Library.array_for(ids,k)
    array_cache[signature]=arrays
   arrays=array_cache[signature]
 bind();refresh()
func dirty(rect):
 layers[selected].png=""
 if not layers[selected].visible:return
 var slot=0
 for i in selected:
  if layers[i].visible:slot+=1
 last_pages=0
 for y in 8:
  for x in 8:
   if not rect.intersects(Rect2i(x*128-1,y*128-1,130,130)):continue
   pages.update_layer(tile(masks[selected],x,y),slot*64+y*8+x);last_pages+=1
func bind():
 if not editor or not editor.material:return
 var rules=PackedVector4Array();var pbr=PackedVector4Array();var edge=PackedVector4Array()
 for l in layers:
  if not l.visible:continue
  rules.append(Vector4(ids.find(l.id),l.opacity,l.blend,l.repeat_ft))
  pbr.append(Vector4(l.normal,l.rough,l.ao,l.spec))
  edge.append(Vector4(l.cluster,l.bias,float(Library.ITEMS[l.id].get("flatten",false)),l.relief))
 var count=rules.size()
 rules.resize(LIMIT);pbr.resize(LIMIT);edge.resize(LIMIT)
 for mat in [editor.material,editor.streams.bed.material_override]:
  if not mat:continue
  mat.set_shader_parameter("single_ground_material",not legacy)
  mat.set_shader_parameter("grass_base_worn",Library.key_for(editor.texture_style)=="worn")
  mat.set_shader_parameter("terrain_worn_index",ids.find("worn"))
  mat.set_shader_parameter("terrain_count",count)
  mat.set_shader_parameter("terrain_masks",pages)
  mat.set_shader_parameter("terrain_rules",rules);mat.set_shader_parameter("terrain_pbr",pbr);mat.set_shader_parameter("terrain_edge",edge)
  for k in ["albedo","normal","height","roughness","ao"]:mat.set_shader_parameter("terrain_"+k,arrays.get(k))
  mat.set_shader_parameter("trails_enabled",not uses_path() and not editor.trails.paths.is_empty() and editor.trails.texture!=null)
func uses_path():
 for l in layers:
  if l.placement==7:return true
 return false
func pixel(p):return (Vector2(p.x,p.z)+Vector2(64.,64.))*8.
func stamp(p,erase):
 var brush=editor.texture_paint
 var hex=layers[selected].placement==1
 var cell=editor.gen.from_world(p)
 var center=pixel(editor.gen.center(cell) if hex else p)
 var radius=7. if hex else brush.radius_feet*1.2
 var rect=Rect2i(Vector2i(center)-Vector2i.ONE*ceili(radius+1.),Vector2i.ONE*ceili(radius*2.+3.)).intersection(Rect2i(0,0,N,N))
 var im=masks[selected]
 for y in range(rect.position.y,rect.end.y):
  for x in range(rect.position.x,rect.end.x):
   var q=Vector2(x+.5,y+.5)
   var a=brush.strength*(1.-smoothstep(minf(.999,brush.hardness),1.,q.distance_to(center)/radius))
   if hex:a=1. if editor.gen.from_world(Vector3(q.x/8.-64.,0.,q.y/8.-64.))==cell else 0.
   if a>0.:im.set_pixel(x,y,Color(lerpf(im.get_pixel(x,y).r,0. if erase else 1.,a),0,0))
 dirty(rect)
func handle(event):
 if selected<0 or layers[selected].locked or not layers[selected].visible:return
 var brush=editor.texture_paint
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
  painting=event.pressed;last=Vector3.INF
  if painting:editor.snapshot()
 if layers[selected].placement>1 or not painting or not (event is InputEventMouseMotion or event is InputEventMouseButton):return
 var p=brush.point(event.position)
 if not is_finite(p.x):last=Vector3.INF;return
 if not is_finite(last.x):last=p
 var steps=maxi(1,ceili(last.distance_to(p)/maxf(.05,brush.radius_feet*.05)))
 for i in steps:stamp(last.lerp(p,float(i+1)/steps),brush.erase or event.shift_pressed)
 last=p;editor.get_viewport().set_input_as_handled()
func generate(index):
 var l=layers[index];var im=masks[index]
 if l.locked:return
 if l.placement==2:im.fill(Color.WHITE)
 elif l.placement==3:
  var noise=FastNoiseLite.new();noise.seed=int(l.seed);noise.frequency=1./(l.size*1.2)
  noise.fractal_octaves=4
  var field=noise.get_image(N,N,false,false,true)
  field.convert(Image.FORMAT_R8)
  var bytes=field.get_data()
  var lut=PackedByteArray()
  for k in 256:lut.append(roundi(255.*smoothstep(.9-l.coverage,1.1-l.coverage,k/255.)))
  for k in bytes.size():bytes[k]=lut[bytes[k]]
  im.set_data(N,N,false,Image.FORMAT_R8,bytes)
 elif l.placement==7:
  im.fill(Color.BLACK)
  if editor.trails.mask and not editor.trails.paths.is_empty():
   var b=editor.trails.bounds
   var src=editor.trails.mask.duplicate();src.convert(Image.FORMAT_R8)
   src.resize(maxi(1,roundi(b.z*8)),maxi(1,roundi(b.w*8)))
   im.blit_rect(src,Rect2i(Vector2i.ZERO,src.get_size()),Vector2i((b.x+64)*8,(b.y+64)*8))
 elif l.placement in [4,5,6]:
  im.fill(Color.BLACK)
  for key in editor.gen.cells:
   var c=editor.gen.coord(key);var p=editor.gen.center(c);p.y=editor.gen.height(c,p)
   var value=p.y/.15
   if l.placement==5:value=rad_to_deg(acos(clampf(editor.gen.normal(c).y,-1.,1.)))
   if l.placement==6:value=editor.streams.bank_mud_coverage(p)
   if value<l.threshold:continue
   var center=Vector2i(pixel(p))
   for y in range(maxi(0,center.y-8),mini(N,center.y+9)):
    for x in range(maxi(0,center.x-8),mini(N,center.x+9)):
     if editor.gen.from_world(Vector3((x+.5)/8.-64.,0.,(y+.5)/8.-64.))==c:im.set_pixel(x,y,Color.WHITE)
 var prev=selected;selected=index;dirty(Rect2i(0,0,N,N));selected=prev
func update_paths():
 for i in layers.size():
  if layers[i].placement==7 and not layers[i].locked:generate(i)
 bind()
func clear_box(box):
 for node in box.get_children():box.remove_child(node);node.queue_free()
func row(parent):
 var h=HBoxContainer.new();parent.add_child(h);return h
func choose(parent,options,index,cb):
 var menu=OptionButton.new();parent.add_child(menu)
 for opt in options:menu.add_item(opt)
 menu.select(index);menu.item_selected.connect(cb)
 return menu
func build(box):
 panel=box
 search=LineEdit.new();search.placeholder_text="Search ground materials";box.add_child(search);search.text_changed.connect(draw_library)
 shelf=GridContainer.new();shelf.columns=2;box.add_child(shelf);draw_library("")
 list=ItemList.new();list.custom_minimum_size.y=108;box.add_child(list)
 list.item_selected.connect(func(i):editor.set_tool(0);selected=layers.size()-1-i;refresh())
 var h=row(box)
 for action in ["Up","Down","Lock","Show"]:actions[action]=editor.add_button(h,action,change.bind(action))
 h=row(box)
 for action in ["Duplicate","Delete"]:actions[action]=editor.add_button(h,action,change.bind(action))
 props=VBoxContainer.new();box.add_child(props)
 dialog=FileDialog.new();dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE;dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.filters=PackedStringArray(["*.png ; Grayscale mask"]);box.add_child(dialog)
 dialog.file_selected.connect(import_mask)
 refresh()
func import_mask(path):
 if selected<0 or layers[selected].locked:return
 var im=Image.load_from_file(path)
 if not im or im.is_empty():editor.status.text="Cannot load mask";return
 editor.snapshot();im.convert(Image.FORMAT_R8);im.resize(N,N);masks[selected]=im;dirty(Rect2i(0,0,N,N))
func draw_library(filter):
 clear_box(shelf)
 for id in Library.ITEMS:
  var title=Library.ITEMS[id].title
  if not filter.is_empty() and not title.to_lower().contains(filter.to_lower()):continue
  var b=Button.new();b.icon=Library.get_map(id,"albedo");b.add_theme_constant_override("icon_max_width",36);b.text="+ "+title;b.pressed.connect(add.bind(id));shelf.add_child(b)
func value_changed(v,key):
 if selected<0 or layers[selected].locked:return
 editor.snapshot();layers[selected][key]=v
 if key=="placement":
  if v==7:generate(selected)
  elif v==6:layers[selected].threshold=.1
 bind()
 if key in ["placement","blend"]:refresh()
func control(key,title,lo,hi,step):
 var h=row(props);var label=Label.new();label.text=title;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;h.add_child(label)
 var spin=SpinBox.new();spin.min_value=lo;spin.max_value=hi;spin.step=step;spin.value=layers[selected][key];h.add_child(spin)
 spin.value_changed.connect(value_changed.bind(key))
func refresh():
 if not panel:return
 if legacy_switch:legacy_switch.set_pressed_no_signal(legacy)
 if legacy_panel:legacy_panel.visible=legacy and selected<0
 for action in actions:actions[action].disabled=selected<0 or (layers[selected].locked and action!="Lock")
 actions.Lock.text="Unlock" if selected>=0 and layers[selected].locked else "Lock"
 actions.Show.text="Hide" if selected>=0 and layers[selected].visible else "Show"
 list.clear();clear_box(props)
 for i in range(layers.size()-1,-1,-1):
  var l=layers[i]
  list.add_item(("" if l.visible else "[Hidden] ")+("[Locked] " if l.locked else "")+Library.ITEMS[l.id].title+" \u00b7 "+PLACEMENT[l.placement])
 if selected<0:return
 list.select(layers.size()-1-selected)
 var l=layers[selected]
 if l.locked:return
 var names=[]
 for id in Library.ITEMS:names.append(Library.ITEMS[id].title)
 choose(props,names,Library.ITEMS.keys().find(l.id),func(i):editor.snapshot();l.id=Library.ITEMS.keys()[i];rebuild())
 choose(props,PLACEMENT,l.placement,func(i):editor.set_tool(0);value_changed(i,"placement"))
 choose(props,BLENDS,l.blend,value_changed.bind("blend"))
 control("opacity","Opacity",0.,1.,.05)
 if l.blend>=3:control("cluster","Cluster (in)",2.,48.,1.)
 if l.blend in [2,4]:control("bias","Height influence",0.,2.,.01)
 if l.placement==3:
  control("seed","Seed",0,9999,1);control("size","Patch size (ft)",1,200,1);control("coverage","Coverage",0,1,.01)
 if l.placement in [4,5,6]:control("threshold",["Elevation (ft)","Slope (degrees)","Bank wetness"][l.placement-4],-100 if l.placement==4 else 0,1 if l.placement==6 else 100,.01)
 if l.placement<2:
  var h=row(props)
  editor.add_button(h,"Paint",func():editor.texture_paint.erase=false;editor.set_tool(8))
  editor.add_button(h,"Erase",func():editor.texture_paint.erase=true;editor.set_tool(8))
  editor.add_button(h,"Done",func():editor.set_tool(0))
  if l.placement==0:
   var b=editor.texture_paint
   b.add_slider(props,"Brush radius (ft)",.5,20.,.5,b.radius_feet,func(v):b.radius_feet=v)
   b.add_slider(props,"Strength",.05,1.,.05,b.strength,func(v):b.strength=v)
   b.add_slider(props,"Hardness",0.,1.,.05,b.hardness,func(v):b.hardness=v)
 elif l.placement==8:editor.add_button(props,"Import PNG mask",func():dialog.popup_centered_ratio(.7))
 else:editor.add_button(props,"Apply "+PLACEMENT[l.placement],func():editor.snapshot();generate(selected);bind())
 editor.add_button(props,"Clear layer mask",func():editor.snapshot();masks[selected].fill(Color.BLACK);dirty(Rect2i(0,0,N,N)))
 control("repeat_ft","Texture repeat (ft)",1,100,.5)
 control("normal","Normal detail",0,2,.05)
 control("rough","Minimum roughness",0,1,.01)
 control("ao","Ambient occlusion",0,1,.01)
 control("spec","Specular",0,.5,.01)
 control("relief","Relief (in)",0,2,.05)
