"""Build Stormbloom's mixed-use registry after storm-home.py (Shapely 2.1).
Only the overlay is written. Residents, addresses, meal bookings and the base
walk graph keep their original IDs. All coordinates are in Godot metres.
"""
from pathlib import Path
from collections import defaultdict
import heapq, json, math
import shapely as g
from shapely import Point, LineString, Polygon

root=Path(__file__).resolve().parents[1]/'native'/'godot'
def read(n): return json.loads((root/f'storm_{n}.json').read_text())
w,r,d,h=map(read,['walk','rooms','day','home'])
P=w['points']
C=d['cast']
E=w['entries']
F=h['levels']
outlines=next(f['coordinates'] for f in json.loads((root/'stormbloom.json').read_text())['features'] if f['id']=='buildings')
families=defaultdict(list)
for pid,p in enumerate(C): families[p['home']].append(pid)

def add(a,v,s):return a[0]+s*v[0],a[1]+s*v[1]
def normal(v):return -v[1],v[0]
def point(a,v,x,z):return add(add(a,v,x),normal(v),z)
def rect(a,v,b,l):
    return Polygon([point(a,v,x*b,z*l) for x,z in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]])
def compact(a):return [round(n,5) for n in a]
def walk(space,a,b):
    # Visibility graph in one room, allowing a path around partitions.
    a,b=tuple(a),tuple(b)
    if not space.covers(Point(a)) or not space.covers(Point(b)):return
    if space.covers(LineString([a,b])):return [a,b]
    nodes=list(dict.fromkeys([b]+list(map(tuple,g.get_coordinates(space)))))
    dist={a:0}
    paths={a:[a]}
    todo=[(0,a)]
    while todo:
        cost,q=heapq.heappop(todo)
        if q==b:return paths[q]
        if cost>dist[q]:continue
        for pt in nodes:
            total=cost+math.dist(q,pt)
            if total>=dist.get(pt,math.inf):continue
            if space.covers(LineString([q,pt])):
                dist[pt]=total
                paths[pt]=paths[q]+[pt]
                heapq.heappush(todo,(total,pt))

