extends RefCounted
var editor
var sliders={}
var labels={}
var values={}
var choices={}
var toggles={}
const SOURCES=[[3,"Clover Field"],[6,"Uniform - flattened"],[11,"Dry Thatch"],[12,"Sparse Worn"],[13,"Dirt Path"]]
const SOIL_FILE="user://combat_soil.cfg"
const SPECS=[
 ["grass_soil_hue","Soil hue",-30.,30.,1.,-7.,"°"],
 ["grass_soil_saturation","Soil saturation",0.,150.,1.,70.,"%"],
 ["grass_soil_brightness","Soil brightness",50.,150.,1.,87.,"%"],
 ["grass_blend_mode","Blend mode",0.,2.,1.,2.,""],
 ["grass_layer_a_source","Layer A",0.,13.,1.,11.,""],
 ["grass_layer_b_source","Layer B",0.,13.,1.,12.,""],
 ["terrain_base_feet","Base repeat (ft)",1.,100.,.5,10.," ft"],
 ["grass_normal_strength","Normal detail",0.,2.,.05,1.3,""],
 ["grass_roughness_floor","Minimum roughness",.5,1.,.01,0.66,""],
 ["grass_specular","Specular",0.,.5,.01,0.01,""],
 ["grass_ao_strength","Ambient occlusion",0.,1.,.05,0.7,""],
 ["grass_height_inches","Parallax relief",0.,2.,.1,0.7," in"],
 ["grass_micro_amount","Micro color variation",0.,1.,.01,0.59,""],
 ["grass_micro_ratio","Secondary detail scale",.5,2.,.05,0.55,"x"],
 ["grass_micro_feet","Micro patch width",10.,100.,1.,16.0," ft"],
 ["grass_macro_amount","Macro color variation",0.,.3,.01,0.12,""],
 ["grass_macro_feet","Macro patch width",20.,200.,1.,46.0," ft"],
 ["grass_layers_enabled","Enable material patches",0.,1.,1.,1.,""],
 ["grass_dissolve_enabled","Coverage dissolve (0 blend / 1 dissolve)",0.,1.,1.,1.,""],
 ["grass_cluster_inches","Dissolve cluster size",2.,24.,1.,8.," in"],
 ["grass_dry_coverage","Dry coverage (nominal)",0.,1.,.01,.2,""],
 ["grass_worn_coverage","Worn coverage (nominal)",0.,1.,.01,.1,""],
 ["grass_patch_feet","Material patch size",10.,150.,1.,45.," ft"],
 ["grass_edge_irregularity","Patch edge irregularity",0.,1.,.01,.5,""],
 ["grass_transition","Patch transition softness",.02,.3,.01,.12,""],
 ["grass_patch_seed","Patch seed",0.,999.,1.,17.,""]]
func _init():
 for spec in SPECS:values[spec[0]]=spec[5]
static func section(parent,title,expanded=false):
 var button=Button.new();button.text=title;button.toggle_mode=true;button.button_pressed=expanded;button.alignment=HORIZONTAL_ALIGNMENT_LEFT;parent.add_child(button)
 var body=VBoxContainer.new();body.visible=expanded;parent.add_child(body);button.toggled.connect(func(on):body.visible=on)
 return body
func build(box,old_tools):
 var layers=section(old_tools,"Material layers & border blend",true)
 for key in ["grass_layer_a_source","grass_layer_b_source"]:
  var label=Label.new();label.text="Layer A" if key.ends_with("a_source") else "Layer B";layers.add_child(label)
  var choice=OptionButton.new();layers.add_child(choice);choices[key]=choice
  for entry in SOURCES:choice.add_item(entry[1],entry[0])
  choice.item_selected.connect(func(i):editor.snapshot();values[key]=choice.get_item_id(i);apply())
 var blend=OptionButton.new();layers.add_child(blend);choices.grass_blend_mode=blend
 for title in ["Border: Soft blend","Border: Height fringe","Border: Coverage dissolve"]:blend.add_item(title)
 blend.item_selected.connect(func(i):editor.snapshot();values.grass_blend_mode=i;values.grass_dissolve_enabled=1.;refresh();apply())
 var soil=section(box,"Sparse Worn soil")
 var surface=section(box,"Material appearance")
 var variation=section(old_tools,"Automatic variation")
 var detail=section(box,"Advanced color variation")
 for spec in SPECS:
  var key=spec[0]
  if choices.has(key) or key=="grass_dissolve_enabled":continue
  var parent=soil if key.begins_with("grass_soil_") else surface
  if key in ["grass_cluster_inches","grass_transition"]:parent=layers
  elif key.begins_with("grass_micro") or key.begins_with("grass_macro"):parent=detail
  elif key in ["grass_layers_enabled","grass_dry_coverage","grass_worn_coverage","grass_patch_feet","grass_edge_irregularity","grass_patch_seed"]:parent=variation
  if key=="grass_layers_enabled":
   var toggle=CheckBox.new();toggle.text="Automatic material patches";parent.add_child(toggle);toggles[key]=toggle
   toggle.toggled.connect(func(on):editor.snapshot();values[key]=1. if on else 0.;apply());continue
  var label=Label.new();parent.add_child(label);labels[key]=label
  var slider=HSlider.new();slider.name=key;slider.min_value=spec[2];slider.max_value=spec[3];slider.step=spec[4];slider.value=values[key];parent.add_child(slider);sliders[key]=slider
  slider.drag_started.connect(editor.snapshot)
  slider.gui_input.connect(func(event):
   if event is InputEventKey and event.pressed and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END]:editor.snapshot()
  )
  slider.value_changed.connect(func(value):values[key]=value;refresh();apply())
 var publish=Button.new()
 publish.text="Use in next combat"
 soil.add_child(publish)
 publish.pressed.connect(func():
  var config=ConfigFile.new()
  for key in values:
   if key.begins_with("grass_soil_"):config.set_value("soil",key,values[key])
  editor.status.text="Soil saved for next combat" if config.save(SOIL_FILE)==OK else "Could not save combat soil"
 )
 var shuffle=Button.new();shuffle.text="Shuffle automatic patches";variation.add_child(shuffle)
 shuffle.pressed.connect(func():editor.snapshot();values.grass_patch_seed=float(randi_range(0,999));sliders.grass_patch_seed.set_value_no_signal(values.grass_patch_seed);refresh();apply())
 var reset=Button.new();reset.text="Reset material settings";surface.add_child(reset)
 reset.pressed.connect(func():editor.snapshot();load_values({});apply())
 refresh()
