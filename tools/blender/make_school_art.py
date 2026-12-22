"""Original CC0 paintings, signs and scenery for the school's commons wing. One idea runs through them: folded
paper boats on a river. The words, pictures and letters are our own.

Run blender -b --python tools/blender/make_school_art.py
Add -- and some names to make only those.
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import add_box, export_glb
from make_school import BLUE, CORAL, GREEN, INK, ORANGE, PAPER, TEAL, YELLOW, board, grown, lettered, letters, oval, paint, paper_boat, rect, rounded, save, stroke, tube

# Every painting mixes its colours from this one box.
DARK = {YELLOW: '#C08F22', CORAL: '#B94A3A', BLUE: '#2F5583', GREEN: '#477C44', PAPER: '#DDD3B8'}
BOX = [INK, PAPER, DARK[PAPER], TEAL, '#417B85', '#356A76', '#DCEBE6', '#8DBDBE', YELLOW, DARK[YELLOW], CORAL, DARK[CORAL], BLUE, DARK[BLUE],
       GREEN, DARK[GREEN], ORANGE, '#A66E3E', '#6E4726', '#CDE7EC', '#C98F5A', '#33504B', '#B8AE94', '#8C5A86', '#F2D27E', '#E4E6DC', '#BC6A48', '#D08A66']
PAINT = {colour: i for i, colour in enumerate(BOX)}


def finish(name, bm):
    """Keep only the colours that were used."""
    used = sorted({f.material_index for f in bm.faces})
    for f in bm.faces:
        f.material_index = used.index(f.material_index)
    save(name, bm, [BOX[i] for i in used])


def flat(name, layers, thick=.003, edge=PAPER, more=None):
    """A painted sheet that faces -y with its back to y 0."""
    bm = bmesh.new()
    sheet(bm, layers, thick, edge)
    if more:
        more(bm)
    finish(name, bm)


def sheet(bm, layers, thick=.003, edge=PAPER, front=None):
    y = -thick if front is None else front
    board(bm, [(outline, None if c is None else PAINT[c]) for outline, c in layers], Vector((0, thick, 0)), lambda x, z: (x, y, z), PAINT[edge])


def laid(name, layers, thick=.003, edge=PAPER):
    """A painted sheet lying on a floor."""
    bm = bmesh.new()
    board(bm, [(outline, None if c is None else PAINT[c]) for outline, c in layers], Vector((0, 0, -thick)), lambda x, y: (x, y, thick), PAINT[edge])
    finish(name, bm)


def moved(layers, x=0, z=0, turn=0, size=1):
    c, s = math.cos(turn) * size, math.sin(turn) * size
    return [([(x + a * c - b * s, z + a * s + b * c) for a, b in outline], colour) for outline, colour in layers]


def boat(x, z, wide, colour=PAPER, tilt=0, line=0.0):
    """The paper boat in one colour and its shade, its keel's middle at x, z. A line draws round it like the ink."""
    dark = DARK[colour]
    tones = [colour, colour, dark]
    out = []
    if line:
        out = [(grown([(a * wide - wide / 2, b * wide) for a, b in part], line), INK)
               for part in ([(.20, 0), (.80, 0), (1, .27), (.70, .22), (.30, .22), (0, .27)], [(.30, .20), (.70, .20), (.50, .62)])]
    out += [(shape, tones[t]) for shape, t in paper_boat(-wide / 2, 0, wide)]
    if line:
        out += [(stroke([(-.20 * wide, .22 * wide), (0, .27 * wide), (.20 * wide, .22 * wide)], line), INK)]
    return moved(out, x, z, tilt)


def band(low, high, x0, x1, n):
    """The strip between two curves."""
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    return [(x, low(x)) for x in xs] + [(x, high(x)) for x in reversed(xs)]


def ripple(x0, x1, z, high, waves, width, colour, n=16):
    """A painted line of water."""
    return [(stroke([(x0 + (x1 - x0) * i / n, z + high * math.sin(waves * math.tau * i / n)) for i in range(n + 1)], width), colour)]


# ---- the river on the commons' west wall ----
wave = lambda v: .95 + .10 * math.sin(1.35 * v + .4) + .040 * math.sin(3.1 * v + 1.1)
slope = lambda v: math.atan2(wave(v + .05) - wave(v - .05), .10)


