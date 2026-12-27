"""Compile recurring daily journeys against the Stormbloom pedestrian network.
Times are minutes since midnight. One simulation minute = 6 real seconds.
"""
from pathlib import Path
import heapq,json,math,random
from collections import Counter,defaultdict
root=Path(__file__).resolve().parents[1]/'native'/'godot'
net=json.loads((root/'storm_walk.json').read_text())
points=net['points']
rooms=net['rooms']
doors=net['entries']
rand=random.Random(771209)
graph=defaultdict(list)
def dist(a,b):return math.dist(points[a],points[b])
for a,b in net['edges']:
    d=dist(a,b)
    graph[a].append((b,d))
    graph[b].append((a,d))
paths=[]
cache={}
def route(a,b):
    if (a,b) not in cache:
        if (b,a) in cache:
            path=paths[cache[b,a]][::-1]
        else:
            prev={a:None}
            best={a:0}
            queue=[(0,0,a)]
            while queue:
                _,cost,i=heapq.heappop(queue)
                if i==b:break
                if cost>best[i]:continue
                for k,w in graph[i]:
                    g=cost+w
                    if g<best.get(k,math.inf):
                        best[k]=g;prev[k]=i
                        heapq.heappush(queue,(g+dist(k,b),g,k))
            path=[b]
            while path[-1]!=a:path.append(prev[path[-1]])
            path.reverse()
        cache[a,b]=len(paths)
        paths.append(path)
    return cache[a,b]
def duration(i,speed):
    p=paths[i]
    return sum(dist(a,b) for a,b in zip(p,p[1:]))/(6*speed)

# A resident has one bed and a fixed workbench or shop. Reserve space for guests.
population=[]
for home,places in enumerate(rooms):
    area=doors[home][-1]
    n=min(max(1,len(places)-1),1+int(area>65)+int(area>115)+int(rand.random()<.47))
    for slot in range(n):
        population.append(dict(home=home,bed=places[slot],size=n,speed=round(rand.uniform(1.12,1.49),3)))
rand.shuffle(population)
beds={p['bed'] for p in population}
guests=[k for r in rooms for k in r if k not in beds]
visits=guests.copy()
rand.shuffle(guests)
# Keep unusual occupations local to their place of work.
def assign(target):
    pool=sorted((p for p in population if 'job' not in p),key=lambda p:dist(p['bed'],target))
    return rand.choice(pool[:95])
def plan(person,job,events):
    assert 'job' not in person
    person['job']=job
    person['day']=[]
    # Cyclic, including the previous night's last stop. Never cut a walk short.
    src=events[-1][1]
    for minute,dst,activity in events:
        path=route(src,dst)
        person['day'].append([round(minute,3),path,activity])
        src=dst
    for i,(minute,path,act) in enumerate(person['day']):
        finish=minute+duration(path,person['speed'])
        end=events[i+1][0] if i+1<len(events) else events[0][0]+1440
        assert finish<end,(person,finish,end)
def home_at(p,t,act):return (t,p['bed'],act)
def evening(p):return [home_at(p,rand.randrange(1240,1340),'Sleeping')]
buyers=[]
for stall,job in zip(net['stalls'],['Orchard seller','Greengrocer','Baker','Fishmonger','Produce merchant','Bread seller']):
    counter=stall[3]
    p=assign(counter)
    plan(p,job,[home_at(p,305,'Breakfast'),(364+rand.randrange(24),counter,'Selling'),
                home_at(p,1055+rand.randrange(25),'Supper')]+evening(p))
    buyers.extend(stall[4:])
for i,dock in enumerate(net['docks']):
    for j,dst in enumerate(dock):
        p=assign(dst)
        job,act=('Fisher','Fishing') if j>=2 else ('Stevedore','Unloading')
        t=660+j*27+i*3
        plan(p,job,[home_at(p,261,'Breakfast'),(304+rand.randrange(55),dst,act),
                    home_at(p,t,'Lunch'),(t+64,dst,act),home_at(p,958+rand.randrange(76),'Supper')]+evening(p))

# Watches alternate twelve-hour shifts. Patrol by district, including the quays.
posts=net['square'][:]
districts=sorted(range(len(doors)),key=lambda i:math.atan2(doors[i][2],doors[i][1]+88))
for i in range(0,528,44):
    posts.append(net['posts'][districts[i+13]])