func refresh():
 for key in choices:choices[key].select(choices[key].get_item_index(int(values[key])))
 for key in toggles:toggles[key].set_pressed_no_signal(values[key]>.5)
 if sliders.has("grass_cluster_inches"):
  sliders.grass_cluster_inches.visible=values.grass_blend_mode>1.5;labels.grass_cluster_inches.visible=values.grass_blend_mode>1.5
 for spec in SPECS:
  if labels.has(spec[0]):labels[spec[0]].text=spec[1]+": "+("%.2f"%values[spec[0]])+spec[6]
func apply():
 if not editor or not editor.material:return
 bind_surface(editor.material,[editor.material,editor.combat_grass.material],editor.stack.legacy)
 if editor.texture_paint.targets:
  for pair in [[1,int(values.grass_layer_a_source)],[2,int(values.grass_layer_b_source)]]:
   for source in SOURCES:
    if source[0]==pair[1]:editor.texture_paint.targets.set_item_text(pair[0],("Layer A: " if pair[0]==1 else "Layer B: ")+source[1])
 editor.streams.sync_bank_textures()
 editor.stack.bind()
func load_values(data):
 for spec in SPECS:
  var v=data.get(spec[0],spec[5])
  values[spec[0]]=clampf(float(v),spec[2],spec[3]) if (v is float or v is int) and is_finite(float(v)) else spec[5]
  if sliders.has(spec[0]):sliders[spec[0]].set_value_no_signal(values[spec[0]])
 refresh()

func source_path(id:int,kind:String)->String:
 var folder={3:"meshy_grass",6:"uniform_grass",4:"uniform_grass",5:"isotropic_grass",7:"uniform_grass",8:"seamless_uniform_grass",9:"seamless_uniform_grass",10:"grass_image_trial",11:"grass_dry",12:"grass_worn",13:"meshy_dirt"}.get(id,"")
 if not folder.is_empty():
  var path="res://world_maps/assets/"+folder+"/"+kind+(".res" if id in [8,9,10] and kind!="albedo" else ".png")
  if ResourceLoader.exists(path):return path
 if kind=="albedo":return "res://world_maps/assets/combat_grass/grass-short-v1.png" if id==0 else "res://world_maps/assets/style_trials/"+("painted" if id==1 else "cel")+"_grass.png"
 return "res://world_maps/assets/seamless_uniform_grass/"+kind+".res"

func bind_surface(ground,targets,legacy=false):
 for target in targets:
  if not target:continue
  for key in values:
   target.set_shader_parameter("grass_height_world" if key=="grass_height_inches" else key,values[key]*.0125 if key=="grass_height_inches" else values[key])
 for layer in ["dry","worn"]:
  ground.set_shader_parameter("grass_"+layer+"_flatten",legacy and int(values.grass_layer_a_source if layer=="dry" else values.grass_layer_b_source)==6)
  for kind in ["albedo","normal","roughness","height","ao"]:
   ground.set_shader_parameter("grass_"+layer+"_"+kind,load(source_path(int(values.grass_layer_a_source if layer=="dry" else values.grass_layer_b_source),kind)) if legacy else null)

func bind_combat_ground(ground):
 var config=ConfigFile.new()
 if config.load(SOIL_FILE)==OK:
  var saved={}
  for key in values:
   if key.begins_with("grass_soil_"):saved[key]=config.get_value("soil",key,values[key])
  load_values(saved)
 bind_surface(ground,[ground])
 # Keep the editor layers available without scattering them on the combat field.
 ground.set_shader_parameter("grass_layers_enabled",0.)
 ground.set_shader_parameter("single_ground_material",true)
 ground.set_shader_parameter("grass_pbr_enabled",true)
 ground.set_shader_parameter("grass_luminance_flatten",true)
 ground.set_shader_parameter("grass_luminance_gain",load("res://world_maps/assets/uniform_grass/luminance_gain.res"))
 var library=preload("res://world_maps/material_library.gd")
 ground.set_shader_parameter("combat_grass_texture",library.get_map("uniform","albedo"))
 for kind in ["normal","roughness","height","ao"]:
  ground.set_shader_parameter("grass_"+kind+"_map",library.get_map("uniform",kind))
 var empty=Image.create(1,1,false,Image.FORMAT_RGBA8)
 # RGB stores layer weights even when alpha is zero. Transparent white adds all three.
 empty.fill(Color(0.,0.,0.,0.))
 ground.set_shader_parameter("grass_paint_mask",ImageTexture.create_from_image(empty))