def river(name, start, wide, boats, motto, where):
    """One stretch of it, wide metres from `start` along the wall. Both stretches follow one wave, so the water runs on past the doorway."""
    top = lambda x: wave(x + start)
    mid = lambda x: .62 + .055 * math.sin(1.9 * (x + start) + 2.0) + .02 * math.sin(4.3 * (x + start))
    deep = lambda x: .30 + .045 * math.sin(2.3 * (x + start) + 4.0)
    n = round(wide * 9)
    layers = [(band(lambda x: 0, top, 0, wide, n), TEAL), (band(lambda x: top(x) - .055, lambda x: top(x) - .015, 0, wide, n), '#DCEBE6'),
              (band(lambda x: 0, mid, 0, wide, n), '#417B85'), (band(lambda x: mid(x) - .018, mid, 0, wide, n), '#8DBDBE'),
              (band(lambda x: 0, deep, 0, wide, n), '#356A76')]
    random.seed(name)
    for _ in range(round(wide * 2.2)):      # light on the water
        x, long = random.uniform(.15, wide - .45), random.uniform(.10, .26)
        z = random.choice((top(x) - random.uniform(.13, .22), mid(x) - random.uniform(.08, .20)))
        layers.append((stroke([(x, z), (x + long / 2, z + .012), (x + long, z)], .014), '#8DBDBE'))
    for x, z, size, face in ((wide * .30, .40, .16, 1), (wide * .30 + .28, .33, .12, 1), (wide * .82, .22, .15, -1)):   # folded fish
        fish = [([(0, 0), (.45, .30), (1, 0), (.45, -.30)], '#8DBDBE'), ([(0, 0), (.45, .30), (1, 0)], '#DCEBE6'), ([(.92, 0), (1.35, .25), (1.35, -.25)], '#8DBDBE'), (oval(.22, .06, .035, n=8), INK)]
        layers += [([(x + face * a * size, z + b * size) for a, b in (o if face > 0 else o[::-1])], c) for o, c in fish]
    for v, size, colour in boats:
        x = v - start
        layers += boat(x, wave(v) - .10 * size, size, colour, slope(v), .009)
        layers.append((stroke([(x - .40 * size, wave(v) - .15 * size), (x, wave(v) - .165 * size), (x + .36 * size, wave(v) - .145 * size)], .016), '#DCEBE6'))
    layers += letters(motto, where, 1.66, .24, TEAL, .20)[0]
    flat(name, layers, edge=TEAL)


def boat_sign(name, colour, load):
    """A boat in the room's own colour, carrying what the room is for."""
    layers = [(rounded(-.24, -.17, .24, .17, .05), colour), (rounded(-.222, -.152, .222, .152, .036), PAPER)]
    layers += ripple(-.185, .185, -.120, .006, 3, .012, TEAL, 24)
    layers += moved(load, 0, -.020)
    hull = [((-.10, -.10), (.10, -.10), (.165, -.012), (.055, -.028), (0, -.008), (-.055, -.028), (-.165, -.012)), ((0, -.10), (.10, -.10), (.165, -.012), (.055, -.028), (0, -.008))]
    layers += [(list(hull[0]), colour), (list(hull[1]), DARK[colour])]
    flat(name, layers, .018, colour)


def signs():
    page = lambda s: [(0, .010), (s * .105, .035), (s * .105, .150), (0, .125)]
    book = [([(x * 1.09, z - .004 + (.010 if z > .1 else 0)) for x, z in page(-1)][::-1], INK), ([(x * 1.09, z - .004 + (.010 if z > .1 else 0)) for x, z in page(1)], INK)]
    book += [(page(-1)[::-1], '#F2D27E'), (page(1), YELLOW)]
    book += [(stroke([(s * .018, z), (s * .088, z + .017)], .007), INK) for s in (-1, 1) for z in (.045, .070, .095)]
    boat_sign('boat_sign_reading', YELLOW, book)
    head = [(oval(0, .118, .034, n=18), INK)]
    girl = [(oval(s * .043, .112, .014, n=10), INK) for s in (-1, 1)] + head + [([(-.016, .080), (.016, .080), (.060, -.02), (-.060, -.02)], INK)]
    boat_sign('boat_sign_girls', CORAL, girl)
    boy = head + [(rounded(-.042, -.02, .042, .078, .018), INK)]
    boat_sign('boat_sign_boys', BLUE, boy)
    fork = [(rect(-.052, -.02, -.038, .080), INK), (rounded(-.068, .070, -.022, .100, .012), INK)] + [(rect(x, .09, x + .008, .150), INK) for x in (-.068, -.049, -.030)]
    spoon = [(rect(.038, -.02, .052, .080), INK), (oval(.045, .112, .024, .036, 16), INK)]
    boat_sign('boat_sign_kitchen', GREEN, fork + spoon)


