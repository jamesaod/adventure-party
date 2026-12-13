extends RefCounted
static func calculate(gen)->Dictionary:
 var lo=Vector2(INF,INF);var hi=-lo
 for k in gen.cells:
  for i in range(6):
   var p=gen.corner(gen.coord(k),i);var q=Vector2(p.x,p.z)
   lo=lo.min(q);hi=hi.max(q)
 lo-=Vector2.ONE*.4;hi+=Vector2.ONE*.4
 var extent=hi-lo
 var size=1024
 var image=Image.create(size,size,false,Image.FORMAT_RF);image.fill(Color(1,0,0))
 var segments=0
 for k in gen.generated_rocks:
  var c=gen.coord(k)
  var plane_n=gen.normal(c);var plane_o=gen.center(c);plane_o.y=gen.height(c,plane_o)
  for instance in gen.generated_rocks[k]:
   if not instance.has("cap"):continue
   var cap=instance.cap
   for i in range(cap.size()):
    var a=cap[i];var b=cap[(i+1)%cap.size()]
    var delta=b-a
    if delta.length()<.0001:continue
    var outside=Vector2(delta.y,-delta.x).normalized()
    # Subdivide contact checks to avoid painting overlapping rock boundaries.
    for part in range(4):
     var aa=a.lerp(b,part/4.);var bb=a.lerp(b,(part+1)/4.)
     var probe=(aa+bb)*.5+outside*.012
     var world=Vector3(probe.x,0,probe.y);world.y=gen.cut_height(c,world)
     var owner=gen.from_world(world)
     if not gen.cells.has(gen.key(owner)):continue
     if absf(gen.height(owner,world)-world.y)>.015 or gen.is_cut_rock(world):continue
     segments+=1
     var p0=Vector3(aa.x,0,aa.y);p0.y=gen.cut_height(c,p0)
     var p1=Vector3(bb.x,0,bb.y);p1.y=gen.cut_height(c,p1)
     var low=((aa.min(bb)-Vector2.ONE*.35-lo)/extent*size).floor()
     var high=((aa.max(bb)+Vector2.ONE*.35-lo)/extent*size).ceil()
     for y in range(maxi(0,int(low.y)),mini(size,int(high.y)+1)):
      for x in range(maxi(0,int(low.x)),mini(size,int(high.x)+1)):
       var uv=lo+(Vector2(x,y)+Vector2.ONE*.5)/size*extent
       var point=Vector3(uv.x,0,uv.y);point.y=plane_o.y-(plane_n.x*(point.x-plane_o.x)+plane_n.z*(point.z-plane_o.z))/plane_n.y
       var d=p1-p0;var t=clampf((point-p0).dot(d)/d.length_squared(),0.,1.)
       var distance=point.distance_to(p0+d*t)
       if distance<image.get_pixel(x,y).r:image.set_pixel(x,y,Color(distance,0,0))

 return {"image":image,"bounds":Vector4(lo.x,lo.y,extent.x,extent.y),"segments":segments}
static func apply(editor,result:Dictionary):
 editor.material.set_shader_parameter("cut_edge_distance",ImageTexture.create_from_image(result.image))
 editor.material.set_shader_parameter("cut_edge_bounds",result.bounds)
 editor.material.set_shader_parameter("cut_edge_ready",true)
static func build(editor):
 apply(editor,calculate(editor.gen))
