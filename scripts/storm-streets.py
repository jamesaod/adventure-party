"""Build connected Stormbloom paving from the Watabou plan. Requires Shapely 2.1."""
import json
from pathlib import Path

import shapely as geo
from shapely import LineString, Polygon, Point

root = Path(__file__).resolve().parents[1] / 'native' / 'godot'
data = {f['id']: f for f in json.loads((root/'stormbloom.json').read_text())['features']}


def scaled(coords):
    return [(x*.5, -z*.5) for x, z in coords]


def sealed(shape, radius):
    # Fillet the inside of every turn and the space between converging streets.
    return shape.buffer(radius, quad_segs=8).buffer(-radius, quad_segs=8)


def packed(coords):
    return [round(v, 5) for pair in coords for v in pair]


def triangles(shape):
    tris = geo.constrained_delaunay_triangles(shape)
    assert abs(sum(t.area for t in tris.geoms)-shape.area) < .001
    return [packed(list(t.exterior.coords)[:3]) for t in tris.geoms]


def borders(shape):
    return [packed(line.coords) for line in geo.get_parts(shape.boundary)]


homes = [Polygon(scaled(p[0])) for p in data['buildings']['coordinates']]
blocks = geo.union_all(homes)
city = Polygon(scaled(data['walls']['geometries'][0]['coordinates'][0]))
sea = Polygon(scaled(data['water']['coordinates'][0][0]))
market = Polygon(scaled(data['squares']['coordinates'][0][0]))
routes = [(LineString(scaled(r['coordinates'])), r['width']*.25*.79)
          for r in data['roads']['geometries']]
road = sealed(geo.union_all([line.buffer(w, cap_style='flat') for line, w in routes]), 1.12)
# Leave rural stretches as tracks with grassy shoulders. Continue the curbs past gates.
urban = city.buffer(9)
# Pull the kerb in at tight bends without sacrificing the central passage.
spine = geo.union_all([line.buffer(1.02, cap_style='flat') for line, _ in routes])
pinches = blocks.buffer(.71).difference(spine)
road = sealed(road.difference(pinches), .45).intersection(road).simplify(.003).union(spine)
assert spine.difference(road).area < .001
lots = json.loads((root/'storm_lots.json').read_text())
keep = Polygon(scaled(data['walls']['geometries'][1]['coordinates'][0]))
walls = geo.union_all([LineString(pair) for pair in lots['walls']])
# Bridge the two market entrances just inside the square. Continue the other
# unfinished approach through the castle gate into its courtyard.
north = routes[4][0].coords[0]
south = routes[0][0].coords[0]
a = routes[4][0].coords[1]
b = routes[0][0].coords[1]
def forward(p, previous, length):
    d = Point(p).distance(Point(previous))
    return tuple(x + length*(x-y)/d for x,y in zip(p,previous))


gate = routes[3][0].coords[-1]
# Continue through the gate and around the inner keep, clear of the battlements.
circuit = keep.buffer(-4.1,join_style='mitre').exterior
court = circuit.interpolate(circuit.project(Point(gate))).coords[0]
links = [LineString([north, forward(north,a,3), forward(south,b,3), south]),
         LineString([gate, court]), LineString(circuit.coords)]
assert keep.contains(Point(court))
road = sealed(geo.union_all([road] +
                             [line.buffer(1.47) for line in links]), .85)
interior = city.union(keep)
# Reserve root beds before computing alley widths. Trees outside town need soil too.
trees = [[7,12],[7.5,-10],[-6,11]] + lots['trees']
trees = [p for p in trees if Point(p).distance(blocks)>2.7 and
         Point(p).distance(road)>1.85 and Point(p).distance(walls)>2.1 and
         Point(p).distance(sea)>1.8]
beds = geo.union_all([Point(p).buffer(1.08,quad_segs=6) for p in trees])