def fit(i,inn=False):
    _,x,z,nx,nz,area=E[i]
    door=(x,z)
    normal_out=(nx,nz)
    entry=add(door,normal_out,-1.66)
    hinge=add(door,(nz,-nx),-.655)
    leaf=LineString([hinge,add(hinge,normal_out,-1.51)]).buffer(.11)
    shell=Polygon([(x*.5,-z*.5) for x,z in outlines[i][0]])
    layers=h['changes'].get(str(i),r[i]['items'])[:F[i]]
    x,z,u,v,run=r[i]['stair']
    stair=(u,v)
    start=(x,z)
    end=add(start,stair,run)
    top=add(end,stair,.57)
    foot=add(start,stair,-.57)
    hole=rect(add(start,stair,run/2),stair,run,1.16)
    landing=rect(add(start,stair,run/2),stair,run+2.3,1.35)
    def furniture(k):return [rect(o[1:3],o[3:5],*o[5:]) for o in layers[k]]
    fixtures=furniture(0)+[leaf,hole]
    # Protect all existing entry spokes, chair approaches, stair and bed trips.
    lanes=[LineString([door,entry,P[node]]) for node in w['rooms'][i]]
    used=[]
    for pid in families[i]:
        for kind,_,_,target,_,path in h['jobs'][pid].values():
            if kind=='sleep':used.append(target)
            pts=[(a,c) for a,b,c in path+[target] if b<1]
            if len(pts)>1:lanes.append(LineString(pts))
    if inn:
        spare=[o for o in layers[-1] if o[0]=='bed' and not any(y>3*(F[i]-1) and math.dist((a,c),o[1:3])<1 for a,y,c in used)]
        if not spare:return
    inner=shell.buffer(-.5)
    reserved=g.union_all(lanes).buffer(.43,quad_segs=2)
    busy=g.union_all(fixtures+[landing])
    free=inner.difference(busy.buffer(.33,quad_segs=2))
    zone=shell.buffer(-.24).difference(g.union_all([busy.buffer(.12),reserved]))
    g.prepare(zone)
    g.prepare(free)
    slots=[]
    for depth in [3.2,4.3,2.2,5.4,6.5,1.1,7.6,8.7,9.8]:
        for side in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6,7,-7]:
            a=point(door,(nz,-nx),side,-depth)
            if not zone.covers(Point(a)):continue
            for axis in [(nz,-nx),normal_out,(-nz,nx),(-nx,-nz)]:
                front=normal(axis)
                for width in [2.3,1.8,1.42]:
                    box=rect(a,axis,width,.78)
                    if not zone.covers(box):continue
                    worker=add(a,front,-.92)
                    buyer=add(a,front,1.)
                    if not all(free.covers(Point(q)) for q in [worker,buyer]):continue
                    if reserved.covers(Point(worker)):continue
                    score=width*5-math.dist(buyer,entry)+min(3,free.boundary.distance(Point(buyer)))
                    slots.append((score,a,axis,width,worker,buyer,box))
                    break
    for _,a,axis,width,worker,buyer,box in sorted(slots,reverse=True,key=lambda s:s[0]):
        space=inner.difference(g.union_all(fixtures+[box]).buffer(.43,quad_segs=2))
        g.prepare(space)
        if not space.covers(Point(entry)):continue
        approach=walk(space,entry,buyer)
        staff=walk(space,entry,worker)
        if not approach or not staff:continue
        # Keep behind-counter staff clear of the customer queue.
        if LineString(approach).distance(Point(worker))<.65:continue
        def xyz(path,k):return [compact((x,.104+3.18*k,z)) for x,z in path]
        guest=None
        if inn:
            path=walk(space,buyer,foot)
            if not path:continue
            route=xyz(path+[start],0)
            for k in range(1,F[i]):
                space_up=inner.difference(g.union_all(furniture(k)+[hole]).buffer(.32,quad_segs=2))
                route+=xyz([end],k)
                if k<F[i]-1:
                    path=walk(space_up,top,foot)
                    if not path:break
                    route+=xyz(path+[start],k)
                else:
                    bed=spare[0]
                    for side in [1,-1]:
                        origin=bed[1:3]
                        v=bed[3:5]
                        path=walk(space_up,top,add(origin,v,side*1.2))
                        if path:
                            guest=[xyz([add(origin,v,side*.365)],k)[0],math.atan2(-v[1],v[0]),route+xyz(path,k)]
                            break
            if not guest:continue
        # Stock racks fit against free wall sections, outside all walks.
        reserved_paths=[LineString(approach),LineString(staff)]
        if guest:reserved_paths.append(LineString([(x,z) for x,y,z in guest[2] if y<1]))
        shelves=[]
        available=zone.difference(g.union_all([box.buffer(.74),g.union_all(reserved_paths).buffer(.46)]))
        edges=list(shell.exterior.coords)
        for p,q in zip(edges,edges[1:]):
            length=math.dist(p,q)
            v=((q[0]-p[0])/length,(q[1]-p[1])/length)
            for j in range(4,int(length*4)-3):
                pt=point(p,v,j*.25,.62)
                rack=rect(pt,v,1.66,.67)
                if available.covers(rack) and walk(space.difference(rack.buffer(.34)),entry,worker):
                    shelves.append(compact([*pt,*v]))
                    available=available.difference(rack.buffer(.21))
                if len(shelves)==4:break
            if len(shelves)==4:break
        return dict(lot=i,counter=compact([*a,*axis,width]),racks=shelves,staff=list(map(compact,staff)),
                    approach=list(map(compact,approach)),guest=guest)

# Preserve the two freight stops. Other frontages are selected by distance
# to the market, quay or trades road, then by usable floor space.
types=[
 ('west','West Stores','Warehouse','Storekeeper',8,(-29,6),'Casks'),
 ('east','Coopers’ Stores','Warehouse','Storekeeper',248,(-54,0),'Casks'),
 ('inn','The Wayfarer','Inn','Innkeeper',None,(-39,-3),'Rooms'),
 ('tavern','The Gull & Anchor','Tavern','Publican',None,(8,-17),'Ale'),
 ('baker','Golden Sheaf','Bakery','Baker',None,(-13,-9),'Bread'),
 ('merchant','The Green Scales','General store','Merchant',None,(-8,-16),'Goods'),
 ('smith','Ember & Iron','Smithy','Smith',None,(-30,-29),'Tools'),
 ('cooper','Three Hoops','Cooperage','Cooper',None,(-44,7),'Barrels')]
sites=[]
taken=set()
graph=defaultdict(list)
def join(a,b):
    length=math.dist(P[a],P[b])
    graph[a].append((b,length))
    graph[b].append((a,length))