for i,post in enumerate(posts):
    close=sorted(net['posts'],key=lambda a:dist(a,post))
    loop=[post,close[4],close[12],close[8]]
    for night in [False,True]:
        p=assign(post)
        shift=1080 if night else 360
        events=[]
        minute=rand.randrange(1,19)
        a=p['bed']
        k=0
        while minute<665:
            b=loop[k%4]
            travel=duration(route(a,b),p['speed'])
            if minute+travel+duration(route(b,p['bed']),p['speed'])>=711:break
            events.append(((shift+minute)%1440,b,'Patrolling'))
            minute+=math.ceil(travel)+rand.randrange(3,13)
            a=b;k+=1
        events.extend([home_at(p,(shift+720)%1440,'Off duty'),home_at(p,(shift+835)%1440,'Sleeping'),
                       home_at(p,(shift+1380)%1440,'Breakfast')])
        plan(p,'Watch captain' if i%7==0 else 'Watch',sorted(events))

# Shopping slots are arrival times, so a longer walk starts earlier.
# One counter serves two customers at a time. Each booking belongs to a specific customer.

for idx,dst in enumerate(buyers):
    for k in range(17):
        p=assign(dst)

        t=441+idx*2+k*34
        leave=t-duration(route(p['bed'],dst),p['speed'])
        calls=[home_at(p,335,'Breakfast'),home_at(p,385,'Housework'),(leave,dst,'Buying')]
        if idx<10 and (idx//2+k)%3!=0:
            meeting=net['meetings'][idx//2][idx%2]
            when=t-2*(idx%2)+24
            calls.extend([(when-duration(route(dst,meeting),p['speed']),meeting,'Chatting'),
                          home_at(p,when+22,'Housework')])
        else:calls.append(home_at(p,t+rand.randrange(14,27),'Housework'))
        plan(p,rand.choice(['Tailor','Weaver','Potter','Housekeeper','Cook']),
             calls+[home_at(p,1110,'Supper')]+evening(p))

# Shops occupy spare standing spaces. Lunch at home cannot displace another worker.
# Reserve the remaining spaces for trade calls and delivery rounds.
workers=[p for p in population if 'job' not in p]
workers.sort(key=lambda p:points[p['bed']][0])
groups=[]
for i in range(0,len(workers),86):
    strip=sorted(workers[i:i+86],key=lambda p:points[p['bed']][1])
    groups.extend(strip[j:j+16] for j in range(0,len(strip),16))
for group in groups:
    for idx,p in enumerate(group):

        work=min(guests,key=lambda k:abs(dist(p['bed'],k)-65))
        if duration(route(p['bed'],work),p['speed'])>41:work=p['bed']
        else:guests.remove(work)
        p['work']=work
# Clients use the free floor space in a nearby shop for a fixed appointment.
bookings=defaultdict(list)
def appointment(p,t,end,radius):
    choices=sorted(guests,key=lambda k:abs(dist(p['work'],k)-radius))
    for k in choices[:24]:
        if any(t<b and end>a for a,b in bookings[k]):continue
        if duration(route(p['work'],k),p['speed'])>end-t-4:continue
        bookings[k].append((t,end))
        return k
for group in groups:
    for idx,p in enumerate(group):
        work=p['work']
        job=rand.choice(['Cooper','Tailor','Smith','Carpenter','Weaver','Potter','Tanner','Chandler','Scribe','Mason','Brewer','Baker'])
        start=rand.randrange(380,525)
        lunch=rand.randrange(674,775)
        done=rand.randrange(960,1080)
        events=[home_at(p,start-51,'Breakfast'),(start,work,'Working')]
        if idx==0 and len(group)>8:
            job='Courier'
            for j in range(6):
                t=rand.randrange(568,586)+64*j
                stop=appointment(p,t,t+25,rand.randrange(45,111))
                if stop is not None:
                    events.append((t,stop,'Delivering'))
                    events.append((t+25,work,'Sorting'))
        elif idx%3==1 and duration(route(work,p['bed']),p['speed'])<53:
            events.extend([home_at(p,lunch,'Lunch'),(lunch+72,work,'Working')])
        else:events.append((lunch,work,'Lunch'));events.append((lunch+42,work,'Working'))
        if job!='Courier':
            for t in [rand.randrange(max(start+45,512),min(627,lunch-60)),rand.randrange(max(lunch+116,820),902)]:
                stop=appointment(p,t,t+31,rand.randrange(44,115))
                if stop is not None:
                    events.extend([(t,stop,'Trading'),(t+31,work,'Working')])
        events.sort()
        events.append(home_at(p,done,'Supper'))
        if visits and idx%3==2:
            guest=min(visits,key=lambda k:abs(dist(k,p['bed'])-75))
            if duration(route(p['bed'],guest),p['speed'])>55:guest=p['bed']
            else:visits.remove(guest)
            events.extend([(1130+rand.randrange(32),guest,'Visiting'),home_at(p,1230,'Returning')])
        plan(p,job,events+[home_at(p,1350,'Sleeping')])
print(len(population),'residents',len(paths),'paths',sum(len(p['day']) for p in population),'stops')
print(Counter(p['job'] for p in population))
(root/'storm_day.json').write_text(json.dumps(dict(cast=population,routes=paths),separators=(',',':')))