# ---- notices ----
def page(wide, high, words, picture=(), colour=PAPER, ink=INK, size=.026, gap=1.65, top=.05):
    """A sheet of paper with its lower left corner at 0, 0. The words hang from the top, a line each."""
    out = [(rect(0, 0, wide, high), colour)] + list(picture)
    for i, line in enumerate(words):
        out += lettered(line, wide / 2, high - top - size - i * size * gap, size, ink)
    return out


def drop(x, z, s, colour):
    return [([(x, z + 1.5 * s)] + [(x + s * math.cos(math.radians(a)), z + s * math.sin(math.radians(a))) for a in range(150, 391, 30)], colour)]


def pinned(layers, x, z, turn, wide, high, pin):
    return moved(layers + [(oval(wide / 2, high - .016, .009, n=10), pin)], x, z, turn)


def notice_board():
    """Cork in an oak frame, 2.4 m by 0.95 m, with a school week pinned to it."""
    cloud = [(oval(.085, .115, .040), TEAL), (oval(.130, .130, .048), TEAL), (oval(.175, .113, .038), TEAL), (rounded(.062, .082, .200, .112, .014), TEAL)]
    cloud += [(stroke([(x, .070), (x - .012, .040)], .008), BLUE) for x in (.090, .115, .140, .165, .190)]
    race = boat(.16, .075, .20, CORAL, .06, .003) + boat(.33, .060, .15, YELLOW, -.05, .003) + ripple(.03, .43, .056, .005, 3, .010, TEAL, 18)
    sprout = [([(.075, .030), (.175, .030), (.165, .085), (.085, .085)], CORAL), (stroke([(.125, .085), (.125, .150)], .008), GREEN),
              ([(.125, .125), (.150, .165), (.190, .165), (.165, .130)], GREEN), ([(.125, .110), (.100, .145), (.065, .140), (.088, .110)], DARK[GREEN])]
    mitten = [(rounded(.070, .055, .150, .165, (.012, .012, .038, .038)), BLUE), (oval(.165, .100, .018, .030, 14), BLUE), (rounded(.062, .030, .158, .062, .008), YELLOW)]
    notes = [(stroke([(x, .055), (x, .140), (x + .045, .152), (x + .045, .068)], .007), INK) for x in (.060, .155)]
    notes += [(oval(x, z, .014, .010, 12), INK) for x, z in ((.050, .055), (.095, .068), (.145, .055), (.190, .068))]
    week = []
    for d, colours in enumerate(((TEAL, YELLOW, CORAL, GREEN), (YELLOW, GREEN, TEAL, BLUE), (CORAL, TEAL, YELLOW, YELLOW), (GREEN, BLUE, TEAL, CORAL), (TEAL, CORAL, GREEN, ORANGE))):
        x = .035 + d * .070
        week += lettered('MTWTF'[d], x + .031, .232, .022, INK)
        week += [(rect(x, .030 + k * .048, x + .062, .072 + k * .048), c) for k, c in enumerate(colours)]
    layers = [(rect(-1.18, .02, 1.18, .93), '#C98F5A')]
    for x, z, turn, wide, high, pin, art in (
            (-1.10, .47, .03, .26, .34, YELLOW, page(.26, .34, ['WET DAY?', 'PLAY IN HERE'], cloud, size=.024)),
            (-1.06, .10, -.04, .26, .30, CORAL, page(.26, .30, ['WATER ME'], sprout, '#F2D27E', size=.028)),
            (-.72, .33, -.02, .46, .40, BLUE, page(.46, .40, ['BOAT RACE', 'BRING PAPER'], race, '#CDE7EC', size=.042)),
            (-.64, .06, .03, .30, .20, YELLOW, page(.30, .20, ['CLUBS'], [(stroke([(.05, z), (long, z)], .012), c) for z, long, c in ((.095, .25, CORAL), (.065, .21, TEAL), (.035, .17, YELLOW))], size=.032, top=.035)),
            (-.17, .40, .01, .42, .34, CORAL, page(.42, .34, ['THIS WEEK'], week, size=.026, top=.034)),
            (-.12, .07, -.03, .26, .28, TEAL, page(.26, .28, ['SING'], notes, '#E4E6DC', size=.036)),
            (.36, .10, .035, .23, .32, BLUE, page(.23, .32, ['FOUND'], mitten, size=.034)),
            (.36, .50, -.03, .24, .34, YELLOW, page(.24, .34, ['WALK IN', 'RUN OUT'], [(oval(.12, .110, .062), YELLOW), (oval(.098, .122, .008, n=8), INK), (oval(.142, .122, .008, n=8), INK), (stroke([(.090, .098), (.105, .084), (.120, .080), (.135, .084), (.150, .098)], .008), INK)], size=.028))):
        layers += pinned(art, x, z, turn, wide, high, pin)
    # The last quarter is a chart of small boats, one more for each tooth, kind act or lap: whatever this term is counting.
    layers += pinned(page(.44, .74, ['BOATS WE', 'FOLDED'], sum([boat(.075 + .072 * i, .06 + .098 * row, .055, (CORAL, BLUE, YELLOW, GREEN)[(i + row) % 4]) for row, many in enumerate((5, 5, 5, 3, 2)) for i in range(many)], []), size=.036, top=.045), .68, .12, .015, .44, .74, CORAL)

    def frame(bm):
        for lo, hi in (((-1.20, -.026, 0), (1.20, 0, .03)), ((-1.20, -.026, .92), (1.20, 0, .95)), ((-1.20, -.026, .03), (-1.17, 0, .92)), ((1.17, -.026, .03), (1.20, 0, .92))):
            add_box(bm, lo, hi, PAINT['#A66E3E'])
    flat('notice_board', layers, .014, '#C98F5A', more=frame)


