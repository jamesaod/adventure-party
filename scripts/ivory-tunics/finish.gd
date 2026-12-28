extends SceneTree
var c
var folder
var sk
var rig
var sex
var vport
var skin
var ids=[]
var scale_m
func _initialize():
 create_timer(1800).timeout.connect(func():quit(2))
 go.call_deferred()
func setup(s):
 sex=s
 c.switch_body(sex)
 c.equip("Base")
 c.reset_zones()
 c.pick_face(3 if sex else 4)
 c.select_cut(14 if sex else 18)
 c.paint(Color("bc946c" if sex else "d9a56c"),"Hair")
 if not sex:
  for key in c.female.controls:c.zones[0][key]=0 if key in c.female.POSITIVE else -50
  c.zones[0]["Overall Height"]=38
  c.refresh_zones()
 c.apply_zones()
 await process_frame
 if not sex:
  c.zones[0]["Overall Height"]+=roundi(1000.*(1.6256/c.height_m-1.)*1.038)
  c.refresh_zones()
  c.apply_zones()
 c.frame("Front")
 c.portrait_paused=false
 sk=c.parts.BaseTorso.get_node(c.parts.BaseTorso.skeleton)
 skin=c.parts.BaseTorso.skin
 ids.clear()
 for i in 49:
  ids.append(sk.find_bone(skin.get_bind_name(i)) if skin.get_bind_name(i) else skin.get_bind_bone(i))
 scale_m=c.actor.scale.x
 await process_frame
func xform():
 return c.actor.global_transform.affine_inverse()*sk.global_transform
var bones=[]
var checked=false
var verify_current=false
var pose_error=0.
var verified_frames=0
func final_pose():
 bones.clear()
 var shifts={}
 for adj in c.shoulder_width.adjustments:shifts[adj[0]]=adj[1]
 var diff=[]
 for i in sk.get_bone_count():
  var parent=sk.get_bone_parent(i)
  var tr=sk.get_bone_global_pose(i)
  var move=diff[parent] if parent>=0 else Vector3.ZERO
  if shifts.has(i):move+=(bones[parent].basis if parent>=0 else Basis.IDENTITY)*shifts[i]
  diff.append(move)
  tr.origin+=move
  bones.append(tr)
func compare_rig():
 if bones.is_empty() or (checked and not verify_current):return
 var distance=0.
 for i in sk.get_bone_count():
  distance=maxf(distance,bones[i].origin.distance_to(sk.get_bone_global_pose(i).origin))
 if not checked:print("SKELETON ",label," max delta mm ",distance*10.*scale_m)
 if verify_current:
  pose_error=maxf(pose_error,distance*10.*scale_m);verified_frames+=1
  verify_current=false
 checked=true
func pose(i):
 return xform()*bones[ids[i]]*skin.get_bind_pose(i)
func joint(i):
 return xform()*bones[ids[i]].origin
