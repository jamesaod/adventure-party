extends Node3D
const NAMES=["Original", "1 Simple blades", "2 Curved ribbons", "3 Tuft cards", "4 Shell layers", "5 Hybrid", "6 Fresh GPU field", "7 Restored lab habitats"]
const Field=preload("res://outdoor_field.gd")
var content:Node3D
var rng:=RandomNumberGenerator.new()
var instance_total:=0
var triangle_total:=0
var setup_ms:=0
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
  var p:=Vector3(rng.randf_range(-0.06,0.06),0,rng.randf_range(-0.06,0.06));var c:=Color("557b2a").lerp(Color("8b9e42"),rng.randf())
  blade(st,p,rng.randf_range(0.20,0.40),rng.randf_range(0.012,0.025),rng.randf()*TAU,curved,c)
 st.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=st.commit();var m:=ShaderMaterial.new();m.shader=load("res://grass_proposals/blade.gdshader");mi.material_override=m;content.add_child(mi)
 return mi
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
    im.set_pixel(px,y,Color(col.r,col.g,col.b,1))
 im.generate_mipmaps();return ImageTexture.create_from_image(im)
func cards(count:int):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in count:
  var p:=Vector3(0.0,0,0.0);var angle:=rng.randf()*TAU;var h:=rng.randf_range(0.30,0.40)
  for j in 3:
   var a:=angle+j*PI/3;var side:=Vector3(cos(a),0,sin(a))*0.22
   var v:Array=[p-side,p+side,p-side+Vector3.UP*h,p+side+Vector3.UP*h]
   for k in [0,2,1,1,2,3]:
    st.set_color(Color.WHITE);st.set_uv(Vector2(0 if k%2==0 else 1,1 if k<2 else 0));st.add_vertex(v[k])
 st.generate_normals();var mi:=MeshInstance3D.new();mi.mesh=st.commit();var m:=ShaderMaterial.new();m.shader=load("res://grass_proposals/card.gdshader");m.set_shader_parameter("atlas",atlas());mi.material_override=m;content.add_child(mi)
 return mi

func prepare(mode:int,clearance:Texture2D)->void:
 var started:=Time.get_ticks_msec()
 content=Node3D.new();add_child(content);rng.seed=8276
 var roots:=FileAccess.get_file_as_bytes("res://generated/outdoor/grass-instances.bin").to_float32_array()
 if mode==4:
  shells(roots,clearance)
 else:
  var types:Array=[1,2] if mode==5 else [2 if mode==3 else 1]
  for kind in types:
   var template:MeshInstance3D=cards(1) if kind==2 else geometry(4,mode!=1)
   var material:ShaderMaterial=template.material_override
   material=material.duplicate();material.shader=load("res://grass_construction_card.gdshader" if kind==2 else "res://grass_construction_blade.gdshader");material.set_shader_parameter("unit_clearance",clearance)
   var mesh:Mesh=template.mesh;content.remove_child(template);template.free()
   var chunks:Dictionary={}
   var threshold:float=(0.10 if kind==2 else 0.33) if mode==5 else (0.15 if kind==2 else 1.0)
   for i in range(0,roots.size(),5):
    var x:=roots[i];var z:=roots[i+2];var rank:float=preload("res://ground_profiles.gd").rank(x,z)
    if rank>=threshold:continue
    var key:=Vector2i(floori(x/8),floori(z/8))
    if not chunks.has(key):chunks[key]=[]
    var variation:=lerpf(0.75,1.0,roots[i+4]);var basis:=Basis(Vector3.UP,roots[i+3]*TAU).scaled(Vector3.ONE*variation)
    chunks[key].append(Transform3D(basis,Vector3(x,roots[i+1]*preload("res://render_scale.gd").AUTHORED_TO_WORLD,z)))
   for key in chunks:
    var entries:Array=chunks[key];var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=mesh;batch.instance_count=entries.size()
    for i in entries.size():batch.set_instance_transform(i,entries[i])
    var node:=MultiMeshInstance3D.new();node.multimesh=batch;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
    instance_total+=entries.size();triangle_total+=entries.size()*(6 if kind==2 else (4 if mode==1 else 28))
 content.free();setup_ms=Time.get_ticks_msec()-started
func shells(roots:PackedFloat32Array,clearance:Texture2D)->void:
 var mask:=Image.create(1024,1024,false,Image.FORMAT_R8);mask.fill(Color.BLACK)
 var chunks:Dictionary={}
 for i in range(0,roots.size(),5):
  var x:=roots[i];var z:=roots[i+2]
  mask.set_pixel(clampi(int((x+64)*8),0,1023),clampi(int((z+64)*8),0,1023),Color.WHITE)
  chunks[Vector2i(floori(x/8),floori(z/8))]=true
 var material:=ShaderMaterial.new();material.shader=load("res://grass_construction_shell.gdshader");material.set_shader_parameter("eligibility",ImageTexture.create_from_image(mask));material.set_shader_parameter("unit_clearance",clearance)
 for key in chunks:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for layer in 32:
   var level:float=(layer+0.5)/32.0
   for y in 16:
    for x in 16:
     for corner in [Vector2(0,0),Vector2(0,1),Vector2(1,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
      var p:=Vector2(key.x*8+(x+corner.x)*0.5,key.y*8+(y+corner.y)*0.5)
      st.set_normal(Vector3.UP);st.set_uv(p);st.set_uv2(Vector2(level,0));st.add_vertex(Vector3(p.x,Field.elevation(p.x,p.y),p.y))
  var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.material_override=material;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(mi);triangle_total+=32*16*16*2
 instance_total=chunks.size()*32
