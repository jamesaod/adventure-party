"""Plan walks to real furniture after storm-day.py. Requires the floor list from --people-check."""
from pathlib import Path
from collections import Counter,defaultdict
import json,math,heapq
import numpy as np
import shapely as g
from shapely import Polygon,Point,LineString
root=Path(__file__).resolve().parents[1]/'native'/'godot'
def load(name):return json.loads((root/f'storm_{name}.json').read_text())
rooms,world,day=map(load,['rooms','walk','day'])
levels=json.loads((root.parents[1]/'.local/storm-levels.json').read_text())
houses=next(f for f in json.loads((root/'stormbloom.json').read_text())['features'] if f['id']=='buildings')['coordinates']
pts=world['points']
pop=day['cast']
def add(a,d,t):return a[0]+d[0]*t,a[1]+d[1]*t
def normal(d):return -d[1],d[0]
def pos(o,x,z):return add(add(o[1:3],o[3:5],x),normal(o[3:5]),z)
def rect(o):return Polygon([pos(o,x*o[5],z*o[6]) for x,z in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]])
def xyz(q,f):return [round(q[0],4),round(3.18*f+.104,4),round(q[1],4)]
def get(items,kind):return [o for o in items if o[0]==kind]
def angle(o,sign=1):
    d=normal(o[3:5])
    return round(math.atan2(d[0]*sign,d[1]*sign),5)
class Floor:
    def __init__(self,level,items,anchor):
        self.level=level
        self.solids=[hole]+[rect(o) for o in items]
        if not level:self.solids.append(leaf)
        self.space=home.buffer(-.51).difference(g.union_all(self.solids).buffer(.32,quad_segs=2))
        self.space=next((part for part in g.get_parts(self.space) if part.covers(Point(anchor))),Polygon())
        g.prepare(self.space)
        self.cache={}
    def near(self,p):
        return self.space.covers(Point(p))
    def straight(self,a,b):
        return math.dist(a,b)<1e-6 or self.space.covers(LineString([a,b]))
    def walk(self,a,b):
        if self.straight(a,b):return [a,b]
        if 'graph' not in self.cache:
            # Visibility edges inside this room only, with clearance around fixtures.
            vertices=list(dict.fromkeys(map(tuple,g.get_coordinates(self.space))))
            edges=np.array(np.triu_indices(len(vertices),1)).T
            valid=g.covers(self.space,g.linestrings(np.array(vertices)[edges]))
            graph=defaultdict(list)
            for i,j in edges[valid]:
                x,y=vertices[i],vertices[j]
                graph[x].append(y);graph[y].append(x)
            self.cache.update(graph=graph,v=vertices)
        graph=self.cache['graph']
        for p in [a,b]:
            if p in graph:continue
            for q in self.cache['v']:
                if self.straight(p,q):
                    graph[p].append(q);graph[q].append(p)
        queue=[(0,a)]
        prev={a:None};best={a:0}
        while queue:
            cost,p=heapq.heappop(queue)
            if cost>best[p]:continue
            if p==b:break
            for q in graph[p]:
                v=cost+math.dist(p,q)
                if v<best.get(q,math.inf):
                    prev[q]=p;best[q]=v;heapq.heappush(queue,(v,q))
        assert b in prev,(i,a,b)
        path=[b]
        while path[-1]!=a:path.append(prev[path[-1]])
        return path[::-1]
    def approach(self,o,target,choices):
        other=g.union_all([obj for obj in self.solids if not obj.equals(rect(o))])
        for x,z in choices:
            q=pos(o,x,z)
            if self.near(q) and LineString([q,target]).distance(other)>.245:return q