def notices():
    arrow = [([(.17, .125), (.23, .125), (.23, .085), (.265, .085), (.20, .030), (.135, .085), (.17, .085)], BLUE)]
    flat('notice_lost', page(.40, .34, ['LOST IT?', 'TRY THE', 'BLUE BOX'], arrow, '#F2D27E', size=.040, gap=1.45, top=.030))
    hands = drop(.085, .055, .022, TEAL) + drop(.150, .075, .030, BLUE) + drop(.212, .055, .022, TEAL)
    flat('notice_wash', page(.30, .30, ['WASH', 'RINSE', 'DRY'], hands, size=.036, gap=1.45, top=.028))
    pail = [([(.115, .040), (.215, .040), (.235, .125), (.095, .125)], BLUE), (stroke([(.098, .125), (.120, .165), (.165, .180), (.210, .165), (.232, .125)], .007), INK),
            (stroke([(.255, .040), (.300, .190)], .010), '#A66E3E'), ([(.225, .030), (.285, .030), (.270, .072), (.250, .072)], TEAL)]
    flat('notice_cleaning', page(.34, .34, ['WET FLOOR', 'BACK SOON'], pail + drop(.055, .060, .014, TEAL) + drop(.070, .120, .010, TEAL), '#F2D27E', size=.036, gap=1.5, top=.030))
    tap = [(rect(0, 0, .46, .62), '#CDE7EC'), (band(lambda x: 0, lambda x: .105 + .010 * math.sin(x * 34), 0, .46, 36), TEAL), (band(lambda x: 0, lambda x: .055 + .008 * math.sin(x * 30 + 2), 0, .46, 36), '#417B85')]
    face = [(.27, .475)] + [(.27 + .110 * math.cos(math.radians(a)), .285 + .110 * math.sin(math.radians(a))) for a in range(150, 391, 15)]
    tap += [(grown(face, .006), INK), (face, BLUE), (oval(.205, .315, .013, .030, 12), '#CDE7EC')]
    tap += [(oval(x, .305, .014, .019, 14), PAPER) for x in (.250, .312)] + [(oval(x, .302, .007, .010, 10), INK) for x in (.254, .316)]
    tap += [(stroke([(.250, .258), (.268, .242), (.292, .242), (.312, .260)], .009), PAPER)] + boat(.120, .088, .17, CORAL, .06, .004) + lettered('TAP OFF?', .23, .530, .050, INK)
    flat('poster_tap', tap, .004, PAPER)
    chalk = [(rect(0, 0, .62, .82), '#A66E3E'), (rect(.03, .03, .59, .79), '#33504B')]
    chalk += lettered('TODAY', .31, .685, .062, YELLOW, .15) + ripple(.12, .50, .657, .004, 1.5, .008, YELLOW)
    for i, line in enumerate(('LEEK SOUP', 'BREAD ROLL', 'PEAR TART', 'MILK')):
        chalk += lettered(line, .31, .555 - i * .085, .044, PAPER, .14)
    chalk += boat(.31, .085, .26, PAPER, .03) + ripple(.10, .52, .080, .006, 3, .009, '#8DBDBE', 24)
    flat('menu_board', chalk, .022, '#A66E3E')
    # A picture for the reading room: pages for water, and a boat out reading by the moon.
    sky = [(rect(0, 0, .62, .86), DARK[BLUE]), (oval(.455, .665, .080, n=28), '#F2D27E'), (oval(.425, .685, .066, n=28), DARK[BLUE])]
    sky += [(oval(x, z, r, n=8), PAPER) for x, z, r in ((.10, .78, .006), (.20, .64, .005), (.30, .74, .007), (.16, .50, .005), (.52, .52, .006), (.38, .58, .004), (.07, .60, .004))]
    leaf = lambda s: [(.31, .13)] + [(.31 + s * .27 * i / 8, .13 + .055 * math.sin(math.pi * i / 8) + .010 * i / 8) for i in range(1, 9)] + [(.31 + s * .27, .045), (.31, .035)]
    sky += [(leaf(-1)[::-1], '#DCEBE6'), (leaf(1), PAPER)]
    for s in (-1, 1):
        for k in range(3):     # lines of print, bending with the page
            across = [.10 + .72 * i / 8 - .06 * k * (i == 8) for i in range(9)]
            sky.append((stroke([(.31 + s * .27 * a, .108 - .024 * k + (.055 - .012 * k) * math.sin(math.pi * a)) for a in across], .005), '#8DBDBE'))
    sky += boat(.31, .150, .30, CORAL, .04, .004) + lettered('ONE MORE PAGE', .31, .795, .030, PAPER)
    flat('poster_reading', sky, .006, PAPER)


