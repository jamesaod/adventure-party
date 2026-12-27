extends MeshInstance3D

# Each strip follows the actual support surface. UV.x stores the local
# retention fraction and UV.y the maximum thickness in world units.
var surface:=SurfaceTool.new()
var last_depth:float=-1.
var weather:Node
const PROFILE=[-1.,-.98,-.91,-.72,-.4,0.,.4,.72,.91,.98,1.]

func _init():
 name="BridgeSnow"
 visible=false
 extra_cull_margin=.25
 surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func vertex(p:Vector3,n:Vector3,w:float,limit:float):
 surface.set_uv(Vector2(w,limit))
 surface.set_normal(n)
 surface.add_vertex(p)

# Quarter-ellipse samples cluster near the lip. Both axes taper at corners.
func deck_segment(a:Vector3,b:Vector3,span:Vector3,first:bool,last:bool):
 var xs:=[0.,1./6.,2./6.,.5,4./6.,5./6.,1.]
 var zs:=[]
 for j in 49:zs.append(j/48.)
 for t in [.012,.048,.11,.20,.32,.46,.62,.8]:
  if first:xs.append(t*.72)
  if last:xs.append(1.-t*.72)
  zs.append(t*.06)
  zs.append(1.-t*.06)
 xs.sort()
 zs.sort()
 for i in xs.size()-1:
  for j in zs.size()-1:
   for k in [0,1,2,2,1,3]:
    var x:float=xs[i+k%2]
    var z:float=zs[j+(1 if k>=2 else 0)]
    var ex:=minf(0.,x/.72-1.) if first else (maxf(0.,1.-(1.-x)/.72) if last else 0.)
    var ez:=signf(z-.5)*maxf(0.,1.-minf(z,1.-z)/.06)
    surface.set_uv2(Vector2(ex,ez))
    vertex(a.lerp(b,x)+span*z,Vector3.UP,1.,-1.)
 surface.set_uv2(Vector2.ZERO)

# Closed cross sections, including the underside where a rail meets a post.
func strip(a:Vector3,b:Vector3,width:float,limit:float):
 var side:=Vector3.UP.cross(b-a).normalized()*width*.5
 for i in PROFILE.size()-1:
  for corner in [0,1,2,2,1,3]:
   var u:float=PROFILE[i+corner%2]
   var p:Vector3=(a if corner<2 else b)+side*u
   var edge:float=pow(absf(u),4.)
   var weight:=sqrt(maxf(0.,1.-edge))
   vertex(p,(Vector3.UP*weight+side.normalized()*signf(u)*edge).normalized(),weight,limit)
  for corner in [0,2,1,2,3,1]:
   vertex((a if corner<2 else b)+side*PROFILE[i+corner%2],Vector3.DOWN,0.,limit)
  for end in [a,b]:
   var n:Vector3=(b-a).normalized()*(1 if end==b else -1)
   for corner in [0,1,2,2,1,3]:
    var u:float=PROFILE[i+corner%2]
    vertex(end+side*u,n,sqrt(maxf(0.,1.-pow(absf(u),4.))) if corner>=2 else 0.,limit)

func post_cap(center:Vector3):
 # Squared footprint eases into a dome in both horizontal directions.
 for i in 24:
  for j in 8:
   for k in [0,1,2,2,1,3]:
    var angle:float=TAU*(i+k%2)/24.
    var dir:=Vector3(cos(angle),0,sin(angle))
    var t:float=PI*.5*(j+(1 if k>=2 else 0))/8.
    var radius:float=.061/pow(pow(absf(dir.x),6.)+pow(absf(dir.z),6.),1./6.)
    vertex(center+dir*radius*cos(t),dir*cos(t)+Vector3.UP*sin(t),sin(t),.057)

func finish():
 mesh=surface.commit()
 surface=null
 var coat:=ShaderMaterial.new()
 coat.shader=preload("res://bridge_snow.gdshader")
 material_override=coat

func _ready():
 weather=get_parent().get_parent().get_node("Snow")


func _process(_delta:float):
 var depth:float=weather.branch_depth()*preload("res://render_scale.gd").AUTHORED_TO_WORLD
 # Use the same camera scale during both the shadow and colour passes.
 if depth>.0001:
  var camera=get_viewport().get_camera_3d()
  var scale_y:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
  if camera!=null and weather.get_parent().ground_material.get_shader_parameter("source_snow_projection"):
   var up:Vector3=camera.global_basis.transposed()*Vector3.UP
   scale_y=.234375/maxf(.01,Vector2(up.x,up.y).length())
  material_override.set_shader_parameter("deck_scale",scale_y)
 if depth==last_depth:return
 last_depth=depth
 visible=depth>.0001
 material_override.set_shader_parameter("depth",depth)
