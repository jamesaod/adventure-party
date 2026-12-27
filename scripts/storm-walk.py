"""Bake a pedestrian network from the same metres, thresholds and street mesh as Stormbloom."""
from pathlib import Path
import json, math, random
import shapely as g
from shapely import Point, Polygon, LineString, box
import numpy as np
root=Path(__file__).resolve().parents[1]/'native'/'godot'
def read(s):return json.loads((root/(s+'.json')).read_text())
city={f['id']:f for f in read('stormbloom')['features']}
lots=read('storm_lots')
streets=read('storm_streets')
rooms=read('storm_rooms')
def ring(coords):return [(x*.5,-z*.5) for x,z in coords]
def add(a,b,t=1):return (a[0]+b[0]*t,a[1]+b[1]*t)
def unit(a,b):return ((b[0]-a[0])/math.dist(a,b),(b[1]-a[1])/math.dist(a,b))
def perp(v):return (v[1],-v[0])
def rect(p,d,w,h):
    return Polygon([add(add(p,d,x*w),perp(d),z*h) for x,z in ((-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5))])
homes=[Polygon(ring(h[0])) for h in city['buildings']['coordinates']]
walls=[LineString(s).buffer(1.56,quad_segs=2) for s in lots['walls']]
trees=[Point(t).buffer(1.6,quad_segs=3) for t in streets['trees']]
shore=Polygon(ring(city['water']['coordinates'][0][0]))
sq=Polygon(ring(city['squares']['coordinates'][0][0]))
roads=g.union_all(g.polygons(np.array(streets['center']).reshape(-1,3,2)))
rim=Polygon(ring(city['walls']['geometries'][0]['coordinates'][0]))
land=g.union_all([rim,Polygon(ring(city['walls']['geometries'][1]['coordinates'][0]))]+homes).convex_hull.buffer(4,quad_segs=2).difference(shore.buffer(.54))

tables=[(-10,-5),(-10,1),(-10,7),(3,-6),(3,0),(3,6)]
stalls=[box(x-1.07,z-1.71,x+1.07,z+1.71) for x,z in tables]
obstacles=walls+trees+stalls+[h.buffer(.58,join_style='mitre',mitre_limit=1.6) for h in homes]
free=max(g.get_parts(land.difference(g.union_all(obstacles))),key=lambda h:h.area)
g.prepare(free)
pts=[]; keys={}; edges=set()
def point(p):
    k=tuple(round(v,5) for v in p)
    if k not in keys:
        keys[k]=len(pts)
        pts.append(k)
    return keys[k]
def join(a,b):
    if a!=b: edges.add(tuple(sorted((a,b))))
triangles=g.get_parts(g.constrained_delaunay_triangles(free))
index=g.STRtree(triangles)
ids=[]
for t in triangles:
    a,b,c=[point(p) for p in list(t.exterior.coords)[:3]]
    join(a,b);join(b,c);join(c,a)
    ids.append([a,b,c])
def dest(p):
    matches=index.query(Point(p),predicate='intersects')
    if len(matches)==0:
        raise ValueError((p,Point(p).distance(free)))
    i=point(p)
    for j in ids[matches[0]]:join(i,j)
    ids[matches[0]].append(i)
    return i
doors=[]
for i,h in enumerate(homes):
    side,t=lots['assignments'][i][:2]
    a,b=list(h.exterior.coords)[side:side+2]
    p=add(a,unit(a,b),math.dist(a,b)*t)
    n=perp(unit(a,b))
    approach=add(p,n,1.28)
    if not free.contains(Point(approach)):approach=add(p,n,.7)
    if not free.contains(Point(approach)):
        print('bad',i,p,round(Point(approach).distance(free),1))
        continue
    doors.append([dest(approach),*p,*n,round(h.area)])

assert len(homes)==len(doors)
# Work and shopping positions are paired across the same counter.
counters=[]
for x,z in tables:
    s=1 if x<0 else -1
    counters.append([x,z,s,dest((x-1.21*s,z)),dest((x+1.24*s,z-.61)),dest((x+1.24*s,z+.61))])
square=[dest(p) for p in [(-6,6),(-6,-6),(0,10),(-2,-10),(7,4),(7,-4),(-6,1),(-1,2)]]
# Paired meeting places leave the centre aisle and pier approaches open.
pairs_in_square=[[dest((x-.76,z)),dest((x+.76,z))] for x,z in
                 [(-5,3),(-3,-7),(-4,12),(4,-10),(8,1)]]