def drawings():
    """Seven pictures on a line across 2.6 m, by seven hands."""
    sun = [(oval(.155, .235, .030), YELLOW)] + [(stroke([(.155 + .038 * math.cos(a), .235 + .038 * math.sin(a)), (.155 + .054 * math.cos(a), .235 + .054 * math.sin(a))], .007), YELLOW) for a in (i * math.tau / 9 for i in range(9))]
    house = [(rect(0, 0, .21, .06), GREEN), (rect(.05, .05, .15, .13), CORAL), ([(.035, .13), (.165, .13), (.10, .19)], BLUE), (rect(.088, .05, .114, .10), INK), (rect(.060, .095, .080, .115), YELLOW)] + sun
    tree = [(rect(0, 0, .21, .05), GREEN), (stroke([(.10, .04), (.105, .15)], .022), '#A66E3E'), (oval(.10, .19, .060), GREEN), (oval(.065, .165, .035), DARK[GREEN]), (oval(.140, .170, .036), GREEN)] + [(oval(x, z, .009, n=10), CORAL) for x, z in ((.085, .20), (.12, .215), (.135, .17), (.07, .17))]
    cat = [(oval(.105, .095, .058, .050), ORANGE), (oval(.105, .180, .040), ORANGE), ([(.070, .195), (.090, .215), (.066, .240)], ORANGE), ([(.120, .215), (.140, .195), (.144, .240)], ORANGE), (stroke([(.155, .080), (.180, .105), (.176, .150)], .012), ORANGE)]
    cat += [(oval(x, .186, .005, n=8), INK) for x in (.090, .120)] + [(stroke([(.105, .172), (.085, .166), (.062, .170)], .003), INK), (stroke([(.105, .172), (.125, .166), (.148, .170)], .003), INK)]
    rainbow = []
    for k, colour in enumerate((CORAL, ORANGE, YELLOW, GREEN, BLUE)):
        r = .085 - k * .012
        rainbow.append((stroke([(.105 + r * math.cos(math.radians(a)), .10 + r * math.sin(math.radians(a))) for a in range(0, 181, 15)], .0121), colour))
    rainbow += [(oval(x + d, .095, .020), '#CDE7EC') for x in (.033, .177) for d in (-.012, .012)]
    fish = [(rect(0, 0, .21, .30), '#CDE7EC'), (oval(.100, .15, .060, .036), CORAL), ([(.150, .15), (.190, .185), (.190, .115)], CORAL), (oval(.070, .160, .007, n=8), INK)] + [(stroke([(.105 + d, .125), (.112 + d, .15), (.105 + d, .175)], .005), YELLOW) for d in (0, .020)] + [(oval(x, z, .008, n=10), PAPER) for x, z in ((.040, .20), (.050, .225), (.036, .250))]
    ship = [(rect(0, 0, .21, .075), TEAL)] + boat(.105, .060, .15, YELLOW, .10, .003) + sun
    person = [(oval(.105, .215, .030), '#F2D27E'), (oval(.095, .220, .004, n=8), INK), (oval(.115, .220, .004, n=8), INK), (stroke([(.094, .206), (.105, .200), (.116, .206)], .003), INK), ([(.092, .185), (.118, .185), (.140, .09), (.070, .09)], '#8C5A86')]
    person += [(stroke(p, .006), INK) for p in ([(.095, .165), (.050, .195)], [(.115, .165), (.160, .195)], [(.092, .09), (.088, .035)], [(.118, .09), (.122, .035)])]
    bm = bmesh.new()
    sag = lambda x: .36 - .085 * (1 - (x / 1.3) ** 2)
    tube(bm, [(x, -.012, sag(x)) for x in (-1.3, -.9, -.45, 0, .45, .9, 1.3)], .003, PAINT[INK], bend=.2, sides=8)
    for i, art in enumerate((house, cat, rainbow, ship, tree, person, fish)):
        x = -1.02 + .34 * i
        lean = (.05, -.04, .03, -.06, .04, -.03, .05)[i]
        layers = moved([(rect(0, 0, .21, .30), PAPER)] + [(o, c) for o, c in art], x - .105, sag(x) - .300, lean)
        sheet(bm, layers, .002, PAPER, front=-.018 + .001 * (i % 2))
        for s in (-.065, .065):
            add_box(bm, (x + s - .005, -.024, sag(x + s) - .022), (x + s + .005, -.006, sag(x + s) + .018), PAINT['#C98F5A'])
    for x in (-1.3, 1.3):       # a hook in the wall at each end
        add_box(bm, (x - .009, -.018, sag(x) - .009), (x + .009, 0, sag(x) + .009), PAINT['#6E4726'])
    finish('drawing_line', bm)


