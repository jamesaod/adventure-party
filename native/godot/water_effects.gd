extends Node3D
## Presentation only. Bounded pools; no timers, navigation authority, or posed CPU mesh scans.
const Field=preload("res://outdoor_field.gd")
const Scale=preload("res://render_scale.gd")
const RING_LIMIT=96
const PARTICLE_LIMIT=384
# Reversible comparison switch; new movement spray is the default.
var legacy_actor_effects:=OS.get_cmdline_user_args().has("--legacy-actor-water-effects")
var contact_mask=preload("res://water_distance_mask.gd").new()
var rings: Array=[]
var drops: Array=[]
var tracked: Dictionary={}
var material_cache: Dictionary={}
var ring_view: MultiMeshInstance3D
var drop_view: MultiMeshInstance3D
var channel: Texture2D
var rng:=RandomNumberGenerator.new()
var elapsed:=0.0
var circular_waves:Node
var emissions:=0
var rain_intensity:=0.0
var basin_water:=0.0
var rain_credit:=0.0
var rain_points: Array[Vector2]=[]
var visible_rain_points:Array[Vector2]=[]
var rain_camera_transform:=Transform3D()
var rain_camera_size:=-1.
var rain_basin_bucket:=-1
var rain_viewport_size:=Vector2.ZERO
var active_last:=false
func prepare(texture: Texture2D) -> void:
 channel=texture; rng.seed=8276
 ring_view=pool(false,RING_LIMIT); drop_view=pool(true,PARTICLE_LIMIT)
 for z in range(-36,35,2):
  for x in range(-36,35,2):
   if Field.sample(x,z).y>0.02: rain_points.append(Vector2(x,z))
func pool(droplets: bool,limit: int) -> MultiMeshInstance3D:
 var node:=MultiMeshInstance3D.new();var mm:=MultiMesh.new()
 mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
 if droplets:
  var sphere:=SphereMesh.new();sphere.radius=0.5;sphere.height=1;sphere.radial_segments=6;sphere.rings=3;mm.mesh=sphere
 else:
  var plane:=PlaneMesh.new();plane.size=Vector2.ONE;mm.mesh=plane
 mm.instance_count=limit;mm.visible_instance_count=0;node.multimesh=mm
 var mat:=ShaderMaterial.new();mat.shader=load("res://water_effects.gdshader");mat.set_shader_parameter("channel",channel);mat.set_shader_parameter("stream_bounds",Field.field_bounds);mat.set_shader_parameter("droplets",droplets);mat.render_priority=3
 mat.set_shader_parameter("wear_map",ImageTexture.create_from_image(Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,Field.wear)));node.material_override=mat;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(node);return node
func register_actor(actor: Node3D) -> void:
 var surfaces: Array=[]
 var legs: Array=[]
 for bone in actor.skeleton.get_bone_count():
  if "foot" in actor.skeleton.get_bone_name(bone).to_lower():
   var knee: int=actor.skeleton.get_bone_parent(bone)
   if knee>=0:
    legs.append([bone,knee])
    var hip: int=actor.skeleton.get_bone_parent(knee)
    if hip>=0:legs.append([knee,hip])
 # Retain original materials, skinning and each actor's animation state.
 for mesh in actor.find_children("*","MeshInstance3D",true,false):
  if not mesh.mesh:continue
  for surface in mesh.mesh.get_surface_count():
   var original: Material=mesh.get_active_material(surface)
   if not original is StandardMaterial3D and not original.has_meta("workshop_cutoff"): continue
   var id:=original.get_instance_id()
   wet_material(original)
   surfaces.append({"mesh":weakref(mesh),"surface":surface,"dry":original,"wet":material_cache[id]})
 tracked[actor.get_instance_id()]={"actor":weakref(actor),"position":actor.position,"distance":0.0,"side":1,"idle_at":elapsed+2.5,"death_emitted":false,"contour_ready":false,"surfaces":surfaces,"legs":legs,"wet":false,"action":""}
 update_contact_materials(tracked[actor.get_instance_id()],actor)
