"""Stormbloom roof plans. Requires Shapely 2.1 and py-straight-skeleton 0.1.0."""
import json
import math
from pathlib import Path

from py_straight_skeleton import compute_skeleton
from shapely import Point, Polygon, constrained_delaunay_triangles, union_all

root = Path(__file__).resolve().parents[1] / 'native' / 'godot'
houses = next(f for f in json.loads((root/'stormbloom.json').read_text())['features']
              if f['id']=='buildings')['coordinates']
entries = json.loads((root/'storm_lots.json').read_text())['assignments']
rooms = json.loads((root/'storm_rooms.json').read_text())


def plan(i, outline):
    ring = [(x*.5,-z*.5) for x,z in outline]
    home = Polygon(ring)
    side,t = entries[i]
    a,b = ring[side],ring[(side+1)%len(ring)]
    front = math.dist(a,b)
    unit = [(a[j]-b[j])/front for j in range(2)]
    def along(p):
        return sum(x*y for x,y in zip(p,unit))
    spans = [along(p) for p in ring]
    span = max(spans)-min(spans)
    # Only use the original gable treatment where the entrance wall actually
    # spans the roof and the opposite wall is nearly parallel.
    gable = (len(ring)==4 and home.area/home.minimum_rotated_rectangle.area>.90
             and front/span>.91 and home.area/span**2>.65
             and min(abs(spans[j]-spans[(j+1)%4]) for j in range(4))<.12*span)
    hearth = next(p[1:3] for p in rooms[i]['items'][0] if p[0]=='hearth')
    inner = home.buffer(-1.58)
    if inner.is_empty:
        inner = home.buffer(-.7)
    assert not inner.is_empty
    anchor = inner.exterior.interpolate(inner.exterior.project(Point(hearth))) if inner.geom_type=='Polygon' else inner.representative_point()
    assert home.covers(anchor.buffer(.60))
    result = dict(stack=[anchor.x,anchor.y])
    if gable:
        result['height'] = max(.29,min(.82,8/span))*(span/2-abs(along(result['stack'])-(max(spans)+min(spans))/2))
        return result

    # Each hip or valley is shared by two planar faces with identical endpoints.
    sk = compute_skeleton(ring,[])
    slope = min(.89,5.6/max(n.time for n in sk.nodes))
    def point(node):
        return (node.position.x,node.position.y)
    def vertex(node):
        return [*point(node),node.time*slope]
    tris, ridges, faces = [], [], []
    for loop in sk.get_faces():
        nodes = [sk.nodes[j] for j in loop]
        lookup = {point(n):vertex(n) for n in nodes}
        face = Polygon([point(n) for n in nodes])
        assert face.is_valid
        faces.append(face)
        if face.covers(anchor):
            (x,z),(u,v) = map(point,nodes[:2])
            result['height'] = abs((u-x)*(anchor.y-z)-(v-z)*(anchor.x-x))*slope/math.hypot(u-x,v-z)
        for tri in constrained_delaunay_triangles(face).geoms:
            tris.append([lookup[p] for p in list(tri.exterior.coords)[:3]])
        for a,b in zip(loop,loop[1:]):
            if a<b and (sk.nodes[a].time or sk.nodes[b].time):
                ridges.append([vertex(sk.nodes[a]),vertex(sk.nodes[b])])
    assert home.symmetric_difference(union_all(faces)).area < .00001
    assert abs(sum(face.area for face in faces)-home.area)<.00001
    assert 'height' in result
    result.update(tris=tris,ridges=ridges)
    return result


plans=[plan(i,polygon) for i,(polygon,) in enumerate(houses)]
print(len(plans),'roofs,',sum('tris' in p for p in plans),'hips and valleys')
(root/'storm_roofs.json').write_text(json.dumps(plans,separators=(',',':')))