def story_books():
    """Two picture books of our own, 0.20 m by 0.26 m, lying shut with their fronts up."""
    def bound(name, front, cloth):
        bm = bmesh.new()
        board(bm, [(outline, PAINT[c]) for outline, c in front], Vector((0, 0, -.0025)), lambda x, y: (x - .10, y - .13, .018), PAINT[cloth])
        add_box(bm, (-.10, -.13, 0), (.10, .13, .0025), PAINT[cloth])
        add_box(bm, (-.10, -.13, .0025), (-.0965, .13, .0155), PAINT[cloth])
        add_box(bm, (-.0965, -.126, .0025), (.095, .126, .0155), PAINT[PAPER])
        finish(name, bm)
    sea = [(rect(0, 0, .20, .26), '#CDE7EC'), (band(lambda x: 0, lambda x: .070 + .006 * math.sin(x * 70), 0, .20, 20), TEAL), (band(lambda x: 0, lambda x: .035 + .005 * math.sin(x * 60 + 2), 0, .20, 20), '#356A76')]
    sea += boat(.105, .062, .115, YELLOW, .05, .002) + boat(.045, .078, .045, CORAL) + boat(.165, .080, .038, PAPER)
    for i, line in enumerate(('SEVEN', 'SMALL BOATS')):
        sea += lettered(line, .10, .215 - i * .026, .016, INK)
    bound('story_book_boats', sea, TEAL)
    rain = [(rect(0, 0, .20, .26), '#8C5A86'), (oval(.10, .062, .062, .030, 24), '#CDE7EC')] + [(oval(.10 + x, .108 + z, r), PAPER) for x, z, r in ((-.045, 0, .024), (0, .012, .033), (.045, 0, .025))]
    rain += [(rounded(.035, .084, .168, .112, .012), PAPER)] + [(stroke([(x - .010, .108), (x, .104), (x + .010, .108)], .003), INK) for x in (.082, .118)]
    rain += sum([drop(x, z, .006, '#CDE7EC') for x, z in ((.03, .165), (.17, .150), (.055, .185), (.145, .180), (.10, .170))], [])
    for i, line in enumerate(('WHERE', 'RAIN SLEEPS')):
        rain += lettered(line, .10, .228 - i * .024, .015, '#F2D27E')
    bound('story_book_rain', rain, '#8C5A86')


