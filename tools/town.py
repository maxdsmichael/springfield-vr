"""The PC street plan. All horizontal coordinates here are Godot x and z in metres."""
import json
import random

XS = [-244, -166, -88, -22, 62, 136, 218, 304]
ZS = [-154, -68, 16.98, 95, 173, 253, 332]
GRADE = -0.34
# The east end of the practice room faces south on Walnut Street.
TAVERN = [2.2, GRADE, 75.4, -90]
STREET_ROOMS = ('flanders', 'milhouse', 'school', 'school-commons', 'kwik', 'plant', 'plant-office',
                'mansion', 'king-toots')
# Both underground spaces share number 744's existing lot and service connections.
PLACES = STREET_ROOMS + ('flanders-steps', 'flanders-shelter')
NAMES = {'home': '742 Evergreen Terrace', 'flanders': 'Flanders', 'milhouse': 'Milhouse',
         'school': 'Springfield Elementary', 'school-commons': 'School commons', 'kwik': 'Kwik-E-Mart', 'moes': "Moe's Tavern",
         'plant': 'Sector 7G', 'plant-office': 'Executive office', 'mansion': 'Burns Manor',
         'king-toots': "King Toot's Music Store"}
STREETS = ['Reservoir Drive', 'Westgate', 'Oak Avenue', 'Chestnut', 'Main Street', 'Industrial Way',
           'Foundry Road', 'Eastern Bypass']
AVENUES = ['Summit Drive', 'Mammon Avenue', 'Evergreen Terrace', 'Walnut Street', 'Power Avenue',
           'Depot Road', 'Riverfront Drive']


def turn_tavern(spec):
    """Rotate the room bounds and openings into the same frame as the town mesh.

    All four Classic rooms turn together. In plan (x, y) becomes (y, -x),
    so openings running along x now measure from the opposite end.
    """
    x, y = spec.get('offset', [0, 0])
    width, depth = spec['size']
    spec['offset'] = [y, -x - width]
    spec['size'] = [depth, width]
    walls = {'east': 'south', 'south': 'west', 'west': 'north', 'north': 'east'}
    for op in spec['openings']:
        if op['wall'] in ('south', 'north'):
            op['from'] = width - op['from'] - op['width']
        op['wall'] = walls[op['wall']]


def yard_variant(spec):
    """Use the yard spec's PC bounds and replace its backdrop with real streets."""
    opts = spec['town']
    omit = set(opts['omit'])
    removed = set()
    for group, key in ((spec, 'boxes'), (spec, 'plantings'), (spec['outdoors'], 'roofs')):
        if key in group:
            removed.update(p['name'] for p in group[key] if p['name'] in omit)
            group[key] = [p for p in group[key] if p['name'] not in omit]
    if removed != omit:
        raise ValueError(f"Unknown yard backdrop: {omit - removed}")
    for box in spec['boxes']:
        if box['name'] in opts.get('clip', {}):
            box['box'][0][0], box['box'][1][0] = opts['clip'][box['name']]
    spec['outdoors']['bounds'] = opts['ground']
    return spec


def block(column, row):
    return chr(65 + column) + str(1 + row)


def parcel(key, kind, x, z, w, d, h, side='south', special=False, entrance=None):
    cx, cz = x + w/2, z + d/2
    i = next(i for i, end in enumerate(XS[1:]) if end > cx)
    j = next(j for j, end in enumerate(ZS[1:]) if end > cz)
    south = side == 'south'
    edge = z+d if south else z
    road = ZS[j+1] if south else ZS[j]
    drain_x = x+.45
    curb = road + (-3.28 if south else 3.28)
    return dict(id=key, kind=kind, block=block(i, j), rect=[x, z, w, d], floor=GRADE,
                height=h, front=side, special=special, roof_area=round(w*d, 4),
                entry=entrance or [cx, GRADE, edge], outlet=[drain_x, GRADE, edge+(.25 if south else -.25)],
                grate=[drain_x, GRADE, curb], street=road, label=NAMES.get(key, ''))


# Keep the services, gutters and solid bounds on the same parcel when replacing
# a generated building. The civic lawn runs from the hall steps to Main Street.
LANDMARKS = {
    # The church has its own corner across Oak Avenue. The school's wing and its trees stand between
    # them, so you meet the two landmarks one at a time.
    'row-03': ('First Church of Springfield', 'church', -78.5, -10, 13, 15, 6.4),
    'B3-n2': ('Candy Most Dandy', 'shop', -143.85, 28.92, 11.14, 15, 6.4),
    'B3-n3': ('Scoops', 'shop', -123.32, 30.01, 13.18, 13, 6.4),
    'C3-n2': ('Records', 'office', -61.78, 30.26, 13.56, 12, 6.2),
    'C3-s2': ('Town Hall', 'office', -64, 44.5, 18, 11, 12.8),
    'C3-s3': ('Courthouse', 'office', -44.05, 70.68, 12, 14, 9.6),
    'E3-n2': ('Springfield Retirement Castle', 'apartment', 89.5, 32, 19, 14, 6.7),
    'E3-s2': ('Springfield Grocery', 'shop', 91.06, 74.4, 15.88, 9, 6.7),
    'row-15': ('Books', 'shop', -14, 74, 8, 11, 5),
    'row-17': ('Televisions', 'apartment', 31, 71, 19, 14, 11),
    'row-21': ('Tire yard', 'warehouse', 146, 134, 11, 22, 6),
    'F3-s2': ('Springfield State Prison', 'warehouse', 180.01, 66.55, 27.47, 15, 10),
}


