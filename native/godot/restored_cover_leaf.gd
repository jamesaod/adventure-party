extends RefCounted
var mesh_detail:=0
func triangle(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3, ua: Vector2,ub: Vector2,uc: Vector2,col: Color) -> void:
    var normal := (b-a).cross(c-a).normalized()
    for v in [[a,ua],[b,ub],[c,uc]]:
        st.set_normal(normal)
        st.set_uv(v[1])
        # UV2 distinguishes living leaves, petals, and dry seed heads.
        st.set_uv2(Vector2(col.r,col.g))
        st.add_vertex(v[0])

func leaf(st: SurfaceTool, root: Vector3, direction: Vector3, height: float, reach: float, width: float, droop: float, tag: float = 0.0, segments: int = 10) -> void:
    segments = maxi(2, segments / (1 << mesh_detail))
    var side := direction.cross(Vector3.UP).normalized()
    for j in range(segments):
        var t0 := float(j)/segments
        var t1 := float(j+1)/segments
        var points: Array[Vector3] = []
        for t in [t0,t1]:
            var center: Vector3 = root + direction*reach*pow(t,1.45)+Vector3.UP*(height*t-droop*t*t*t)
            var w := width*pow(maxf(0.0,sin(PI*pow(t,0.7))),0.72)
            var twist_side := side.rotated(direction,t*0.5-0.2)
            points.append(center-twist_side*w)
            points.append(center+Vector3.UP*w*0.26)
            points.append(center+twist_side*w)
        var tag_color := Color(tag,0,0)
        for half in range(2):
            var u0 := float(half)*0.5
            var u1 := u0+0.5
            triangle(st,points[half],points[half+3],points[half+1],Vector2(u0,t0),Vector2(u0,t1),Vector2(u1,t0),tag_color)
            triangle(st,points[half+1],points[half+3],points[half+4],Vector2(u1,t0),Vector2(u0,t1),Vector2(u1,t1),tag_color)