for a,b in w['edges']:join(a,b)
first=len(P)
for key,name,kind,role,fixed,near,item in types:
    def score(i):return math.dist(E[i][1:3],near)-min(E[i][-1],145)*.085
    options=[fixed] if fixed!=None else sorted((i for i in range(len(E)) if i not in taken and 84<E[i][-1]<200 and (key!='inn' or F[i]>=3)),key=score)
    for i in options:
        site=fit(i,key=='inn')
        if site and site['counter'][4]>=1.8 and len(site['racks'])>=2:break
    else:raise ValueError('No viable property for '+name)
    taken.add(i)
    site.update(key=key,name=name,kind=kind,role=role,item=item,staff_ids=[],visits=[])
    for path,field in [('staff','work'),('approach','customer')]:
        prev=next(k for k in graph[w['rooms'][i][0]] if math.dist(P[k[0]],site[path][0])<.001)[0]
        for q in site[path][1:]:
            P.append(q)
            join(prev,len(P)-1)
            prev=len(P)-1
        site[field]=prev
    sites.append(site)
    print(name,i,'racks',len(site['racks']),'area',E[i][-1])

cache={}
def route(a,b):
    if (a,b) in cache:return cache[a,b]
    todo=[(0,0,a)]
    best={a:0}
    prev={a:None}
    while todo:
        _,cost,q=heapq.heappop(todo)
        if q==b:break
        if cost>best[q]:continue
        for pt,length in graph[q]:
            total=cost+length
            if total<best.get(pt,math.inf):
                best[pt]=total
                prev[pt]=q
                heapq.heappush(todo,(total+math.dist(P[pt],P[b]),total,pt))
    path=[b]
    while path[-1]!=a:path.append(prev[path[-1]])
    cache[a,b]=path[::-1],best[b]
    cache[b,a]=path,best[b]
    return cache[a,b]

# Replace individual daytime appointments only. Keep the same event indices
# so relationships and household furniture reservations continue to work.
changes=[]
assigned=set()
def stop(event):return d['routes'][event[1]][-1]
def duration(p,a,b):return route(a,b)[1]/(6*p['speed'])
def candidate(pid):
    p=C[pid]
    return (pid not in assigned and p.get('work') and p['job']!='Courier' and
            families[p['home']].index(pid)<2 and p['home']!=7 and
            all(stop(e) not in w['rooms'][7] for e in p['day']))
def shift(pid,site,updates,title=None,bed=None):
    p=C[pid]
    day=p['day']
    stops=[stop(e) for e in day]
    events=[[t,act] for t,_,act in day]
    jobs=h['jobs'][pid]
    for j,(time,target,act) in updates.items():
        stops[j]=target
        events[j]=[time,act]
    delta=[]
    for j,(time,act) in enumerate(events):
        if j not in updates and (j-1)%len(day) not in updates:continue
        end=events[(j+1)%len(day)][0]+(1440 if j+1==len(day) else 0)
        path,dist=route(stops[j-1],stops[j])
        cost=dist/p['speed']
        if cost+2>6*(end-time):return False
        if str(j) in jobs and j not in updates and cost>jobs[str(j)][1]+.01:
            if (bed and j==0) or (title and act in ('Lunch','Supper')):time-=math.ceil((cost-jobs[str(j)][1])/6)+1
            else:return False
        if j in updates and str(j) in jobs and not (bed and j==len(day)-1):return False
        delta.append([j,time,path,act])
    for j,time,path,act in delta:
        if j and (time-events[j-1][0])*6<duration(p,stops[j-1],stops[j-2])*6+3:return False
        events[j][0]=time
    if bed:
        target,yaw,trip=site['guest']
        start=duration(p,stops[-2],stops[-1])*6+45
        bed=['sleep',start,(1440+delta[0][1]-events[-1][0])*6-1,target,yaw,trip]
    changes.append(dict(id=pid,events=delta,role=title,bed=bed or None,business=site['key']))
    assigned.add(pid)
    return True

def order(site,pid):
    p=C[pid]
    return math.dist(P[p['bed']],P[site['work']])-(100 if p['job']==site['role'] else 0)
