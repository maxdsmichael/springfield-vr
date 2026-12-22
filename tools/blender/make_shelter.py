"""Original CC0 fittings and provisions for the garden shelter.

Run blender -b --python tools/blender/make_shelter.py
"""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import add_box, lathe
from make_school import INK, PAPER, YELLOW, CORAL, ORANGE, TEAL, grown, lettered, paint, oval, rect, rounded, save, stroke, tube
from make_school_art import flat, moved


def peace():
    # Cut all the colours into one surface. The bird's feathers stay sharp
    # at arm's length without putting stickers on top of one another.
    sky = '#8DBDBE'
    layers = [(rounded(-.48, 0, .48, .82, .022), '#6E4726'), (rect(-.456, .024, .456, .796), '#C98F5A'),
              (rect(-.438, .042, .438, .778), PAPER), (rect(-.39, .091, .39, .73), sky),
              (oval(-.09, .48, .202, n=36), '#F2D27E')]
    tail = [(-.06, .39), (-.29, .29), (-.23, .44), (-.33, .52), (-.06, .46)]
    wing = [(-.10, .405), (-.24, .665), (-.16, .628), (-.11, .636), (-.035, .57), (.075, .445)]
    body = [(-.124, .439), (-.059, .486), (.072, .473), (.125, .535), (.16, .548),
            (.202, .537), (.225, .506), (.212, .455), (.166, .382), (.09, .345), (.004, .342), (-.071, .369)]
    front = [(-.03, .376), (-.124, .43), (-.3, .643), (-.20, .61), (-.112, .562),
             (-.075, .568), (.052, .467), (.079, .413)]
    for outline, tint in ((tail, PAPER), (wing, '#DDD3B8'), (body, PAPER), (front, PAPER)):
        layers += [(grown(outline, .006), INK), (outline, tint)]
    layers += [(stroke([(-.154, .548), (-.099, .502), (-.066, .49)], .008), '#B8AE94'),
               (oval(.174, .51, .011, n=12), INK), ([(.217, .513), (.261, .489), (.215, .476)], ORANGE),
               (stroke([(.226, .406), (.268, .496), (.31, .574)], .009), '#33504B')]
    for x, z, side in ((.235, .425, 1), (.25, .46, -1), (.27, .498, 1), (.289, .535, -1), (.302, .56, 1)):
        layers += moved([(oval(0, .029, .014, .034, n=10), '#477C44')], x, z, -side * .97)
    layers += lettered('PEACE', 0, .152, .108, '#33504B')
    flat('shelter_peace', layers, .036, '#6E4726')


def sign():
    layers = [(rounded(-.5, 0, .5, .194, .036), INK), (rounded(-.492, .008, .492, .186, .03), PAPER),
              (rounded(-.482, .018, .482, .176, .024), TEAL)]
    for x in (-.46, .46):
        layers.append((oval(x, .097, .009, n=10), INK))
    layers += [([(-.435, .156), (-.343, .131), (-.324, .101), (-.356, .062), (-.426, .096),
                 (-.384, .099)], YELLOW), (oval(-.34, .092, .038), CORAL), (oval(-.329, .081, .02), PAPER)]
    flat('shelter_sign', layers + lettered('SHELTER-INI', .071, .06, .078, PAPER), .013, INK)


def brickwork(name, width):
    # Running bond. A few sun-faded bricks break up the long courses.
    layers = [(rect(0, 0, width, 2.52), '#6E4726')]
    for row in range(14):
        z = row * .18
        x = -.216 if row % 2 else 0
        while x < width:
            right = min(x + .432, width)
            if right - max(0, x) > .015:
                colour = '#D08A66' if (int(x * 6) + 3 * row) % 7 == 1 else '#BC6A48'
                layers.append((rect(max(x, 0) + .006, z + .006, right - .006, z + .174), colour))
            x += .432
    flat(name, layers, .012, '#6E4726')


def vent():
    bm = bmesh.new()
    # The dark band under the cap is open between the concentric louvres.
    profile = [(0, 0), (.175, 0), (.175, .048), (.116, .048), (.116, .093), (.10, .093),
               (.10, .61), (.125, .61), (.125, .64), (.09, .64), (.09, .79), (.191, .79),
               (.191, .824), (.083, .89), (0, .9)]
    lathe(bm, profile, Vector(), 20, [1, 1, 0, 1, 1, 0, 1, 0, 1, 2, 1, 3, 3, 3])
    for z in (.658, .703, .748):
        lathe(bm, [(0, z), (.14, z), (.098, z + .025), (0, z + .025)], Vector(), 20, [1, 0, 1])
    for i in range(6):
        a = i * math.pi / 3
        lathe(bm, [(0, .048), (.013, .048), (.013, .061), (0, .061)],
              Vector((.148 * math.cos(a), .148 * math.sin(a), 0)), 6, 1)
    save('shelter_vent', bm, ['#96A4BC', '#475372', '#2D2940', '#C95347'])