func go():
 folder=OS.get_cmdline_user_args()[0].replace("\\","/")
 var app=load("res://app.tscn").instantiate()
 root.add_child(app)
 current_scene=app
 await process_frame
 app.show_character_creator()
 await process_frame
 c=app.screen.get_child(-1)
 vport=c.camera.get_viewport()
 var args=OS.get_cmdline_user_args()
 var mode=args[1] if args.size()>1 else "check"
 ground()
 for s in [1,0]:
  await setup(s)
  for rolled in [false,true]:
   if mode=="test" and rolled:continue
   if mode=="roll" and not rolled:continue
   if args.size()>2 and ("Austrian" if s else "Honey")+("Roll" if rolled else "Long") not in args.slice(2):continue
   roll=rolled
   label=("Austrian" if s else "Honey")+("Roll" if roll else "Long")
   await dress()
   bind_collision()
   checked=false
   bones.clear()
   sk.skeleton_updated.connect(compare_rig)
   init_sim()
   timing.clear()
   var source=FileAccess.open(folder+"/Runtime/"+label+".dat",FileAccess.READ)
   for entry in legs:
    var points=source.get_32()
    var count_indices=source.get_32()
    if points!=entry[0].size() or count_indices!=entry[3].size() or source.get_buffer(4*count_indices)!=entry[3].to_byte_array():
     push_error("Recorded topology differs from "+label)
     quit(2)
     return
   var drift=0.
   var frame_no=0
   c.actor.rotation.y=0
   c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
   c.play(1,0)
   c.player.advance(.001)
   var phases_file=FileAccess.open(folder+"/Runtime/"+label+".csv",FileAccess.READ)
   phases_file.get_csv_line()
   var start_time=float(phases_file.get_csv_line()[6])
   c.player.seek(start_time-1./30.,true)
   phases_file.close()
   var first=true
   var walkframes=138
   var phases=[["idle",1,10],["enter",2,17],["walk",2,walkframes],["rise",4,18],["run",4,18],["brake",4,4],["stop",4,14],["recover",1,13],["turn",1,24]]
   var prev=-1
   print("READY ",label," sleeve and waist support ",pin_count)
   for act in phases:
    var stage=act[0]
    var clip=act[1]
    var count=act[2]
    if prev!=clip and prev!=-1:c.play(clip,.23)
    prev=clip
    var dt=(c.player.current_animation_length/1.09*8./138. if clip==2 else (c.player.current_animation_length/18. if clip==4 else 1./30.))
    var before=timing.size()
    for i in count:
     if mode!="study" or i%20==0:await physics_frame
     yaw=PI*.5*smoothstep(.0,22.,float(i)) if stage=="turn" else 0.
     c.actor.rotation.y=yaw
     if stage!="stop":c.player.advance(dt)
     else:c.player.advance(0.)
     sk.force_update_all_bone_transforms()
     final_pose()
     advance()
     bodyframe=[body_points(legs[0]),body_points(legs[1]),body_points(legs[2])]
     for pp in bodyframe:
      var saved_points=source.get_buffer(pp.size()*12).to_vector3_array()
      for j in range(0,pp.size(),25):drift=maxf(drift,saved_points[j].distance_to(pp[j]))
     for item in nodes.values():
      var rows=source.get_buffer(48).to_vector3_array()
      var tr=Transform3D(Basis(rows[0],rows[1],rows[2]),rows[3])
      drift=maxf(drift,tr.origin.distance_to(item.transform.origin))
      item.transform=tr
     q=source.get_buffer(npoints*12).to_vector3_array()
     update_display()
     frame_no+=1
     if mode=="study" and not (stage=="idle" and i==9 or stage=="run" and i in [5,14]):continue
     timing.append(0.)
     verify_current=true
     var viewed=false
     if stage=="walk" and (mode=="record" or i in [0,6,12]):
      await orbit(i)
      viewed=true
     if (stage=="walk" and i<18 or stage=="run" or (stage=="idle" and i==9) or (stage=="stop" and i in [0,13])):
      var angles=[0,48,90,180] if mode=="record" else ([48,90] if i%6==0 else [])
      if mode=="study" or stage=="idle" or i in [0,9]:angles=[0,48,90,180,270]
      for deg in angles:
       await shot(clip if stage!="stop" else 5,i,deg)
       viewed=true
      if mode!="study" and (stage=="idle" or (stage=="run" and i==0)):
       for pair in saved:
        pair[4].visible=false
        pair[0].visible=true
       await shot(clip+10,i,48)
       holder.visible=false
       await shot(clip+20,i,48)
       for pair in saved:
        pair[4].visible=true
        pair[0].visible=false
       await shot(clip+30,i,48)
       holder.visible=true
     if stage=="turn" and i%6==0:
      await shot(6,i,roundi(rad_to_deg(yaw)))
      viewed=true
     if not viewed:await process_frame
    print("CAPTURE ",label," ",stage," ",frame_no," drift mm ",drift*1000.)
    print("PHASE ",label," ",stage," ",c.player.assigned_animation," frames ",count," dt ",dt," median ms ",med(timing.slice(before))," touches ",current_contacts," height ",c.height_m," scale ",scale_m)
   assert(source.get_position()==source.get_length())
   source.close()
   sk.skeleton_updated.disconnect(compare_rig)
   c.actor.rotation.y=0
   c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
   await undress()
 print("LIVE_DONE ",verified_frames," max skeletal error mm ",pose_error)
 quit()
func med(x):
 if x.is_empty():return 0.
 x.sort()
 return x[x.size()/2]
var roll
var label
var nodes={}
var saved=[]
var shoulders
var holder
var cloth
var legs=[]
var samples=[]
var output