# Derive centre lines between blocks. Peel off unconnected branches before
# creating any pavement, so a gap between houses can't become a sunken cul-de-sac.
def through_lanes():
    obstacles = geo.union_all([blocks,walls.buffer(1.05),beds])
    free = interior.buffer(-1.45).difference(obstacles.buffer(1.30))
    cells = geo.voronoi_polygons(geo.segmentize(free.boundary,1.25),only_edges=True)
    geo.prepare(free)
    reserved = market.union(keep)
    geo.prepare(reserved)
    graph = {}
    nodes = set()
    for line in geo.get_parts(cells):
        if line.length<.000001 or not free.contains(line) or line.intersects(reserved):
            continue
        x,y = [tuple(round(c,5) for c in v) for v in line.coords]
        if x==y:
            continue
        graph.setdefault(x,set()).add(y)
        graph.setdefault(y,set()).add(x)
    ends = road.buffer(-.09)
    geo.prepare(ends)
    fixed = {p for p in graph if ends.contains(Point(p))}
    queue = list(fixed)
    while queue:
        v = queue.pop()
        if v not in nodes:
            nodes.add(v)
            queue.extend(graph[v]-nodes)
    leaves = [p for p in nodes-fixed if len(graph[p])==1]
    while leaves:
        v = leaves.pop()
        nodes.discard(v)
        for u in graph[v]:
            graph[u].discard(v)
            if len(graph[u])==1 and u not in fixed:
                leaves.append(u)
    lines = [LineString([p,q]) for p in sorted(nodes) for q in sorted(graph[p]) if p<q]
    # Smooth sampling zigzags while pinning both ends of every junction.
    smoothed = []
    for line in geo.get_parts(geo.line_merge(geo.MultiLineString(lines))):
        coords = list(line.coords)
        for _ in range(3):
            coords = [coords[0]] + [tuple((a+2*b+c)/4 for a,b,c in zip(*coords[j-1:j+2]))
                                    for j in range(1,len(coords)-1)] + [coords[-1]]
        candidate = LineString(coords).simplify(.22)
        if candidate.distance(obstacles)<1.14:
            candidate = line.simplify(.14)
        assert candidate.distance(obstacles)>1.05
        smoothed.append(candidate)
    net = geo.MultiLineString(smoothed)
    print('Through lanes including street overlaps',round(net.length),'m')
    return net, obstacles


lanes, obstacles = through_lanes()
extensions = lanes.buffer(1.25,quad_segs=4).difference(obstacles.buffer(.71))
road = sealed(road.union(extensions),.57).simplify(.016)
# Remove skinny traffic islands without touching planted beds or buildings.
road = Polygon(road.exterior,[loop for loop in road.interiors
                             if Polygon(loop).area>45 or Polygon(loop).intersects(obstacles)])
road = road.difference(blocks.buffer(.705).difference(spine))
assert lanes.difference(road).length < .001
assert road.geom_type=='Polygon', 'Disconnected road'
assert road.buffer(-.31).geom_type=='Polygon', 'Pinched road'
assert road.intersection(blocks).area < .0001
assert road.intersection(beds).area < .0001
assert road.intersection(walls.buffer(1.04)).area < .0001
print('Connected lane coverage',round(extensions.area),'m2, trees',len(trees))
# A uniform pavement datum covers courtyards, narrow alleys and every leftover
# parcel. Only a connected carriageway can be below the surrounding walk.
band = road.buffer(1.05).intersection(urban)
ground = geo.union_all([interior,band,blocks.buffer(.84,join_style='mitre',mitre_limit=2)]).difference(sea)
footway = ground.difference(blocks).difference(road).difference(beds)
assert interior.difference(geo.union_all([footway,road,blocks,beds])).area < .001
# The kerb and gutter are cut from the same road edge, including at T junctions.
edge = road.boundary.intersection(urban).difference(blocks)
kerb = road.buffer(.16).difference(road).intersection(footway).intersection(urban)
drain = road.difference(road.buffer(-.13)).intersection(urban)
# Check against the actual footprints and carriageway, including all door thresholds.
assert footway.intersection(road).area < .0001
assert footway.intersection(blocks).area < .0001
assert edge.difference(footway.buffer(.002)).length < .01
assignments = json.loads((root/'storm_lots.json').read_text())['assignments']
missed = []
for i, (home, (side, t)) in enumerate(zip(homes, assignments, strict=True)):
    a, b = list(home.exterior.coords)[side:side+2]
    door = LineString([a,b]).interpolate(t, normalized=True)
    if footway.distance(door) > .005:
        missed.append(i)
print('Doorsteps off pavement:', missed)
assert not missed
print('Narrowest kerb-to-wall distance', round(edge.distance(blocks), 3), 'm')
result = dict(trees=trees, links=[list(line.coords) for line in links+list(geo.get_parts(lanes))], paving=triangles(footway), borders=borders(footway), curb=triangles(kerb),
              gutter=triangles(drain), center=triangles(road),
              edges=borders(kerb))
print('Walkway area', round(footway.area), 'm2, street edging', round(edge.length), 'm')
(root/'storm_streets.json').write_text(json.dumps(result, separators=(',', ':')))