def tin(kind, colour):
    bm = bmesh.new()
    # Rolled rims, a recessed lid and a wire ring lying on it.
    profile = [(0, 0), (.045, 0), (.045, .006), (.043, .006), (.043, .019), (.043, .026),
               (.043, .088), (.043, .095), (.043, .111), (.045, .111), (.045, .118),
               (.041, .118), (.041, .114), (.036, .114), (.034, .113), (0, .113)]
    lathe(bm, profile, Vector(), 24, [0, 0, 0, 1, 2, 1, 2, 1, 0, 0, 0, 3, 0, 3, 0])
    tube(bm, [(-.008, .001, .114), (-.009, .02, .116), (.009, .02, .116),
              (.008, .001, .114), (-.008, .001, .114)], .0017, 3, .006, sides=6)
    # A small cream oval on the front, curved around the can.
    layers = [(oval(0, .057, .047, .025), 2)] + lettered(kind.upper(), 0, .05, .014, 3)
    paint(bm, layers, lambda u, z: (.0434 * math.sin(u / .043), -.0434 * math.cos(u / .043), z),
          [(i * .006, z) for i in range(-7, 8) for z in (.045, .069)])
    save('shelter_' + kind, bm, ['#BFC7CF', colour, '#FFEBAA', '#413343'])


def bench():
    bm = bmesh.new()
    for x in (-1.12, 0, 1.12):
        tube(bm, [(x, -.21, .39), (x, -.21, .023), (x, .21, .023), (x, .21, .84)],
             .023, 0, bend=.08, sides=10)
        tube(bm, [(x, -.21, .376), (x, .21, .376)], .019, 0, sides=10)
    for i in range(4):
        y = -.263 + .11 * i
        add_box(bm, (-1.28, y, .39), (1.28, y + .106, .441), 1 + i % 2)
    for z in (.53, .70):
        add_box(bm, (-1.28, .15, z), (1.28, .193, z + .146), 1)
        for x in (-1.12, 0, 1.12):
            tube(bm, [(x, .146, z + .073), (x, .15, z + .073)], .014, 0, sides=8)
    save('shelter_bench', bm, ['#435663', '#C68547', '#D79A5E'])


def cooler():
    # The deep shelf takes a whole cup. Each push pad sits directly over its outlet.
    from make_town_props import SIDEWAYS, panel, part
    bm = bmesh.new()
    shell, sea, ink, blue, red, white, glass = range(7)
    part(bm, add_box, (-.173, -.165, 0), (.173, .17, .053), ink, soft=.009)
    profile = [(-.19, .045), (.20, .045), (.20, 1.069), (-.157, 1.069),
               (-.157, .949), (-.029, .949), (-.029, .681), (-.19, .681)]
    part(bm, panel, profile, -.19, .19, shell, soft=.012, along=(0, 1, 0), place=SIDEWAYS)
    part(bm, add_box, (-.148, -.196, .091), (.148, -.185, .624), sea, soft=.005)
    for z in (.127, .153, .179):
        add_box(bm, (-.107, -.198, z), (.107, -.193, z + .008), ink)
    part(bm, add_box, (-.179, -.20, .679), (.179, -.032, .700), ink, soft=.005)
    for x, colour in [(-.088, blue), (.088, red)]:
        part(bm, add_box, (x - .062, -.164, .958), (x + .062, -.15, 1.06), ink,
             soft=.008, along=(0, 1, 0))
        part(bm, add_box, (x - .049, -.195, .971), (x + .049, -.162, 1.047), colour, soft=.008)
        lathe(bm, [(0, .899), (.014, .899), (.014, .933), (.024, .938), (.024, .954),
                   (0, .954)], Vector((x, -.134, 0)), 16, [ink, white, white, sea, sea])
    # Leave room for the bottle's neck and its convex collision shape inside the collar.
    lathe(bm, [(0, 1.06), (.121, 1.06), (.121, 1.076), (.101, 1.082), (.089, 1.103),
               (.080, 1.103), (.069, 1.09), (0, 1.09)], Vector(), 24, [ink, ink, sea, sea, ink, sea, ink])
    lathe(bm, [(0, 1.09), (.055, 1.09), (.055, 1.109), (.102, 1.128), (.143, 1.166),
               (.143, 1.208), (.151, 1.215), (.151, 1.233), (.143, 1.24), (.143, 1.379),
               (.151, 1.386), (.151, 1.404), (.143, 1.411), (.143, 1.472), (.124, 1.497),
               (.10, 1.50), (0, 1.50)], Vector(), 32, glass)
    save('shelter_cooler', bm, ['#F4E9CF', '#75ACB6', '#344558', '#328DE5', '#DE493F', PAPER, '#6EB7E6'])
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.033, 0), (.036, .009), (.038, .03), (.039, .036), (.043, .095),
               (.045, .098), (.045, .103), (.04, .103), (.04, .099), (.033, .009), (0, .009)],
          Vector(), 24, [0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 0])
    save('shelter_cup', bm, [PAPER, TEAL])


def comet():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1)
    pits = [Vector(p).normalized() for p in [(.1, -.9, .66), (-.9, -.6, .15), (.91, -.6, 0), (.32, .81, .7)]]
    for v in bm.verts:
        p = v.co
        pit = max(p.dot(c) for c in pits)
        scale = 1 + .045 * math.sin(6 * p.x + 3 * p.z) - 3.3 * max(0, pit - .934)
        v.co = (.096 * p.x * scale, .082 * p.y * scale, .083 * max(-.77, p.z * scale))
    for face in bm.faces:
        p = face.calc_center_median()
        d = max(p.normalized().dot(c) for c in pits)
        face.material_index = 2 if d > .956 else 1 if d > .91 else 0
    save('shelter_comet', bm, ['#655977', '#958398', '#38324C'])


if __name__ == '__main__':
    cooler()
    peace()
    sign()
    brickwork('shelter_bricks', 5.408)
    brickwork('shelter_pier', .39)
    vent()
    tin('beans', '#D75336')
    tin('peas', '#5EA257')
    bench()
    comet()
