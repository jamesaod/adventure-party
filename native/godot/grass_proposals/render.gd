extends SceneTree
const OUT="res://../../.local/grass-proposals/"
var world:Node3D
var content:Node3D
var camera:Camera3D
var heading:Label
var sub:Label
var rng:=RandomNumberGenerator.new()
var stats:Array=[]
func _initialize():call_deferred("run")
func blade(st:SurfaceTool,p:Vector3,h:float,w:float,angle:float,curved:bool,col:Color):
 col=col.srgb_to_linear()
 var side:=Vector3(cos(angle),0,sin(angle));var lean:=Vector3(-sin(angle),0,cos(angle))*h*0.55
 var steps:=4 if curved else 1
 for j in steps:
  var t0:=float(j)/steps;var t1:=float(j+1)/steps
  var a:=p+Vector3.UP*h*t0+lean*(t0*t0 if curved else t0*0.25)
  var b:=p+Vector3.UP*h*t1+lean*(t1*t1 if curved else t1*0.25)
  var v: Array=[a-side*w*(1-t0),a+side*w*(1-t0),b-side*w*(1-t1),b+side*w*(1-t1)]
  for k in ([0,2,1] if j==steps-1 else [0,2,1,1,2,3]):
   st.set_color(col);st.set_uv(Vector2(0 if k%2==0 else 1,t0 if k<2 else t1));st.add_vertex(v[k])
func geometry(count:int,curved:bool):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in count:
  var p:=Vector3(rng.randf_range(-2,2),0,rng.randf_range(-2,2));var c:=Color("557b2a").lerp(Color("8b9e42"),rng.randf())
  blade(st,p,rng.randf_range(0.20,0.40),rng.randf_range(0.012,0.025),rng.randf()*TAU,curved,c)
 st.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=st.commit();var m:=ShaderMaterial.new();m.shader=load("res://grass_proposals/blade.gdshader");mi.material_override=m;content.add_child(mi)
 return count*(7 if curved else 1)
func atlas()->ImageTexture:
 var im:=Image.create(512,512,false,Image.FORMAT_RGBA8);im.fill(Color(0,0,0,0))
 var r:=RandomNumberGenerator.new();r.seed=451
 for i in 9:
  var base:=r.randf_range(0.15,0.85);var tip:=base+r.randf_range(-0.30,0.30);var h:=r.randf_range(0.55,1.0)
  var col:=Color("557b2a").lerp(Color("8b9e42"),r.randf())
  for y in 512:
   var t:float=(1.0-float(y)/511.0)/h
   if t<0 or t>1:continue
   var x:float=lerpf(base,tip,t*t)*511;var w:float=9*(1-t)
   for px in range(maxi(0,int(x-w)),mini(512,int(x+w)+1)):
    im.set_pixel(px,y,Color(col.r*lerpf(0.65,1.12,t),col.g*lerpf(0.65,1.12,t),col.b*lerpf(0.65,1.12,t),1))
 im.generate_mipmaps();return ImageTexture.create_from_image(im)
func cards(count:int):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in count:
  var p:=Vector3(rng.randf_range(-1.85,1.85),0,rng.randf_range(-1.85,1.85));var angle:=rng.randf()*TAU;var h:=rng.randf_range(0.30,0.40)
  for j in 3:
   var a:=angle+j*PI/3;var side:=Vector3(cos(a),0,sin(a))*0.22
   var v:Array=[p-side,p+side,p-side+Vector3.UP*h,p+side+Vector3.UP*h]
   for k in [0,2,1,1,2,3]:
    st.set_color(Color.WHITE);st.set_uv(Vector2(0 if k%2==0 else 1,1 if k<2 else 0));st.add_vertex(v[k])
 st.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=st.commit();var m:=ShaderMaterial.new();m.shader=load("res://grass_proposals/card.gdshader");m.set_shader_parameter("atlas",atlas());mi.material_override=m;content.add_child(mi)
 return count*6
func run():
 DisplayServer.window_set_size(Vector2i(1000,800))
 root.content_scale_size=Vector2i(1000,800)
 await process_frame
 world=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("17222b");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("c2d1dd");e.ambient_light_energy=0.55;e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;env.environment=e;world.add_child(env)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-55,-25,0);sun.light_energy=1.4;sun.shadow_enabled=true;world.add_child(sun)
 var floor:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(4.12,0.12,4.12);floor.mesh=box;floor.position.y=-0.065;var mat:=StandardMaterial3D.new();mat.albedo_color=Color("59613b");mat.roughness=1;floor.material_override=mat;world.add_child(floor)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=6.0;camera.far=30;world.add_child(camera);camera.position=Vector3(6,6.15,6);camera.look_at(Vector3(0,0.15,0));camera.current=true
 var ui:=CanvasLayer.new();root.add_child(ui);heading=Label.new();heading.position=Vector2(30,20);heading.add_theme_font_size_override("font_size",30);ui.add_child(heading)
 sub=Label.new();sub.position=Vector2(30,65);sub.add_theme_font_size_override("font_size",18);ui.add_child(sub)
 var footer:=Label.new();footer.position=Vector2(30,754);footer.text="Godot construction study | fixed orthographic 35.3 degree view | static wind";footer.add_theme_font_size_override("font_size",18);ui.add_child(footer)
 var names=["1  SIMPLE TAPERED BLADES","2  CURVED RIBBON BLADES","3  CROSSED TUFT CARDS","4  LAYERED SHELL GRASS","5  HYBRID: RIBBONS + TUFT CARDS"]
 var captions=["Crisp, upright silhouettes; closest construction to the early-test reference","Continuous bends; stronger blade shape and directional lighting","Nine blades per cutout atlas; three intersecting cards per tuft","32 horizontal cutout layers; dense short-grass volume","Curved silhouettes over a card-based fill layer"]
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
 var sheet:=Image.create(2000,2400,false,Image.FORMAT_RGBA8);sheet.fill(Color("17222b"))
 for mode in 5:
  content=Node3D.new();world.add_child(content);rng.seed=8276;var tris:=0
  if mode==0:tris=geometry(6000,false)
  if mode==1:tris=geometry(6000,true)
  if mode==2:tris=cards(600)
  if mode==3:
   for n in 32:
    var mi:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(4,4);mi.mesh=plane;mi.position.y=(n+0.5)/32.0*0.4
    var m:=ShaderMaterial.new();m.shader=load("res://grass_proposals/shell.gdshader");m.set_shader_parameter("level",(n+0.5)/32.0);mi.material_override=m;content.add_child(mi)
   tris=64
  if mode==4:tris=geometry(2000,true)+cards(400)
  heading.text=names[mode];sub.text=captions[mode]+"\nPrototype patch: "+str(tris)+" triangles (not a performance ranking)"
  for frame in 25:await process_frame
  await RenderingServer.frame_post_draw
  var im:=root.get_texture().get_image();im.convert(Image.FORMAT_RGBA8);im.save_png(OUT+str(mode+1)+".png")
  sheet.blit_rect(im,Rect2i(0,0,1000,800),Vector2i((mode%2)*1000,int(mode/2)*800))
  stats.append({"proposal":names[mode],"triangles":tris});content.free()
 sheet.save_png(OUT+"comparison.png")
 var file:=FileAccess.open(OUT+"geometry.json",FileAccess.WRITE);file.store_string(JSON.stringify(stats,"  "));file.close()
 print("GRASS_PROPOSALS_RENDERED ",JSON.stringify(stats));quit()