func update_contact_materials(record: Dictionary,actor: Node3D) -> void:
 var wet:=false
 # Conservative body footprint, including a prone body crossing the bank.
 for offset in [Vector3.ZERO,Vector3(2.5,0,0),Vector3(-2.5,0,0),Vector3(0,0,2.5),Vector3(0,0,-2.5)]:
  var point: Vector3=actor.position+offset
  if Field.walk_depth(point.x,point.z)>0.002:wet=true;break
 if record.wet==wet:return
 record.wet=wet
 for surface in record.surfaces:
  var mesh=surface.mesh.get_ref()
  if is_instance_valid(mesh):mesh.set_surface_override_material(surface.surface,preload("res://cloud_materials.gd").resolve(surface.wet if wet else surface.dry))
func water_hit(point: Vector3) -> Variant:
 if Field.bridge!=null and Field.bridge.contains(point.x,point.z) and point.y>=Field.bridge.height(point.x)-.09:return null
 var s:=Field.sample(point.x,point.z)
 if s.y<=0.002:
  if s.x>0.001:return null
  var elevation:=Field.elevation(point.x,point.z)-Field.Contours.lift(point.x,point.z)
  var depth:float=maxf(0,basin_water-0.1524-elevation/Scale.AUTHORED_TO_WORLD)
  if depth<=0.002:return null
  return Vector3(point.x,(basin_water-0.1524)*Scale.AUTHORED_TO_WORLD+0.004+Field.Contours.lift(point.x,point.z),point.z)
 return Vector3(point.x,(s.y-s.x+0.012)*Scale.AUTHORED_TO_WORLD,point.z)
func add_ring(point: Vector3,life: float,reach: float,strength: float) -> void:
 if rings.size()>=RING_LIMIT:rings.pop_front()
 rings.append({"p":point,"age":0.0,"life":life,"reach":reach,"strength":strength})
func emit_at(point: Vector3,kind: String="foot") -> bool:
 if not legacy_actor_effects and kind in ["foot","idle","impact"]:return false
 var hit=water_hit(point)
 if hit==null:return false
 emissions+=1
 if kind in ["rain","arrow"] and is_instance_valid(circular_waves):
  circular_waves.emit_at(hit,1.1 if kind=="rain" else .85,kind)
  return true
 if kind=="idle":add_ring(hit,1.6,0.48,0.35);return true
 if kind=="impact":
  for i in 3:add_ring(hit,1.35+i*0.22,1.35+i*0.5,0.95-i*0.18)
 else:add_ring(hit,0.85 if kind=="foot" else 1.1,0.4 if kind=="foot" else 0.28,0.75)
 var count:=140 if kind=="impact" else 7 if kind=="foot" else 2
 for i in count:
  if drops.size()>=PARTICLE_LIMIT:drops.pop_front()
  var mist:=kind=="impact" and i>=120
  var angle:=rng.randf()*TAU
  var speed:=rng.randf_range(0.65,2.25) if kind=="impact" else rng.randf_range(0.175,0.525)
  var up:=rng.randf_range(2.6,4.5) if kind=="impact" else rng.randf_range(1.15,1.5)
  if mist:speed=rng.randf_range(0.25,0.9);up=rng.randf_range(0.65,1.35)
  drops.append({"p":hit,"v":Vector3(cos(angle)*speed,up,sin(angle)*speed),"age":0.0,"life":rng.randf_range(1.3,1.75) if kind=="impact" else 0.72,"mist":mist})
 return true
func track_actors() -> void:
 for id in tracked.keys():
  var record: Dictionary=tracked[id];var actor=record.actor.get_ref()
  if not is_instance_valid(actor):tracked.erase(id);continue
  var p: Vector3=actor.position;var distance:=Vector2(p.x-record.position.x,p.z-record.position.z).length()
  if distance>0.0001 or record.action!=actor.action:update_contact_materials(record,actor)
  record.action=actor.action
  var contacts: Array=[]
  if legacy_actor_effects and actor.action!="death":contacts=leg_contacts(actor,record)
  if actor.action=="death":
   if legacy_actor_effects and not record.death_emitted and actor.clock>=0.4:emit_at(p,"impact");record.death_emitted=true
   var clip: Dictionary=actor.definition.assignments.death
   if not record.contour_ready and actor.clock*float(clip.get("speed",1))>=float(clip.end)-float(clip.start):
    record.contour_ready=true;prepare_corpse_fringe(actor)
  elif legacy_actor_effects and distance<2.0:
   record.distance+=distance
   if distance>0.002:record.idle_at=elapsed+2.5
   if record.distance>=0.45:
    record.distance=fmod(record.distance,0.45);record.side=-record.side
    for contact in contacts:emit_at(contact)
   elif elapsed>=record.idle_at:
    for contact in contacts:emit_at(contact,"idle")
    record.idle_at=elapsed+rng.randf_range(2.2,4.2)
  else:record.distance=0.0
  record.position=p