# The church stands where this shop would.
CLEARED = {'C2-s1', 'row-16'}  # King Toot's replaces the old music shop.


def street_plan(root):
    rng = random.Random(742)
    home = parcel('home', 'home', -1.5, -7, 18.2, 12.48, 5.7, special=True, entrance=[6, 0, 6.48])
    home['grate'] = [5.52, GRADE, 13.68]
    lots = [home]
    for room in STREET_ROOMS:
        spec = json.loads((root/room/'spec.json').read_text(encoding='utf8'))
        x, y, floor = spec['offset']
        w, d = spec['size']
        assert abs(floor-GRADE) < .001
        side = 'north' if room == 'plant-office' else 'south'
        entrance = next(op for op in spec['openings'] if op['wall'] == 'south' and op.get('open'))
        assert entrance['open'] and entrance['width'] >= 1.8
        door = [x+entrance['from']+entrance['width']/2, floor, -y]
        lots.append(parcel(room, room, x, -y-d, w, d, spec['ceiling'], side, True, door))
    bar = json.loads((root/'moes'/'spec.json').read_text(encoding='utf8'))
    back = json.loads((root/'moes-men'/'spec.json').read_text(encoding='utf8'))
    depth, width = bar['size']
    x, _, z, _ = TAVERN
    rear = back['offset'][0]
    lots.append(parcel('moes', 'moes', x, z + rear, width, depth - rear, bar['ceiling'], special=True))
    reserved = {'B1', 'B2', 'D2', 'E2', 'D3', 'F4', 'C4', 'G5'}
    # Lanes front on the nearest cross street. The middle stays open for back gardens.
    for i, (west, east) in enumerate(zip(XS, XS[1:])):
        for j, (north, south) in enumerate(zip(ZS, ZS[1:])):
            name = block(i, j)
            if name in reserved:
                continue
            for side in ('north', 'south'):
                industrial = i >= 5 and j >= 2
                center = 2 <= i <= 4 and 2 <= j <= 3
                count = 2 if industrial else 4 if east-west >= 75 else 3
                pitch = (east-west-15) / count
                for k in range(count):
                    kind = 'warehouse' if industrial else rng.choice(
                        ['shop', 'apartment', 'office', 'shop'] if center else
                        ['house', 'apartment', 'house', 'house', 'house', 'shop'])
                    w = round(pitch*rng.uniform(.62,.87), 2)
                    if industrial:
                        w = round(pitch*.82, 2)
                    d = rng.randint(14, 21) if industrial else rng.randint(9, 15)
                    x = round(west+7.5+pitch*(k+.5)-w/2, 2)
                    distance = rng.uniform(9.7, 13.5)
                    z = round(north+distance if side == 'north' else south-distance-d, 2)
                    h = {'house':rng.choice([3.1, 3.4, 5.5]), 'warehouse':rng.randint(6, 10),
                         'office':rng.randint(4, 9)*3.1, 'shop':rng.choice([4.2, 6.7]),
                         'apartment':rng.randint(2, 5)*3.0}[kind]
                    lots.append(parcel(f'{name}-{side[0]}{k+1}',kind,x,z,w,d,round(h,1),side))
    # Hand-sized infill around the named stops, leaving a greenway from home to the square.
    for index, (kind, x, z, w, d, h, front) in enumerate((
        ('house',-155,-56,13,11,5,'north'),('house',-111,-55,11,12,3,'north'),
        ('house',-155,-6,10,11,3,'south'),('house',-111,-5,11,10,5.6,'south'),
        ('house',-12,-57,11,12,3,'north'),('house',4,-56,10,11,5.4,'north'),
        ('house',20,-57,14,12,3,'north'),('house',40,-56,11,12,3,'north'),
        ('house',21,-6,10,11,5,'south'),('house',47,-7,7,11,3,'south'),
        ('shop',72,-8,16,13,4,'south'),('shop',112,-8,14,13,5,'south'),
        ('apartment',73,-56,17,14,10,'north'),('office',95,-56,12,14,15,'north'),
        ('shop',113,-56,14,14,4,'north'),('shop',-14,74,8,11,5,'south'),
        ('shop',14,73,13,12,5,'south'),('apartment',31,71,19,14,11,'south'),
        ('shop',-13,28,10,11,4,'north'),('shop',18,28,13,11,4,'north'),
        ('apartment',35,28,15,14,6,'north'),('warehouse',146,134,11,22,6,'south'),
        ('warehouse',197,141,12,15,8,'south')
    )):
        lots.append(parcel('row-%02d'%index,kind,x,z,w,d,h,front))
    lots = [lot for lot in lots if lot['id'] not in CLEARED]
    for i, lot in enumerate(lots):
        key = lot['id']
        if key in LANDMARKS:
            label, *bounds = LANDMARKS[key]
            lots[i] = parcel(key, *bounds, side=lot['front'])
            lots[i]['label'] = label
    return dict(roads=dict(xs=XS, zs=ZS, floor=GRADE, streets=STREETS, avenues=AVENUES), lots=lots)