var arm_samples={}
func bind_collision():
 legs.clear()
 samples.clear()
 for o in [saved[1][0],saved[0][0],c.parts.Hands]:
  var ar=o.mesh.surface_get_arrays(0)
  var links=[]
  var bindings=[]
  for j in o.skin.get_bind_count():
   var id=sk.find_bone(o.skin.get_bind_name(j)) if o.skin.get_bind_name(j) else o.skin.get_bind_bone(j)
   links.append(id)
   bindings.append(o.skin.get_bind_pose(j))
  legs.append([ar[0],ar[10],ar[11],ar[12],links,bindings])
  assert(ar[10].size()==ar[0].size()*4)
 for j in legs[0][0].size():
  var p=legs[0][0][j]
  if p.y>.572 and p.y<(.86 if sex else .79) :samples.append(j)
 arm_samples={}
 for s in [-1,1]:
  arm_samples[s]=[]
  for j in legs[1][0].size():
   var x=legs[1][0][j].x*s
   if absf(x-(.59 if sex else .553))<.015:arm_samples[s].append(j)
  print("ARM ",s," ",arm_samples[s].size())
 print("SAMPLES ",samples.size()," ",legs[0][0].size()," ",legs[1][0].size()," ",legs[2][0].size())
func skin_matrices(arr):
 var tr=[]
 var xf=xform()
 for j in arr[4].size():
  tr.append(xf*bones[arr[4][j]]*arr[5][j] if arr[4][j]>=0 else Transform3D.IDENTITY)
 return tr
func deform(arr,tr,j):
 var p=arr[0][j]
 var v=Vector3.ZERO
 for l in range(j*4,j*4+4):
  if arr[2][l]>0.:v+=(tr[arr[1][l]]*p)*arr[2][l]
 return v*scale_m
func mask(o,is_top):
 var old=o.mesh
 var new=ArrayMesh.new()
 var mats=[]
 for si in old.get_surface_count():
  var data=old.surface_get_arrays(si)
  var idx=data[Mesh.ARRAY_INDEX]
  var filtered=PackedInt32Array()
  var points=data[Mesh.ARRAY_VERTEX]
  var keep=[]
  for p in points:
   var side=absf(p.x)
   if is_top:
    var cuff=(.583 if sex else .502) if roll else (.686 if sex else .618)
    var neck=(p.y>(1.514 if sex else 1.415) and side<(.069 if sex else .080) or (p.z>0. and absf(p.x)<.060 and p.y>(1.33 if sex else 1.272)))
    keep.append(si==0 and (side>cuff or neck))
   else:
    keep.append(p.y<(.849 if sex else .788))
  for j in range(0,idx.size(),3):
   if keep[idx[j]] or keep[idx[j+1]] or keep[idx[j+2]]:
    filtered.append(idx[j]);filtered.append(idx[j+1]);filtered.append(idx[j+2])
  if not filtered.size():continue
  data[Mesh.ARRAY_INDEX]=filtered
  mats.append(o.get_active_material(si))
  new.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 saved.append([o,old,o.visible,o.get_surface_override_material_count()])
 var inst=MeshInstance3D.new()
 inst.mesh=new;inst.skin=o.skin;inst.skeleton=o.skeleton
 o.get_parent().add_child(inst)
 inst.transform=o.transform
 for i in mats.size():inst.set_surface_override_material(i,mats[i])
 saved[-1].append(inst)
 o.visible=false