def fit(kind,w,h,items,level,obstruction):
    # Keep the original doors, stair landings and routes around partitions.
    for remove in [[],['chest'],['chest','books','hutch'],['chest','books','hutch','desk']]:
        keep=[o for o in items if o[0] not in remove]
        busy=g.union_all([obstruction]+[rect(o).buffer(.12) for o in keep])
        g.prepare(busy)
        for a,b in zip(home.exterior.coords,list(home.exterior.coords)[1:]):
            length=math.dist(a,b)
            d=((b[0]-a[0])/length,(b[1]-a[1])/length)
            for extra in [.34,.88,1.55,2.22,.5,1.25,1.9,2.65]:
                for fraction in [.5,.23,.77,.35,.65,.13,.87,.3,.7,.42,.58,.19,.81]:
                    p=add(add(a,d,fraction*length),normal(d),h*.5+extra)
                    o=[kind,*p,*d,w,h]
                    area=rect(o)
                    if not inner.covers(area) or busy.intersects(area):continue
                    floor=Floor(level,keep+[o],top if level else foot)
                    if not (floor.near(top) and floor.near(foot)):continue
                    if level==0 and not all(floor.near(p) for p in starts):continue
                    if not any(floor.near(pos(o,x,z)) for x,z in
                            ([(0,1.26),(0,-1.26),(1.6,.72),(-1.6,-.72)] if kind=='table' else [(0,1.51),(1.19,0),(-1.19,0)])):continue
                    items[:]=keep+[o]
                    return True
    return False
occupants=defaultdict(list)
meals=defaultdict(list)
for pid,p in enumerate(pop):
    occupants[p['home']].append(pid)
    for j,(t,path,act) in enumerate(p['day']):
        if act not in ('Breakfast','Supper','Lunch','Sleeping','Housework','Sorting','Off duty'):continue
        route=day['routes'][path]
        arrival=t+sum(math.dist(pts[a],pts[b]) for a,b in zip(route,route[1:]))/(p['speed']*6)
        end=p['day'][j+1][0] if j+1<len(p['day']) else p['day'][0][0]+1440
        meals[route[-1]].append((arrival,end,pid,j,act,t))