func update_rain_sites()->void:
 var camera:=get_viewport().get_camera_3d()
 if camera==null:
  visible_rain_points=rain_points
  return
 var viewport_size:=get_viewport().get_visible_rect().size
 var basin_bucket:=int(basin_water*100.)
 if camera.global_transform==rain_camera_transform and camera.size==rain_camera_size and viewport_size==rain_viewport_size and basin_bucket==rain_basin_bucket:return
 rain_camera_transform=camera.global_transform;rain_camera_size=camera.size;rain_viewport_size=viewport_size;rain_basin_bucket=basin_bucket
 visible_rain_points.clear()
 var candidates:Array[Vector2]=rain_points
 if basin_water>.002:
  candidates=[]
  for z in range(-36,35,2):
   for x in range(-36,35,2):candidates.append(Vector2(x,z))
 for point in candidates:
  var hit=water_hit(Vector3(point.x,0.,point.y))
  if hit!=null and camera.is_position_in_frustum(hit):visible_rain_points.append(point)
func _process(delta: float) -> void:
 var stamp:int=preload("res://combat_profiler.gd").start()
 _profiled_process(delta)
 preload("res://combat_profiler.gd").finish("Water / effects + rain",stamp)

func _profiled_process(delta: float)->void:
 var dt:=minf(delta,0.1);elapsed+=dt;track_actors();contact_mask.update()
 if rain_intensity>0.:update_rain_sites()
 rain_credit=minf(8,rain_credit+dt*(10.*rain_intensity if is_instance_valid(circular_waves) else 80.*rain_intensity*rain_intensity))
 while rain_credit>=1 and not visible_rain_points.is_empty():
  rain_credit-=1
  for attempt in 8:
   var p:=visible_rain_points[rng.randi_range(0,visible_rain_points.size()-1)]
   if emit_at(Vector3(p.x+rng.randf_range(-1,1),0,p.y+rng.randf_range(-1,1)),"rain"):break
 if rings.is_empty() and drops.is_empty() and not active_last:return
 for ring in rings:ring.age+=dt
 rings=rings.filter(func(r):return r.age<r.life)
 for i in rings.size():
  var r: Dictionary=rings[i];var radius: float=0.02+r.reach*r.age/r.life
  ring_view.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(radius*2.0/0.85,1,radius*2.0/0.85)),r.p))
  ring_view.multimesh.set_instance_custom_data(i,Color((1-r.age/r.life)*r.strength,0,0,0))
 ring_view.multimesh.visible_instance_count=rings.size()
 for drop in drops:drop.age+=dt
 drops=drops.filter(func(d):return d.age<d.life and d.v.y*d.age-(0.2 if d.mist else 1.8)*d.age*d.age>=0)
 for i in drops.size():
  var d: Dictionary=drops[i];var p: Vector3=d.p+d.v*d.age;p.y-=(0.2 if d.mist else 1.8)*d.age*d.age
  var size: float=0.12*(1+d.age) if d.mist else 0.025
  drop_view.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p))
  drop_view.multimesh.set_instance_custom_data(i,Color((1-d.age/d.life)*(0.12 if d.mist else 0.7),0,0,0))
 drop_view.multimesh.visible_instance_count=drops.size();active_last=not rings.is_empty() or not drops.is_empty()