# ---- scenery for the stage: painted ply, with a foot behind each ----
def scenery():
    def feet(xs, high):
        def put(bm):
            for x in xs:
                add_box(bm, (x - .02, 0, 0), (x + .02, .30, .025), PAINT['#C98F5A'])
                add_box(bm, (x - .02, 0, .025), (x + .02, .025, high), PAINT['#C98F5A'])
        return put
    crest = lambda k, d: (lambda x: .34 + .10 * abs(math.sin(k * x + d)) ** .8)
    rows = lambda c, top, light: [(band(lambda x: 0, c, -2.35, 2.35, 96), top), (band(lambda x: c(x) - .045, lambda x: c(x) - .012, -2.35, 2.35, 96), light)]
    hem = lambda x: .10 - .10 * abs(math.sin(math.pi * x / .78))      # the pelmet's eight scallops
    flat('stage_pelmet', [(band(hem, lambda x: .42, -3.12, 3.12, 96), '#8C5A86'), (band(hem, lambda x: hem(x) + .045, -3.12, 3.12, 96), YELLOW), (rect(-3.12, .395, 3.12, .42), YELLOW)], .012, '#8C5A86')
    flat('scenery_waves', rows(crest(2.6, .3), TEAL, '#DCEBE6'), .018, TEAL, more=feet((-1.7, 0, 1.7), .28))
    flat('scenery_boat', boat(0, 0, 1.75, PAPER, 0, .016), .018, INK, more=feet((-.30, .30), .30))
    hill = lambda a, b, h, k: (lambda x: h + a * math.sin(k * x + b))
    back = [(rounded(-2.45, 0, 2.45, 2.15, (.02, .02, .25, .25)), '#CDE7EC'), (oval(1.25, 1.48, .30, n=32), YELLOW)]
    back += [(stroke([(1.25 + .37 * math.cos(a), 1.48 + .37 * math.sin(a)), (1.25 + .49 * math.cos(a), 1.48 + .49 * math.sin(a))], .045), YELLOW) for a in (i * math.tau / 12 for i in range(12))]
    for x, z, s in ((-1.35, 1.62, 1), (-.10, 1.80, .7), (2.02, 1.86, .55)):
        back += [(oval(x + a * s, z + b * s, r * s), PAPER) for a, b, r in ((-.22, 0, .13), (0, .05, .18), (.22, 0, .14))] + [(rounded(x - .33 * s, z - .13 * s, x + .35 * s, z + .02 * s, .07 * s), PAPER)]
    back += [(band(lambda x: 0, hill(.20, 1.0, .88, 1.5), -2.45, 2.45, 48), GREEN), (band(lambda x: 0, hill(.14, 4.0, .60, 2.2), -2.45, 2.45, 48), DARK[GREEN])]
    for x, z, s in ((-1.9, .92, 1), (-1.55, .90, .75), (.55, .84, .9), (2.0, .90, .8)):
        back += [(rect(x - .025 * s, z - .12, x + .025 * s, z + .12 * s), '#6E4726'), ([(x - .17 * s, z + .08 * s), (x + .17 * s, z + .08 * s), (x, z + .58 * s)], '#477C44')]
    flat('scenery_hills', back, .018, '#C98F5A', more=feet((-1.8, 0, 1.8), 1.8))


# ---- walls ----
def tile_bands():
    """Two rows of small tiles in the floor's colours, round a washroom 3.24 m by 4.58 m with walls 22 mm thick with tile.
    It is let into that tile, with its front flush. x 0, y 0 is the room's south-west corner, and the doorway is in the south wall."""
    for name, doorway in (('tile_band_girls', (.27, 1.53)), ('tile_band_boys', (1.71, 2.97))):
        bm = bmesh.new()
        t, wide, long = .022, 3.24, 4.58
        for place, end in ((lambda a, z: (t, t + a, z), long - 2 * t), (lambda a, z: (t + a, long - t, z), wide - 2 * t), (lambda a, z: (wide - t, long - t - a, z), long - 2 * t),
                           (lambda a, z: (doorway[0] - a, t, z), doorway[0] - t), (lambda a, z: (wide - t - a, t, z), wide - t - doorway[1])):
            count = round(end / .076)
            a = end / count
            paint(bm, [(rect(i * a, j * .076, (i + 1) * a, (j + 1) * .076), PAINT['#E4E6DC' if (i + j) % 2 else '#8DBDBE']) for i in range(count) for j in (0, 1)], place)
        finish(name, bm)
        # Saving turned the north and east tiles to face their wall. Turn those back to the room and write the file again.
        mesh, middle = bpy.data.meshes[name], Vector((wide / 2, long / 2, .076))
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(middle - f.calc_center_median()) < 0])
        bm.to_mesh(mesh)
        bm.free()
        export_glb(name + '.glb')