for s in sites:
    for pid in sorted(filter(candidate,range(len(C))),key=lambda j:order(s,j)):
        p=C[pid]
        day=p['day']
        ends=next(j for j,e in enumerate(day) if e[2]=='Supper')
        if day[1][0]>520 or day[ends][0]<960:continue
        if duration(p,p['bed'],s['work'])>20:continue
        updates={k:(day[k][0],s['work'],'Working') for k in range(1,ends)}
        # Preserve the full round trip home and existing lunch reservation.
        lunch=next(k for k in updates if day[k][2]=='Lunch')
        if stop(day[lunch])!=p['bed']:continue
        del updates[lunch]
        if shift(pid,s,updates,s['role']):
            s['staff_ids'].append(pid)
            changed={k:t for k,t,_,_ in changes[-1]['events']}
            s.update(opens=math.ceil(day[1][0]+duration(p,p['bed'],s['work'])),closes=changed[ends],break_time=[changed[lunch],math.ceil(day[lunch+1][0]+duration(p,p['bed'],s['work']))])
            break
    assert s['staff_ids'],s['name']

# Redirect existing trading calls with a reserved service window. Walk time
# comes out of the appointment, never out of the next customer's time.
for s in sites:
    calls=[]
    for pid,p in enumerate(C):
        if not candidate(pid):continue
        for j,(t,_,act) in enumerate(p['day']):
            if act!='Trading' or t<s['opens'] or t+31>s['closes']:continue
            a=stop(p['day'][j-1])
            if t+31>s['break_time'][0] and t<s['break_time'][1]:continue
            if math.dist(P[a],P[s['customer']])<82:calls.append((t,pid,j,a))
    last=-1
    for t,pid,j,a in sorted(calls):
        if pid in assigned or t<last+12:continue
        travel=duration(C[pid],a,s['customer'])
        if travel>15:continue
        if shift(pid,s,{j:(t,s['customer'],'Trading')}):
            s['visits'].append([pid,j,t+travel,t+31])
            last=t+31
    assert len(s['visits'])>=2,s['name']

for s in sites:
    if s['key'] not in ('inn','tavern'):continue
    # Use the existing evening visiting interval for a second shift and patrons.
    for n in range(5 if s['key']=='inn' else 4):
        for pid in sorted(filter(candidate,range(len(C))),key=lambda j:order(s,j)):
            p=C[pid]
            if len(p['day'])<4 or p['day'][-3][2]!='Visiting':continue
            j=len(p['day'])-3
            target=s['work'] if n==0 else s['customer']
            travel=duration(p,p['bed'],target)
            if travel>21:continue
            t=1163 if n==0 else 1183+(n-1)*31
            if t<p['day'][j][0]:continue
            depart=1315 if n==0 else t+29
            stay=n==4 and s['key']=='inn'
            updates={j:(t,target,'Working' if not n else 'Visiting'),
                     j+1:(depart,target if stay else p['bed'],'Checking in' if stay else 'Returning')}
            if stay:updates[j+2]=(1350,target,'Sleeping')
            if shift(pid,s,updates,'Inn attendant' if not n and s['key']=='inn' else 'Barkeep' if not n else None,stay):
                if n==0:
                    s['staff_ids'].append(pid)
                    s['evening']=[math.ceil(t+travel),depart]
                else:s['visits'].append([pid,j,t+travel,depart])
                if stay:s['lodger']=pid
                break
        else:raise ValueError((s['name'],'evening',n))

for s in sites:print(s['name'],s['staff_ids'],len(s['visits']),s.get('lodger'))
# Check cyclic continuity, room assignment and travel time before writing.
assert len(taken)==8 and len(assigned)==len(changes)
assert sum(c["bed"] is not None for c in changes)==1
for c in changes:
    p=C[c['id']]
    assert c['bed'] is None or c['bed'][0]=='sleep'
    events=[[t,d['routes'][path]] for t,path,_ in p['day']]
    for j,t,path,_ in c['events']:events[j]=[t,path]
    for j,(t,path) in enumerate(events):
        assert path[0]==events[j-1][1][-1],(c['id'],j)
        end=events[(j+1)%len(events)][0]+(1440 if j==len(events)-1 else 0)
        assert sum(math.dist(P[a],P[b]) for a,b in zip(path,path[1:]))<(end-t)*6*p['speed'],(c['id'],j)
result=dict(base=first,points=P[first:],businesses=sites,changes=changes)
(root/'storm_businesses.json').write_text(json.dumps(result,separators=(',',':')))

