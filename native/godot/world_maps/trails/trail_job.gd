extends RefCounted
var paths=[]
var bounds=Vector4.ZERO
var resolution=512
static func points_for(path:Dictionary)->PackedVector2Array:
 var result=PackedVector2Array()
 var points=path.points
 for i in range(points.size()-1):
  var a=Vector2(points[maxi(i-1,0)].x,points[maxi(i-1,0)].y)
  var b=Vector2(points[i].x,points[i].y)
  var c=Vector2(points[i+1].x,points[i+1].y)
  var d=Vector2(points[mini(i+2,points.size()-1)].x,points[mini(i+2,points.size()-1)].y)
  var steps=maxi(2,ceili(b.distance_to(c)/.10))
  for j in steps:
   result.append(b.cubic_interpolate(c,a,d,float(j)/steps))
 result.append(Vector2(points[-1].x,points[-1].y))
 return result
func run()->Image:
 # Stable world-space noise: broad encroaching clumps plus smaller edge breaks.
 var broad=FastNoiseLite.new();broad.seed=7319;broad.frequency=2.3;broad.fractal_octaves=2
 var fine=FastNoiseLite.new();fine.seed=1943;fine.frequency=11.;fine.fractal_octaves=2
 var values=PackedFloat32Array();values.resize(resolution*resolution)
 var span=Vector2(bounds.z,bounds.w)
 var origin=Vector2(bounds.x,bounds.y)
 for path in paths:
  var points=points_for(path)
  var half=float(path.width)*.5
  var fringe=minf(.30,half*.8)
  var amplitude=half*.50
  var radius=half+fringe+amplitude*2.
  for i in range(points.size()-1):
   var a=points[i];var b=points[i+1];var ab=b-a
   var lo=((a.min(b)-Vector2.ONE*radius-origin)/span*resolution-Vector2.ONE).floor()
   var hi=((a.max(b)+Vector2.ONE*radius-origin)/span*resolution+Vector2.ONE).ceil()
   for y in range(maxi(0,int(lo.y)),mini(resolution,int(hi.y)+1)):
    for x in range(maxi(0,int(lo.x)),mini(resolution,int(hi.x)+1)):
     var p=origin+(Vector2(x,y)+Vector2(.5,.5))/resolution*span
     var t=clampf((p-a).dot(ab)/maxf(ab.length_squared(),.000001),0.,1.)
     var distance=p.distance_to(a+ab*t)
     var noise=broad.get_noise_2d(p.x,p.y)*.8+fine.get_noise_2d(p.x,p.y)*.2
     var offset=noise*amplitude*2.*smoothstep(0.,half*.65,distance)
     var weight=1.-smoothstep(half-fringe,half+fringe,distance+offset)
     var k=y*resolution+x
     values[k]=maxf(values[k],weight)
 return Image.create_from_data(resolution,resolution,false,Image.FORMAT_RF,values.to_byte_array())
