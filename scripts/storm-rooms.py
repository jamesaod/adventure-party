"""Lay out Stormbloom's houses from their original polygons (Shapely 2.1)."""
import json
import math
from pathlib import Path
from shapely import Polygon, Point, LineString, constrained_delaunay_triangles, prepare
from shapely.ops import unary_union

root = Path(__file__).resolve().parents[1] / 'native' / 'godot'
city = json.loads((root/'stormbloom.json').read_text())
houses = next(f for f in city['features'] if f['id']=='buildings')['coordinates']
lots = json.loads((root/'storm_lots.json').read_text())


def add(p, v, t):
    return (p[0]+v[0]*t, p[1]+v[1]*t)


def across(v):
    return (-v[1], v[0])


def rect(center, direction, length, width):
    return Polygon([add(add(center, direction, a*length), across(direction), b*width)
                    for a,b in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]])


def edges_of(home):
    points = home.exterior.coords
    for a,b in zip(points,points[1:]):
        length = math.dist(a,b)
        yield a, ((b[0]-a[0])/length,(b[1]-a[1])/length), length


def connected(space, points):
    parts = getattr(space, 'geoms', [space])
    return any(all(p.covers(q) for q in points) for p in parts)


def stairs(home, edges, portal, entry):
    # Stack straight flights. Each end needs a landing and a route around the void.
    for run in [3.94, 3.34, 2.76, 2.22]:
        for origin,d,length in sorted(edges, key=lambda e:-e[2]):
            for inset in [.91,1.25,1.85,2.65,3.55]:
                for frac in [.5,.31,.69,.16,.84]:
                    c = add(add(origin,d,length*frac),across(d),inset)
                    void = rect(c,d,run,1.18)
                    access = rect(c,d,run+2.22,1.20)
                    if not home.covers(access.buffer(.23,quad_segs=1)) or portal.buffer(-.41).intersects(void):
                        continue
                    ends = [Point(add(c,d,s*(run/2+.57))) for s in [-1,1]]
                    if not connected(home.buffer(-.64).difference(void.buffer(.42)), ends+[entry]):
                        continue
                    if entry.distance(ends[0])>entry.distance(ends[1]):
                        d=(-d[0],-d[1])
                    return c,d,run,void,access,ends
    raise ValueError('No safe stair flight')


# dimensions match the collision footprints in storm_joinery.gd
sizes = dict(table=(2.36,1.74), hearth=(1.68,.73), hutch=(1.42,.54),
             bed=(1.59,2.19), chest=(1.19,.56), desk=(1.53,1.06), books=(1.27,.48))


def furnish(home, edges, blocked, void, route, kinds, part):
    walls=[rect(p[1:3],p[3:5],*p[5:]) for p in part]
    occupied=unary_union([blocked]+[wall.buffer(.18) for wall in walls])
    if walls:
        route=route+[LineString([p[1:3] for p in part]).centroid]
    found=part.copy()
    solids=[void]+walls
    for kind in kinds:
        w,h = sizes[kind]
        for a,d,length in edges:
            if length < w+.34:
                continue
            for t in [.5,.22,.78,.35,.65]:
                p = add(add(a,d,t*length),across(d),h*.5+(min(2.37,home.area*.021) if kind=='table' else .35))
                area = rect(p,d,w,h)
                if not home.covers(area.buffer(.26)) or occupied.intersects(area):
                    continue
                walk = home.buffer(-.62).difference(unary_union(solids+[area]).buffer(.40))
                if not connected(walk,route):
                    continue
                found.append([kind,*p,*d,w,h])
                solids.append(area)
                occupied=occupied.union(area.buffer(.19))
                break
            else:
                continue
            break
    return found


def timberwork(home, edges, windows, doors, access):
    # Crossbeams stop at the stairwell. A clear chord can carry a partition.
    center = home.centroid.coords[0]
    axis = max(edges, key=lambda e:e[2])[1]
    normal = across(axis)
    beams, partition = [], []
    for offset in [0,2.8,-2.8,5.6,-5.6,8.4,-8.4,11.2,-11.2,14,-14]:
        p = add(center,axis,offset)
        chord = LineString([add(p,normal,-60),add(p,normal,60)]).intersection(home.buffer(-.14))
        for section in getattr(chord,'geoms',[chord]):
            if section.is_empty or section.length<1.5:
                continue
            pieces=section.difference(access)
            for segment in getattr(pieces,'geoms',[pieces]):
                if segment.length>.4:
                    beams.append([*segment.coords[0],*segment.coords[-1]])
            if home.area<76 or partition or abs(offset)>2.81 or section.length<5.7:
                continue
            for span in getattr(pieces,'geoms',[pieces]):
                if span.length<4.75 or span.intersects(doors) or span.distance(windows)<.18:
                    continue
                c = span.interpolate(.5,normalized=True).coords[0]
                length = (span.length-1.91)/2
                sides = [add(c,normal,s*(.955+length/2)) for s in [-1,1]]
                partition = [['partition',*q,*normal,length,.18] for q in sides]
                break
    return beams,partition


def layout(i, polygon):
    home=Polygon([(x*.5,-y*.5) for x,y in polygon])
    edges=list(edges_of(home))
    side,t=lots['assignments'][i]
    a,d,length=edges[side]
    door=add(a,d,t*length)
    entry=Point(add(door,across(d),1.19))
    portal=rect(entry.coords[0],d,2.36,2.56)
    prepare(home)
    c,v,run,void,access,ends=stairs(home,edges,portal,entry)
    floor=home.difference(void)
    tiles=constrained_delaunay_triangles(floor)
    assert abs(sum(q.area for q in tiles.geoms)-floor.area)<.0001
    # Prefer uninterrupted walls for tall pieces.
    order=sorted(range(len(edges)),key=lambda j:(lots['fronts'][i][j],-edges[j][2]))
    walls=[edges[j] for j in order]
    windows=[]
    for j,(origin,axis,length) in enumerate(edges):
        if not lots['fronts'][i][j] and j!=side:
            continue
        count=max(1,round(length/3.15))
        for k in range(count):
            windows.append(rect(add(origin,axis,length*(k+.5)/count),axis,1.47,.78))
    beams,part=timberwork(home,edges,unary_union(windows),portal,access)
    if part:
        segment=LineString([p[1:3] for p in part])
        space=home.buffer(-.64).difference(unary_union([void]+[rect(p[1:3],p[3:5],*p[5:]) for p in part]).buffer(.42))
        if not connected(space,ends+[entry,segment.centroid]):
            part=[]
    main=furnish(home,walls,portal.union(access),void,ends+[entry],['table','hearth','hutch','chest'],part)
    sleeping=furnish(home,walls,access,void,ends,['bed','chest','desk','books'],part)
    study=furnish(home,walls[::-1],access,void,ends,['desk','books','bed','chest'],part)
    return dict(beams=beams,stair=[*add(c,v,-run/2),*v,run],
                deck=[list(q.exterior.coords)[:3] for q in tiles.geoms],
                items=[main,sleeping,study])


plans=[]
for i,(polygon,) in enumerate(houses):
    try:
        plans.append(layout(i,polygon))
    except ValueError:
        print('No flight',i,polygon)
assert len(plans)==len(houses)
from collections import Counter
print(Counter(p['stair'][-1] for p in plans))
for j in range(3):
    print(j, Counter(it[0] for p in plans for it in p['items'][j]), 'empty',sum(not p['items'][j] for p in plans))
(root/'storm_rooms.json').write_text(json.dumps(plans, separators=(',',':')))