func dress():
 c.equip("WorkLinen")
 c.apply_zones()
 await process_frame
 c.parts.WorkLinen.visible=false
 mask(c.parts.BaseTorso,true)
 mask(c.parts.ScaleGuardLeggings,false)
 holder=Node3D.new()
 c.actor.add_child(holder)
 holder.scale=Vector3.ONE/scale_m
 fold=MeshInstance3D.new()
 holder.add_child(fold)
 var f=FileAccess.open(folder+"/Runtime/"+label+".bin",FileAccess.READ)
 cloth=ShaderMaterial.new()
 var sh=Shader.new()
 sh.code=FileAccess.get_file_as_string(folder+"/flax.gdshader")
 cloth.shader=sh
 fold.material_override=cloth
 while true:
  var size=f.get_32()
  if not size:break
  var k=f.get_buffer(size).get_string_from_ascii()
  var n=f.get_32()
  var nf=f.get_32()
  var data=[];data.resize(Mesh.ARRAY_MAX)
  var p=f.get_buffer(n*12).to_vector3_array()
  data[Mesh.ARRAY_VERTEX]=p
  data[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
  var b=f.get_buffer(n*4).to_float32_array()
  var colors=PackedColorArray()
  for v in b:colors.append(Color(v,0.,0.,1.))
  data[Mesh.ARRAY_COLOR]=colors
  data[Mesh.ARRAY_INDEX]=f.get_buffer(nf*4).to_int32_array()
  var item=MeshInstance3D.new()
  item.mesh=ArrayMesh.new()
  item.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
  item.material_override=cloth
  holder.add_child(item)
  nodes[k]=item
 f.close()
 shoulders=load(folder+"/shoulders.gd").new()
 shoulders.attach(nodes,folder,label,sex)
func undress():
 for pair in saved:
  pair[4].free()
  pair[0].visible=pair[2]
  assert(pair[0].mesh==pair[1] and pair[0].visible==pair[2])
 saved.clear()
 shoulders=null
 holder.free()
 nodes.clear()
 c.equip("Base")
 c.apply_zones()
 await process_frame
 assert(c.parts.BaseTorso.visible)
 print("REMOVED ",label)
func pivot(b,from,to):
 return Transform3D(b,to-b*from)
func loc(i):
 return joint(i)*scale_m
func advance():
 var hips=loc(1)
 var neck=loc(5)
 var shoulder=loc(10)-loc(25)
 var up=(neck-hips).normalized()
 var front=shoulder.cross(up).normalized()
 var axes=Basis(up.cross(front),up,front)
 axes=axes.slerp(Basis(Quaternion(Vector3.UP,up)),.46)
 var center=Vector3(0,1.52 if sex else 1.351,-.023)
 var chest=pivot(axes,center,neck)
 nodes.Chest.transform=chest
 for s in [1,-1]:
  var j=10 if s==1 else 25
  var sh=Vector3(s*.182,1.46,-.054) if sex else Vector3(s*.148,1.296,-.032)
  var el=Vector3(s*.285,1.115,-.012) if sex else Vector3(s*.224,.99,-.010)
  var wr=Vector3(s*.363,.892,.014) if sex else Vector3(s*.303,.763,.011)
  var a=loc(j);var b=loc(j+1);var h=loc(j+2)
  if roll:
   var tr=skin_matrices(legs[1])
   var lo=Vector3.ONE*9.;var hi=-lo
   for ix in arm_samples[s]:
    var pt=deform(legs[1],tr,ix)
    lo=lo.min(pt);hi=hi.max(pt)
   var cent=(lo+hi)*.5
   if arm_samples[s].size():
    b=cent-(h-cent).normalized()*(.061 if sex else .054)
  var u=Basis(Quaternion((el-sh).normalized(),(b-a).normalized()))
  var v=Basis(Quaternion((wr-el).normalized(),(h-b).normalized()))
  var rootpoint=(chest*sh).lerp(a,.18)
  rootpoint+=axes*Vector3(-s*.014,-.005,0.)
  var target=b.lerp(rootpoint+u*(el-sh),.04 if roll else .17)
  u=Basis(Quaternion((el-sh).normalized(),(target-rootpoint).normalized()))
  v=Basis(Quaternion((wr-el).normalized(),(h-target).normalized()))
  nodes["Sleeve "+str(s)].transform=pivot(u,sh,rootpoint)
  nodes["Forearm "+str(s)].transform=pivot(v,el,target)
  if roll:nodes["Elbow "+str(s)].transform=pivot(u.slerp(v,.48),el,target)

var fold
var sim
var data=[]
var seam=PackedVector3Array()
var npoints
var torso
var pin_count
var yaw=0.
var bodyframe=[]
var q=PackedVector3Array()
var timing=[]
var current_contacts=0
var current_iters
var frameID
var manifest
func init_sim():
 sim=load("res://ivory_cloth.js").new()
 holder.add_child(sim)
 var json=FileAccess.get_file_as_string(folder+"/"+("Austrian" if sex else "Honey")+".json")
 sim.call("configure",json,legs[0][3].to_byte_array())
 var pattern=JSON.parse_string(json)
 var g=pattern.rows
 pin_count=int(pattern.fixed)
 npoints=pattern.rest.size()
 var idx=PackedInt32Array()
 var col=PackedColorArray()
 var tex=PackedVector2Array()
 var chest=nodes.Chest.mesh.surface_get_arrays(0)
 var ref=PackedVector3Array()
 seam.clear()
 for vec in pattern.rest:
  var v=Vector3(vec[0],vec[1],vec[2])
  ref.append(v)
  tex.append(Vector2(v.x+.67*v.z,v.y+.4*v.z))
  col.append(Color(.075,1.,0.,1.))
  if seam.size()<pin_count:
   var found=chest[0].find(v)
   assert(found!=-1)
   seam.append(chest[1][found])
 for j in g.size():
  for k in 2:
   for i in 29:
    var a=int(g[j][k][i])
    if j==g.size()-1 or (j>=17 and (i==0 or i==28)):col[a]=Color(0,1,0,1)
    if i==28 or j==g.size()-1:continue
    var b=int(g[j][k][i+1])
    var d=int(g[j+1][k][i])
    var h=int(g[j+1][k][i+1])
    idx.append_array(PackedInt32Array([h,b,a,d,h,a] if k else [a,b,h,a,h,d]))
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_INDEX]=idx
 data[Mesh.ARRAY_COLOR]=col
 data[Mesh.ARRAY_TEX_UV]=tex
 var out=FileAccess.open(folder+"/Runtime/"+label+".compare",FileAccess.WRITE)
 for v in [ref.to_byte_array(),idx.to_byte_array(),saved[0][4].mesh.surface_get_arrays(0)[12].to_byte_array(),saved[1][4].mesh.surface_get_arrays(0)[12].to_byte_array()]:
  out.store_32(v.size())
  out.store_buffer(v)
 out.close()