jobs=[{} for p in pop]
changes={}
stats=Counter()
for i,record in enumerate(rooms):
    home=Polygon([(x*.5,-y*.5) for x,y in houses[i][0]])
    inner=home.buffer(-.235)
    g.prepare(inner)
    _,x,z,nx,nz,_=world['entries'][i]
    vestibule=add((x,z),(nx,nz),-1.66)
    hinge=add((x,z),(nz,-nx),-.655)
    leaf=LineString([hinge,add(hinge,(nx,nz),-1.49)]).buffer(.094)
    starts=[tuple(pts[k]) for k in world['rooms'][i]]
    access=g.union_all([LineString([(x,z),vestibule,q]) for q in starts]).buffer(.43)
    x,z,u,v,run=record['stair']
    d=(u,v)
    a=(x,z);b=add(a,d,run)
    foot=add(a,d,-.57);top=add(b,d,.57)
    hole=rect(['stair',*add(a,d,run/2),u,v,run,1.16])
    landing=rect(['stair',*add(a,d,run/2),u,v,run+2.22,1.22])
    layers=record['items'][:levels[i]]
    before=json.dumps(layers)
    if not get(layers[0],'table'):
        if not fit('table',1.83,1.72,layers[0],0,g.union_all([landing,access,leaf])):
            if not fit('table',1.83,1.72,layers[-1],len(layers)-1,landing):print('no table',i)
    need=math.ceil(len(occupants[i])/2)
    while sum(len(get(q,'bed')) for q in layers[1:])<need:
        if not fit('bed',1.59,2.19,layers[1],1,landing):
            print('no bed',i);break
    if before!=json.dumps(layers):changes[i]=layers
    # Relocate inaccessible pieces in the narrow double-wing lot.
    for j,items in enumerate(layers):
        if home.buffer(-.51).geom_type!='MultiPolygon':break
        connected=Floor(j,items,top if j else foot).space
        for o in items.copy():
            if o[0] not in ('table','bed') or connected.distance(rect(o))<.73:continue
            items.remove(o)
            obstacle=landing if j else g.union_all([landing,access,leaf])
            if not fit(o[0],1.59 if j else 1.83,2.19 if j else 1.72,items,j,obstacle):
                items.append(o)
    if not all(Floor(0,layers[0],foot).near(q) for q in starts):
        # Use the closed-door approach when the hinge overlaps the landing.
        leaf=LineString([hinge,add(hinge,(nz,-nx),1.31)]).buffer(.094)
    if before!=json.dumps(layers):changes[i]=layers
    floors=[Floor(j,items,foot if not j else top) for j,items in enumerate(layers)]
    if not all(floors[0].near(q) for q in starts):print('bad start',i,[round(Point(q).distance(floors[0].space),3) for q in starts]);continue
    if not all(f.near(foot) and f.near(top) for f in floors):print('bad flight',i);continue
    beds=[];seats=[];desks=[]
    for k,items in enumerate(layers):
        for o in get(items,'bed'):
            for side in [-1,1]:
                target=pos(o,.365*side,0)
                approach=floors[k].approach(o,target,[(side*1.19,q) for q in [0,.45,-.38,.86]]+
                    [(q*side,1.51) for q in [.37,.0,.82,-.37,-.82]]+[(-side*1.19,q) for q in [0,.5]])
                if approach:beds.append((k,target,angle(o),approach))
        for o in get(items,'table'):
            for s in [-1,1]:
                target=pos(o,0,s*.62)
                approach=floors[k].approach(o,target,[(0,1.26*s),(.5,1.26*s),(-.5,1.26*s),(1.6,s*.72),(-1.6,s*.72),(1.6,s*1.1),(-1.6,s*1.1),(1.6,s*.37),(-1.6,s*.37)]+[(x,s*1.215) for x in [-.8,.8,-1,1]])
                if approach:seats.append((k,target,angle(o,-s),approach))
        for o in get(items,'desk'):
            target=pos(o,0,.32)
            approach=floors[k].approach(o,target,[(0,.96),(-.42,.96),(.42,.96),(-1.16,.51),(1.16,.51)])
            if approach:desks.append((k,target,angle(o,-1),approach))
    if len(beds)<len(occupants[i]):print('short beds',i,len(beds),len(occupants[i]))
    if not seats:print('no seats',i)
    stats['seats'+str(len(seats))]+=1
    assert len(beds)>=len(occupants[i]) and seats
    def trip(origin,spot):
        level,target,yaw,goal=spot
        route=[]
        p=origin
        for k in range(level):
            route.extend(xyz(q,k) for q in floors[k].walk(p,foot))
            route.extend([xyz(a,k),xyz(b,k+1)])
            p=top
        route.extend(xyz(q,level) for q in floors[level].walk(p,goal))
        return [xyz(target,level),yaw,route]
    booked=defaultdict(list)
    events=[(event,tuple(pts[node])) for node in world['rooms'][i] for event in meals[node]]
    events.sort(key=lambda item:(item[0][1],item[0][0]))
    for (arrive,end,pid,j,act,t),origin in events:
        asleep=act=='Sleeping'
        desk=act in ('Housework','Sorting','Off duty')
        if asleep:
            assert pop[pid]['home']==i
            slots=[beds[occupants[i].index(pid)]]
        else:
            slots=desks if desk else seats
        if desk and (end-arrive<30 or not slots):continue
        best=None
        for spot in slots:
            target,yaw,route=trip(origin,spot)
            duration=sum(math.dist(a,b) for a,b in zip(route,route[1:]))/pop[pid]['speed']
            duration+=1.7 if asleep else .78
            begin=arrive*6
            until=end*6-.1
            gaps=[(begin,until)]
            for u,v in booked[spot]:
                gaps=[(s,e) for l,r in gaps for s,e in [(l,min(u,r)),(max(l,v),r)] if e>s]
            for start,stop in gaps:
                # Reserve the round trip. Leave a small gap between sittings.
                available=stop-start-duration*2
                if available<3:continue
                stay=available if asleep else min(available,6*(35 if desk else 16))
                score=stay-.02*(start-begin)-.01*duration
                if best is None or score>best[0]:
                    best=score,spot,start,start+2*duration+stay,target,yaw,route
        if best is None:
            if not desk:print('miss',i,pid,act,round(end-arrive,2))
            continue
        _,spot,start,stop,target,yaw,route=best
        booked[spot].append((start,stop))
        kind='sleep' if asleep else ('desk' if desk else 'eat')
        jobs[pid][str(j)]=[kind,round(start-t*6,3),round(stop-t*6,3),target,yaw,route]
        stats[kind]+=1
print(stats,len(changes),'house plans adjusted')
assert stats['sleep']==len(pop)
(root/'storm_home.json').write_text(json.dumps(dict(jobs=jobs,changes=changes,levels=levels),separators=(',',':')))