# ---- floors ----
def floors():
    def tiles(name, wide, long, across, along, light, dark):
        a, b = wide / across, long / along
        laid(name, [(rect(i * a - wide / 2, j * b - long / 2, (i + 1) * a - wide / 2, (j + 1) * b - long / 2), dark if (i + j) % 2 else light) for i in range(across) for j in range(along)], edge=dark)
    tiles('tiles_washroom', 3.24, 4.58, 10, 14, '#E4E6DC', '#8DBDBE')
    tiles('tiles_kitchen', 4.40, 4.60, 11, 11, '#D08A66', '#BC6A48')
    # The story corner's rug: everyone gets a spot, and the points of the compass say where to look.
    rug = [(oval(0, 0, 1.0, n=48), DARK[BLUE]), (oval(0, 0, .95, n=48), '#F2D27E'), (oval(0, 0, .60, n=40), TEAL), (oval(0, 0, .56, n=40), PAPER)]
    rug += [(oval(.775 * math.cos(a), .775 * math.sin(a), .125, n=18), (CORAL, BLUE, GREEN)[i % 3]) for i, a in enumerate(k * math.tau / 12 for k in range(12))]
    for i in range(8):
        a, long = i * math.tau / 8, .50 if i % 2 == 0 else .32
        tip, l, r = [(d * math.cos(b), d * math.sin(b)) for d, b in ((long, a), (.12, a + math.pi / 8), (.12, a - math.pi / 8))]
        rug += [([(0, 0), tip, l], CORAL if i % 2 == 0 else TEAL), ([(0, 0), r, tip], DARK[CORAL] if i % 2 == 0 else '#417B85')]
    laid('story_rug', rug, .007, DARK[BLUE])
    # Under the hoop, which hangs over 0, 0 with the board's wall 0.53 m to its -x side: a throwing line and four spots.
    arc = [(1.75 * math.cos(math.radians(a)), 1.75 * math.sin(math.radians(a))) for a in range(-72, 73, 6)]
    key = [(stroke(arc, .05), BLUE), (stroke([(2.6, -.60), (2.6, .60)], .06), CORAL)] + [(oval(1.05 * math.cos(math.radians(a)), 1.05 * math.sin(math.radians(a)), .10), YELLOW) for a in (-54, -18, 18, 54)]
    laid('hoop_marks', key, .002, BLUE)
    # The lunch queue: a small river from the trays to the counter, with a boat for each child to stand on.
    # It starts at 0, 0, runs 2.2 m along +x and then 1.85 m along +y.
    bend = [(1.80 + .40 * math.sin(a), .40 - .40 * math.cos(a)) for a in (i * math.pi / 16 for i in range(9))]
    path = [(.06 * i, .030 * math.sin(math.tau * i / 10)) for i in range(30)] + bend + [(2.20 + .030 * math.sin(math.tau * i / 10), .40 + .06 * i) for i in range(1, 25)]
    queue = [(stroke(path, .055), TEAL)]
    for i, (x, y, turn) in enumerate(((.25, 0, -90), (.85, 0, -90), (1.45, 0, -90), (2.2, .62, 0), (2.2, 1.20, 0), (2.2, 1.78, 0))):
        colour = (YELLOW, CORAL, PAPER)[i % 3]
        queue += moved(boat(0, -.10, .34, colour, 0, .012), x, y, math.radians(turn))
    laid('queue_line', queue, .002, TEAL)
    # A mat for the wet side of a double door, 1.86 m wide. Its boat is the right way up for someone coming in.
    mat = [(rounded(-.93, -.50, .93, .50, .03), '#33504B'), (rounded(-.87, -.44, .87, .44, .02), '#417B85'), (rounded(-.84, -.41, .84, .41, .02), '#33504B')]
    mat += [(rect(s * x - .008, -.38, s * x + .008, .38), '#356A76') for s in (-1, 1) for x in (.80, .74, .68, .62, .56, .50)]
    laid('door_mat', mat + boat(0, -.24, .66, PAPER, 0, .012), .009, '#33504B')


MODELS = {'river_south': lambda: river('river_south', 0, 4.57, ((.75, .52, YELLOW), (2.10, .66, PAPER), (3.55, .46, BLUE)), 'SMALL BOATS', 1.12),
          'river_north': lambda: river('river_north', 6.73, 4.87, ((7.30, .44, GREEN), (8.35, .60, CORAL), (10.75, .74, PAPER)), 'BIG RIVER', .62),
          'signs': signs, 'notice_board': notice_board, 'notices': notices, 'drawing_line': drawings, 'story_books': story_books, 'scenery': scenery, 'tile_bands': tile_bands, 'floors': floors}

if __name__ == '__main__':
    asked = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else list(MODELS)
    for name in asked:
        MODELS[name]()