func update_display():
 shoulders.sync(nodes)
 var idx:PackedInt32Array=data[Mesh.ARRAY_INDEX]
 var n=PackedVector3Array()
 n.resize(npoints)
 for j in range(0,idx.size(),3):
  var a=idx[j]
  var b=idx[j+1]
  var h=idx[j+2]
  var normal=(q[h]-q[a]).cross(q[b]-q[a])
  n[a]+=normal
  n[b]+=normal
  n[h]+=normal
 for k in npoints:n[k]=seam[k] if k<pin_count else n[k].normalized()
 data[Mesh.ARRAY_VERTEX]=q
 data[Mesh.ARRAY_NORMAL]=n
 var current=ArrayMesh.new()
 current.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 fold.mesh=current
 fold.transform=nodes.Chest.transform
func body_points(entry):
 var tr=skin_matrices(entry)
 var p=PackedVector3Array()
 p.resize(entry[0].size())
 for j in p.size():p[j]=deform(entry,tr,j)
 return p
func physics_tick(dt,first):
 var chest=nodes.Chest.transform
 var basis=Basis(Vector3.UP,yaw)*chest.basis
 var m=PackedVector3Array([basis.x,basis.y,basis.z,chest.origin])
 var t=Time.get_ticks_usec()
 var arr:PackedByteArray=sim.call("evolve",(chest.affine_inverse()*bodyframe[0]).to_byte_array(),m.to_byte_array(),dt,first)
 var ms=(Time.get_ticks_usec()-t)/1000.
 timing.append(ms)
 assert(arr.size()==(npoints+1)*12)
 q=arr.slice(0,npoints*12).to_vector3_array()
 current_contacts=arr.decode_float(npoints*12)
 current_iters=arr.decode_float(npoints*12+4)
 frameID=arr.decode_float(npoints*12+8)
 update_display()
func dump_live(clip,i):
 if not output:
  output=FileAccess.open(folder+"/Runtime/"+label+".dat",FileAccess.WRITE)
  manifest=FileAccess.open(folder+"/Runtime/"+label+".csv",FileAccess.WRITE)
  manifest.store_line("frame,mode,index,contacts,passes,solver_ms,time")
  for a in legs:
   output.store_32(a[0].size());output.store_32(a[3].size());output.store_buffer(a[3].to_byte_array())
 for a in bodyframe:output.store_buffer(a.to_byte_array())
 for o in nodes.values():
  var t=o.transform
  output.store_buffer(PackedVector3Array([t.basis.x,t.basis.y,t.basis.z,t.origin]).to_byte_array())
 output.store_buffer(q.to_byte_array())
 manifest.store_line("%d,%s,%d,%d,%d,%.4f,%.7f"%[frameID,clip,i,current_contacts,current_iters,timing[-1],c.player.current_animation_position])