watch=[]
for ap,x,z,nx,nz,_ in doors:
    for off in [-2.4,2.4,-1.55,1.55]:
        pt=add(pts[ap],perp((nx,nz)),off)
        if free.contains(Point(pt)) and all(math.dist(pt,pts[e[0]])>1.46 for e in doors):
            watch.append(dest(pt));break
    else:watch.append(ap)
piers=[]
for d in city['planks']['geometries']:
    foot,end=ring(d['coordinates'])
    axis=unit(foot,end)
    start=dest(add(foot,axis,-1.2))
    piers.append((start,foot,axis))
# Add local sight lines. This prevents long queues at triangle corners.
search=g.STRtree(g.points(pts))
pairs=search.query(g.points(pts),predicate='dwithin',distance=14).T
pairs=pairs[pairs[:,0]<pairs[:,1]]
for a,b in pairs[g.covers(free,g.linestrings(np.array(pts)[pairs]))]:
    join(int(a),int(b))
# Only the narrow centre strip of each pier is navigable.
docks=[]
for start,foot,axis in piers:
    jobs=[]
    for distance in [3.2,7.1,11.2,14.4]:
        nxt=point(add(foot,axis,distance))
        join(start,nxt)
        start=nxt
        jobs.append(nxt)
    docks.append(jobs)
# Ground-floor standing places with a clear line to the vestibule.
interiors=[]
for i,(ap,x,z,nx,nz,area) in enumerate(doors):
    p=(x,z);n=(nx,nz)
    entry=point(p);inside=add(p,n,-1.66)
    join(ap,entry); join(entry,point(inside))
    room=rooms[i]
    fixtures=[rect(o[1:3],o[3:5],*o[5:]) for o in room['items'][0]]
    a,b,c,d,run=room['stair']
    fixtures.append(rect(add((a,b),(c,d),run/2),(c,d),run,1.22))
    clear=homes[i].buffer(-.53).difference(g.union_all(fixtures).buffer(.41))
    # A fully open leaf extends down the left wall of the entrance.
    hinge=add(p,perp(n),-.655)
    leaf=LineString([hinge,add(hinge,n,-1.49)]).buffer(.48)
    clear=clear.difference(leaf)
    places=[]
    for depth in [3.6,2.65,4.6,1.78,2.34,3.12,2.12]:
        for off in [1.34,-1.34,2.38,-2.38,.55,-.55,0.]:
            q=add(add(p,n,-depth),perp(n),off)
            if any(math.dist(pts[k],q)<1.18 for k in places):continue
            if clear.covers(LineString([inside,q])):
                places.append(point(q));join(point(inside),point(q))
    if not places:places=[point(inside)]
    interiors.append(places[:6])
# Walk heights. One bit per 25 cm sample per surface.
import base64
lo_x,lo_z,hi_x,hi_z=land.bounds
w=math.ceil((hi_x-lo_x)*4);h=math.ceil((hi_z-lo_z)*4)
def mask(surface):
    g.prepare(surface)
    cells=g.contains_xy(surface,lo_x+(np.arange(w)+.5)*.25,lo_z+(np.arange(h)[:,None]+.5)*.25)
    return base64.b64encode(np.packbits(cells,bitorder='little')).decode()
paving=g.union_all(g.polygons(np.array(streets['paving']).reshape(-1,3,2)))
roadmask=mask(roads.buffer(.13));pavemask=mask(paving.buffer(.16))
from collections import defaultdict,Counter
adj=defaultdict(list)
for a,b in edges:adj[a].append(b);adj[b].append(a)
seen=set();todo=[square[0]]
while todo:
    i=todo.pop()
    if i not in seen:
        seen.add(i);todo.extend(adj[i])
assert len(seen)==len(pts)
print('Connected',len(doors),'doors',len(pts),'nodes',len(edges),'edges, standing places',Counter(map(len,interiors)))
data=dict(points=pts,edges=sorted(edges),entries=doors,rooms=interiors,stalls=counters,square=square,docks=docks,meetings=pairs_in_square,posts=watch,
    bounds=[lo_x,lo_z,w,h],paving=pavemask,road=roadmask)
(root/'storm_walk.json').write_text(json.dumps(data,separators=(',',':')))