func prepare_corpse_fringe(actor: Node3D) -> void:
 var segments: Array=[]
 for part in actor.get_meta("death_geometry",[]):
  var positions:=PackedVector3Array();var heights:=PackedFloat32Array();var wet:=PackedByteArray()
  for point in part.vertices:
   var world: Vector3=actor.global_transform*point+Vector3.UP*actor.death_lift
   var sample:=Field.sample(world.x,world.z)
   positions.append(world);heights.append(world.y-(sample.y-sample.x)*Scale.AUTHORED_TO_WORLD);wet.append(1 if sample.y>0.002 else 0)
  var indices: PackedInt32Array=part.indices
  var count: int=indices.size() if not indices.is_empty() else positions.size()
  for triangle in range(0,count-2,3):
   var hits: Array[Vector3]=[]
   for edge in 3:
    var a: int=indices[triangle+edge] if not indices.is_empty() else triangle+edge
    var b: int=indices[triangle+(edge+1)%3] if not indices.is_empty() else triangle+(edge+1)%3
    if (heights[a]<0)==(heights[b]<0) or (wet[a]==0 and wet[b]==0):continue
    var point:=positions[a].lerp(positions[b],heights[a]/(heights[a]-heights[b]))
    point.y+=0.016;hits.append(point)
   if hits.size()!=2:continue
   segments.append([Vector2(hits[0].x,hits[0].z),Vector2(hits[1].x,hits[1].z)])
 var id:=actor.get_instance_id()
 contact_mask.put(id,segments)
 actor.tree_exiting.connect(func():contact_mask.remove(id),CONNECT_ONE_SHOT)

# Intersect animated ankle-knee and knee-hip segments with the local water surface.
# Only a handful of bone transforms per actor; no skinned vertex readback.
func leg_contacts(actor: Node3D,record: Dictionary) -> Array[Vector3]:
 var contacts: Array[Vector3]=[]
 if not record.wet:return contacts
 for segment in record.legs:
  var a: Vector3=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(segment[0]).origin
  var b: Vector3=actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(segment[1]).origin
  var sa:=Field.sample(a.x,a.z);var sb:=Field.sample(b.x,b.z)
  var ha:=a.y-(sa.y-sa.x)*Scale.AUTHORED_TO_WORLD
  var hb:=b.y-(sb.y-sb.x)*Scale.AUTHORED_TO_WORLD
  if (ha<0)==(hb<0):continue
  for step in 6:
   var middle:=a.lerp(b,0.5);var sample:=Field.sample(middle.x,middle.z)
   var h:=middle.y-(sample.y-sample.x)*Scale.AUTHORED_TO_WORLD
   if (h<0)==(ha<0):a=middle;ha=h
   else:b=middle
  var hit=water_hit(a.lerp(b,0.5))
  if hit==null:continue
  var duplicate:=false
  for previous in contacts:
   if previous.distance_squared_to(hit)<0.0004:duplicate=true;break
  if not duplicate:contacts.append(hit)
 return contacts


# Same shared submerged tint for retained arrows; no actor tracking or pose work.
func wet_material(original: Material) -> Material:
 var id:=original.get_instance_id()
 if not material_cache.has(id):
  var copy: Material=original.duplicate()
  var contact:=ShaderMaterial.new();contact.shader=load("res://water_contact.gdshader");contact.set_shader_parameter("channel",channel);contact.set_shader_parameter("vertical_scale",Scale.AUTHORED_TO_WORLD);contact.set_shader_parameter("stream_bounds",Field.field_bounds);contact.render_priority=2
  var cutout=original.albedo_texture if original is StandardMaterial3D else original.get_meta("workshop_cutout",null)
  if cutout:
   contact.set_shader_parameter("cutout",cutout);contact.set_shader_parameter("has_cutout",true)
   contact.set_shader_parameter("cutoff",(original.alpha_scissor_threshold if original.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.01) if original is StandardMaterial3D else original.get_meta("workshop_cutoff",0.01))
  copy.next_pass=contact;material_cache[id]=copy
 return material_cache[id]

func tint_projectile(mesh: MeshInstance3D) -> void:
 for surface in mesh.mesh.get_surface_count():
  var original=mesh.mesh.surface_get_material(surface)
  if original is StandardMaterial3D:mesh.set_surface_override_material(surface,preload("res://cloud_materials.gd").resolve(wet_material(original)))