var paving
func ground():
 paving=MeshInstance3D.new()
 var plane=PlaneMesh.new()
 plane.size=Vector2(35,35)
 paving.mesh=plane
 c.actor.get_parent().add_child(paving)
 var base=paving
 var sh=Shader.new()
 sh.code="""shader_type spatial;
 varying vec3 p;
 void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
 float h(vec2 a){return fract(sin(dot(a, vec2(121.31,71.7)))*43758.5453);}
 void fragment(){
     vec2 q=(inverse(MODEL_MATRIX)*vec4(p,1.)).xz;
     float faraway=0.;
     vec2 t=q/vec2(1.38,.76); t.x+=.5*mod(floor(t.y),2.);
     vec2 d=abs(fract(t)-.5);
     float joint=smoothstep(.47,.50,max(d.x,d.y));
     vec3 stone=mix(vec3(.052,.080,.091),vec3(.079,.10,.106),h(mod(floor(t),vec2(20.,10.))));
     stone*=1.-.32*joint+.044*(h(floor(q*120.))-.5);
     float edge=-4.0;
     float band=1.-smoothstep(.015,.042,abs(abs(edge)-.105));
     stone=mix(stone,vec3(.41,.282,.126),band*.69);
     stone*=mix(1.,.48,smoothstep(.25,.38,edge));
     stone*=.99-.58*exp(-dot(p.xz,p.xz)*7.5);
     ALBEDO=stone*(1.-.28*faraway);ROUGHNESS=.95;
 }"""
 var floor_mat=ShaderMaterial.new()
 floor_mat.shader=sh
 base.material_override=floor_mat

 paving.visible=false
func orbit(i):
 paving.visible=true
 var lights=[]
 for obj in c.actor.get_parent().get_children():
  if obj is DirectionalLight3D:lights.append(obj)
 if lights.size()>0:
  lights[0].shadow_enabled=true
  lights[0].light_energy=1.86
  lights[1].light_energy=.28
  lights[2].light_energy=.72
  lights[0].directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
  lights[0].directional_shadow_max_distance=24.
  lights[0].shadow_bias=.035
  lights[0].shadow_normal_bias=.85
 c.actor.rotation=Vector3.ZERO
 paving.position.z=7.6*(float(i)/138.-.5)
 var az=TAU*i/138.-.58
 var target=Vector3(0,.81 if sex else .762,0)
 c.camera.size=2.23 if sex else 2.08
 c.camera.position=target+Vector3(sin(az)*.70710678,.70710678,cos(az)*.70710678)*14.
 c.camera.look_at(target)
 await process_frame
 await RenderingServer.frame_post_draw
 var im=vport.get_texture().get_image()
 var h=mini(im.get_height(),im.get_width())
 im=im.get_region(Rect2i(int((im.get_width()-h)/2),int((im.get_height()-h)/2),h,h))
 im.resize(576,576,Image.INTERPOLATE_LANCZOS)
 im.save_png(folder+"/Finish/"+label+"-Combat-%03d.png"%i)
 paving.visible=false
 if lights.size()>0:
  lights[0].shadow_enabled=false
  lights[0].light_energy=1.56
  lights[1].light_energy=.58
  lights[2].light_energy=1.42
 c.camera.rotation=Vector3.ZERO
func shot(clip,i,deg):
 c.actor.rotation.y=deg_to_rad(deg)
 c.camera.size=1.99 if sex else 1.84
 c.camera.position=Vector3(0,.887 if sex else .825,4)
 await process_frame
 await RenderingServer.frame_post_draw
 var im=vport.get_texture().get_image()
 var h=im.get_height()
 var width=mini(im.get_width(),roundi(h*.954))
 im=im.get_region(Rect2i(int((im.get_width()-width)/2),0,width,h))
 im.resize(668,700,Image.INTERPOLATE_LANCZOS)
 im.save_png(folder+"/Finish/"+label+"_%d_%d_%02d.png"%[clip,deg,i])
