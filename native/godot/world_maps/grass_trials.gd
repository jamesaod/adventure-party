extends Node3D
var mode=0
var triangles=0
var busy=false
var revision=0
var selector:OptionButton
var label:Label
var counts={}
func setup(box,editor):
 selector=OptionButton.new()
 for text in ["Grass test: Ground only","Grass test: Short mesh clumps","Grass test: Bent cards","Grass test: Shell turf"]:selector.add_item(text)
 box.add_child(selector)
 selector.item_selected.connect(func(i):set_mode(i,editor))
 label=Label.new();box.add_child(label);label.text="Choose a grass comparison"
func set_mode(value,editor):
 mode=value
 if selector:selector.select(value)
 rebuild(editor)
func material_for(editor,n):
 var mat=ShaderMaterial.new();mat.shader=load("res://world_maps/grass_trials.gdshader")
 for uniform in mat.shader.get_shader_uniform_list():
  var value=editor.material.get_shader_parameter(uniform.name)
  if value!=null:mat.set_shader_parameter(uniform.name,value)
 mat.set_shader_parameter("trial_mode",mode)
 mat.set_shader_parameter("root_normal",n)
 return mat
func emit(st,a,b,c,ua,ub,uc):
 for item in [[a,ua],[b,ub],[c,uc]]:
  st.set_normal(Vector3.UP);st.set_uv(item[1]);st.add_vertex(item[0])
func clump_mesh(cards):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 if cards:
  for blade in range(3):
   var basis=Basis(Vector3.UP,blade*TAU/3.)
   for segment in range(2):
    var t0=segment*.5;var t1=(segment+1)*.5
    var a=basis*Vector3(-.075,t0*.13,t0*t0*.07)
    var b=basis*Vector3(.075,t0*.13,t0*t0*.07)
    var c=basis*Vector3(-.075,t1*.13,t1*t1*.07)
    var d=basis*Vector3(.075,t1*.13,t1*t1*.07)
    emit(st,a,c,b,Vector2(0,t0),Vector2(0,t1),Vector2(1,t0))
    emit(st,b,c,d,Vector2(1,t0),Vector2(0,t1),Vector2(1,t1))
 else:
  for blade in range(6):
   var basis=Basis(Vector3.UP,blade*2.39996)
   var h=.065+.012*(blade%4)
   var a=basis*Vector3(-.009,0,.015)
   var b=basis*Vector3(.009,0,.015)
   var mid=basis*Vector3(.006,h*.55,.033)
   var tip=basis*Vector3(0,h,.05)
   emit(st,a,mid,b,Vector2.ZERO,Vector2(.6,.55),Vector2(1,0))
   emit(st,a,tip,mid,Vector2.ZERO,Vector2(.5,1),Vector2(.6,.55))
 return st.commit()
func surface_mesh(editor,c):
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var count=0
 var k=editor.gen.key(c)
 if editor.chunks.has(k):
  var a=editor.chunks[k].mesh.surface_get_arrays(0)
  for i in range(0,a[Mesh.ARRAY_VERTEX].size(),3):
   if a[Mesh.ARRAY_TEX_UV2][i].y>.5:continue
   var top=true
   for j in range(3):
    var v=a[Mesh.ARRAY_VERTEX][i+j]
    if absf(v.y-editor.gen.height(c,v))>.0001:top=false
   if not top:continue
   for j in range(3):
    st.set_normal(Vector3.UP);st.set_uv(a[Mesh.ARRAY_TEX_UV][i+j]);st.add_vertex(a[Mesh.ARRAY_VERTEX][i+j])
   count+=1
 else:
  for edge in range(6):
   for v in [editor.gen.center(c),editor.gen.corner(c,edge),editor.gen.corner(c,(edge+1)%6)]:
    st.set_normal(Vector3.UP);st.set_uv(Vector2(v.x,v.z));st.add_vertex(v)
   count+=1
 return [st.commit() if count else null,count]
func rebuild(editor):
 revision+=1;var ticket=revision;busy=true;triangles=0
 for child in get_children():remove_child(child);child.queue_free()
 if mode==0:
  busy=false
  if label:label.text="Ground only | 0 grass triangles"
  return
 var chosen=mode;var mesh=clump_mesh(mode==2);var done=0;var instances=0
 if label:label.text="Preparing grass comparison..."
 for c in editor.map_coords():
  if ticket!=revision:return
  var n=editor.gen.normal(c) if editor.gen.cells.has(editor.gen.key(c)) else Vector3.UP
  var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
  if chosen==3:
   var surface=surface_mesh(editor,c)
   if surface[0]==null:continue
   mm.mesh=surface[0];mm.instance_count=16
   for i in range(16):
    mm.set_instance_transform(i,Transform3D.IDENTITY)
    mm.set_instance_custom_data(i,Color((i+1)*.005,0,0,1))
   triangles+=surface[1]*16;instances+=16
  else:
   mm.mesh=mesh
   var placements=[];var rng=RandomNumberGenerator.new();rng.seed=hash([c,editor.gen.seed,9481])
   for i in range(18 if chosen==1 else 30):
    var root=editor.gen.center(c)+Vector3(rng.randf_range(-.75,.75),0,rng.randf_range(-.866,.866))
    if not editor.gen.contains(c,root):continue
    root.y=editor.gen.height(c,root) if editor.gen.cells.has(editor.gen.key(c)) else 0.
    if editor.gen.is_cut_rock(root):continue
    var uv=editor.gen.grass_uv(c,root)
    var scale=rng.randf_range(.8,1.2)
    var basis=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale)
    placements.append([Transform3D(basis,root),Color(uv.x,uv.y,0,1)])
   mm.instance_count=placements.size()
   for i in range(placements.size()):
    mm.set_instance_transform(i,placements[i][0]);mm.set_instance_custom_data(i,placements[i][1])
   triangles+=placements.size()*12;instances+=placements.size()
  var node=MultiMeshInstance3D.new();node.multimesh=mm;node.material_override=material_for(editor,n)
  node.name="GrassHex_"+editor.gen.key(c).replace(",","_")
  add_child(node)
  done+=1
  if done%8==0:await get_tree().process_frame
 if ticket!=revision:return
 busy=false;counts[chosen]={"triangles":triangles,"instances":instances,"chunks":done}
 if label:label.text="%s | %s grass triangles"%[["Ground","Short clumps","Bent cards","Shell turf"][chosen],triangles]
