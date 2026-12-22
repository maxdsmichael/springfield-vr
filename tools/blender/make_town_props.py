"""Original CC0 everyday things for any building in town.
Run blender -b --python tools/blender/make_town_props.py. Add -- and names to make only those."""
import math
import random
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

sys.path.insert(0, str(Path(__file__).parent))
from make_basement import pipe
from make_bathroom import band
from make_dining import save
from make_hall import panel
from make_hero_models import add_box, lathe, sweep_tube

ROUND = 14   # sides of a thin tube. The ink bake draws every edge of 30 degrees or more, so 12 sides would be striped.
SIDEWAYS = Matrix.Rotation(math.pi / 2, 4, 'Z')   # turns a panel's x into y, for shapes drawn from the side


# Block capitals on a grid 4 wide and 7 high. Each pair of digits is an (x, y) corner; holes follow a slash.
LETTERS = {
    'R': '00 07 37 46 44 33 41 40 30 23 13 10 / 14 16 36 34',
    'E': '00 07 47 46 16 14 34 33 13 11 41 40',
    'C': '01 06 17 37 46 45 35 36 16 11 31 32 42 41 30 10',
    'O': '01 06 17 37 46 41 30 10 / 11 16 36 31',
    'D': '00 07 37 46 41 30 / 11 16 26 35 32 21',
    'S': '01 02 12 11 31 33 13 04 06 17 37 46 45 35 36 16 14 34 43 41 30 10',
}


def tilt(degrees, axis):
    return Matrix.Rotation(math.radians(degrees), 4, axis)


def part(bm, add, *args, soft=0, along=None, place=None, rest=None, **more):
    """Add one shape, round its edges (or only those `along` an axis), turn or move it, then set it down at height `rest`.
    Rounding in two steps leaves one sharp edge in the middle, so the ink draws one line there, not two."""
    old = set(bm.verts)
    made = add(bm, *args, **more)
    if soft:
        # Kept in order, so that every run makes the same mesh.
        edges = list(dict.fromkeys(e for v in bm.verts if v not in old for e in v.link_edges))
        if along:
            edges = [e for e in edges if abs((e.verts[1].co - e.verts[0].co).normalized().dot(Vector(along))) > .99]
        bmesh.ops.bevel(bm, geom=edges, offset=soft, segments=2, profile=.5, affect='EDGES')
    new = [v for v in bm.verts if v not in old]
    if place:
        bmesh.ops.transform(bm, matrix=place, verts=new)
    if rest is not None:
        bmesh.ops.translate(bm, verts=new, vec=(0, 0, rest - min(v.co.z for v in new)))
    return made


def loft(bm, rings, colour, ends=None):
    """Skin rings of points into one closed shape. Returns its rings of vertices."""
    loops = [[bm.verts.new(p) for p in ring] for ring in rings]
    for lower, upper in zip(loops, loops[1:]):
        band(bm, lower, upper, colour)
    for loop, paint in zip((loops[0], loops[-1]), ends or (colour, colour)):
        bm.faces.new(loop).material_index = paint
    return loops


def dye(bm, colour, new, where):
    """Repaint the faces of one colour whose centres pass a test."""
    for f in bm.faces:
        if f.material_index == colour and where(f.calc_center_median()):
            f.material_index = new


def block(x, y, r, z):
    """A rectangle with rounded corners, given its half sizes."""
    corners = [(x - r, y - r, 0), (r - x, y - r, 90), (r - x, r - y, 180), (x - r, r - y, 270)]
    return [(cx + r * math.cos(math.radians(a + s)), cy + r * math.sin(math.radians(a + s)), z)
            for cx, cy, a in corners for s in (0, 45, 90)]


def printed(bm, at, right, up, art):
    """Cut flat print into the face centred nearest `at`. It stays one surface, so the print
    can't flicker and gets no ink lines. `art` lists (colour, outline) from the bottom layer up."""
    face = min(bm.faces, key=lambda f: (f.calc_center_median() - Vector(at)).length)
    corners, middle, base = list(face.verts), face.calc_center_median(), face.material_index
    right, up = Vector(right), Vector(up)
    points = [Vector(((v.co - middle).dot(right), (v.co - middle).dot(up))) for v in corners]
    loops = [list(range(len(points)))]
    for _, outline in art:
        loops.append(list(range(len(points), len(points) + len(outline))))
        points += [Vector(p) for p in outline]
    for loop in loops:   # the triangulator takes a clockwise loop for a hole in the whole plane
        if sum(points[a].cross(points[b]) for a, b in zip(loop, loop[1:] + loop[:1])) < 0:
            loop.reverse()
    flat, _, triangles, source, _, owners = delaunay_2d_cdt(points, [], loops, 0, 1e-6)
    bmesh.ops.delete(bm, geom=[face], context='FACES_ONLY')
    verts = [next((corners[i] for i in ids if i < len(corners)), None) or bm.verts.new(middle + right * p.x + up * p.y)
             for p, ids in zip(flat, source)]
    for triangle, inside in zip(triangles, owners):
        top = max(inside)
        bm.faces.new([verts[i] for i in triangle]).material_index = art[top - 1][0] if top else base


def words(text, unit, ink, paper):
    """The outlines of a word for printed(), centred."""
    art, left = [], -(5 * len(text) - 1) / 2
    for n, letter in enumerate(text):
        for i, loop in enumerate(LETTERS[letter].split(' / ')):
            art.append((paper if i else ink, [((left + 5 * n + int(x)) * unit, (int(y) - 3.5) * unit) for x, y in loop.split()]))
    return art


def coat_stand():
    bm = bmesh.new()
    wood, brass, cloth, dark, felt, ribbon = range(6)
    # The raised rim of the foot makes a drip tray. An umbrella stands in it, inside the hoop.
    lathe(bm, [(0, 0), (.232, 0), (.224, .046), (.200, .034), (.052, .034), (.040, .062), (0, .062)],
          Vector(), sides=18, mat_idx=wood)
    lathe(bm, [(0, .060), (.027, .060), (.025, 1.40), (.041, 1.45), (.023, 1.50), (.022, 1.70),
               (.037, 1.725), (.030, 1.77), (0, 1.785)], Vector(), sides=ROUND, mat_idx=wood)
    lathe(bm, [(.166, .44), (.178, .444), (.178, .462), (.166, .44)], Vector(), sides=18, mat_idx=brass)
    for turn in (45, 135, 225, 315):
        part(bm, add_box, (.020, -.006, .440), (.168, .006, .452), brass, place=tilt(turn, 'Z'))
    for turn in (0, 90, 180, 270):
        pipe(bm, [tilt(turn, 'Z') @ Vector(p) for p in [(.030, 0, 1.450), (.160, 0, 1.450), (.190, 0, 1.55)]], .012, wood,
             sides=ROUND)

    # The coat hangs by its collar on the south hook.
    around = [math.radians(a) for a in (7, 30, 55, 80, 105, 130, 155, 180, 205, 230, 255, 280, 305, 330, 353)]

    def ring(w, d, z, fold=0, y=-.172):
        return [(w * math.sin(a) * (1 + fold * math.cos(5 * a)), y - d * math.cos(a) * (1 + fold * math.cos(5 * a)), z)
                for a in around]

    body = [(.112, .062, 1.44), (.172, .070, 1.385), (.180, .083, 1.24), (.166, .080, 1.05), (.190, .090, .85)]
    loft(bm, [ring(*r) for r in body] + [ring(.226, .100, .64, .07)], cloth)
    dye(bm, cloth, dark, lambda p: abs(p.x) < .004 and p.y < -.20)   # the buttoned edge down the front
    collar = ring(.128, .096, 1.432)
    for i, drop in {0: .030, 14: .030, 1: -.034, 13: -.034, 2: -.014, 12: -.014}.items():
        collar[i] = (*collar[i][:2], collar[i][2] + drop)
    loft(bm, [collar, ring(.072, .058, 1.497)], dark)
    for w, d, z in body[2:]:
        panel(bm, [(.013 * math.cos(i * math.tau / 7), z + .013 * math.sin(i * math.tau / 7)) for i in range(7)],
              -.172 - d - .006, -.172 - d + .004, brass)
    for side in (-1, 1):
        sweep_tube(bm, [Vector((side * x, y, z)) for x, y, z in
                        [(.146, -.170, 1.395), (.230, -.192, .925), (.234, -.198, .86)]],
                   [.050, .044, .047], sides=ROUND, cap_start=True, cap_end=True, mat_idx=cloth)
    dye(bm, cloth, dark, lambda p: abs(p.x) > .18 and .855 < p.z < .91)   # cuffs

    # The hat sits on the next hook, tipped the way hats hang.
    hat = Matrix.Translation((.204, 0, 1.462)) @ tilt(16, 'Y')
    part(bm, lathe, [(0, .004), (.146, .009), (.150, .018), (.084, .013), (.079, .052), (.073, .102), (.052, .114),
                     (0, .100)], Vector(), sides=16, mat_idx=felt, scale_xy=(1, 1.16),
         place=hat)
    dye(bm, felt, ribbon, lambda p: .025 < (hat.inverted() @ p).z < .050)
    save('coat_stand', bm, ['#B5713A', '#E0A83C', '#4E7C86', '#2F505B', '#C9A063', '#5A2F35'])


def water_cooler():
    bm = bmesh.new()
    shell, front, dark, water, air, white, red, blue = range(8)
    add_box(bm, (-.142, -.142, 0), (.142, .145, .05), dark)
    # Cabinet, cup alcove and head are one bent shell, drawn from the side.
    part(bm, panel, [(-.165, .04), (.165, .04), (.165, .97), (-.150, .97), (-.150, .85), (-.030, .85), (-.030, .655),
                     (-.165, .655)], -.16, .16, shell, soft=.020, along=(0, 1, 0), place=SIDEWAYS)
    part(bm, add_box, (-.120, -.172, .10), (.120, -.158, .595), front, soft=.005)
    drop = [(.052 * math.cos(math.radians(a)), .052 * math.sin(math.radians(a))) for a in range(150, 391, 30)]
    printed(bm, (0, -.172, .3475), (1, 0, 0), (0, 0, 1), [(shell, [(0, .112)] + drop)])
    add_box(bm, (-.022, -.182, .545), (.022, -.170, .560), dark)
    add_box(bm, (-.105, -.150, .650), (.105, -.045, .664), dark)
    for x, paint in ((-.055, blue), (.055, red)):
        pipe(bm, [(x, -.022, .800), (x, -.088, .800), (x, -.098, .762)], .012, white, sides=ROUND)
        part(bm, add_box, (x - .017, -.112, .808), (x + .017, -.074, .836), paint, soft=.006, along=(1, 0, 0))
    lathe(bm, [(0, .965), (.092, .965), (.097, .980), (.090, .996), (0, .996)], Vector(), sides=18, mat_idx=front)
    lathe(bm, [(0, .99), (.066, .99), (.108, 1.012), (.138, 1.055), (.138, 1.125), (.129, 1.14), (.138, 1.155),
               (.138, 1.235), (.129, 1.25), (.138, 1.265), (.138, 1.35), (.118, 1.39), (0, 1.395)],
          Vector(), sides=18, mat_idx=water)
    dye(bm, water, air, lambda p: p.z > 1.242)   # part drunk already
    # Paper cups wait in a tube on the east side.
    add_box(bm, (.155, .01, .70), (.180, .05, .84), dark)
    lathe(bm, [(0, .655), (.038, .655), (.042, .665), (.042, .90), (.032, .915), (0, .915)], Vector((.204, .03, 0)),
          sides=ROUND, mat_idx=front)
    lathe(bm, [(0, .575), (.022, .575), (.028, .620), (.031, .620), (.035, .656), (0, .656)], Vector((.204, .03, 0)),
          sides=ROUND, mat_idx=white)
    save('water_cooler', bm, ['#EDE4CF', '#7FA9B5', '#3A3548', '#4FA3D1', '#BFE2EE', '#FBF6E8', '#D2453F', '#3576B8'])


BOX = ['#C49A5A', '#D2AC6E', '#F4EEDC', '#4A3446', '#6E5030', '#E8CB8A', '#C8553F', '#4F8068', '#A67C42']
CARD, LID, PAPER, INK, HOLE, MANILA, RED, GREEN, SHADE = range(9)


def record_box(top):
    """The box itself, `top` metres high: a paper label on the south side, a hand hole at each end."""
    bm = bmesh.new()
    if top > .21:
        loft(bm, [block(.196, .156, .010, 0), block(.200, .160, .012, .004), block(.200, .160, .012, top),
                  block(.192, .152, .008, top), block(.192, .152, .008, .010)], CARD, (CARD, SHADE))
    else:
        loft(bm, [block(.196, .156, .010, 0), block(.200, .160, .012, .004), block(.200, .160, .012, top)], CARD)
    middle = (.004 + top) / 2
    printed(bm, (0, -.160, middle), (1, 0, 0), (0, 0, 1),
            [(PAPER, [(-.100, -.036), (.100, -.036), (.100, .036), (-.100, .036)])] + words('RECORDS', .005, INK, PAPER))
    for side in (-1, 1):
        printed(bm, (side * .200, 0, middle), (0, side, 0), (0, 0, 1),
                [(HOLE, [(x + .016 * math.cos(math.radians(a)), .045 + .016 * math.sin(math.radians(a)))
                         for x, start in ((.034, -90), (-.034, 90)) for a in range(start, start + 181, 45)])])
    return bm


def closed_box():
    bm = record_box(.205)
    loft(bm, [block(.212, .172, .014, .205), block(.212, .172, .014, .266), block(.206, .166, .010, .272)], LID)
    save('record_box', bm, BOX)


def open_box():
    bm = record_box(.255)
    # Fat folders stand in the box. The last two lean on the rest, where some were taken out.
    folders = [(MANILA, -.10, 0), (RED, .02, 0), (MANILA, -.02, 0), (MANILA, .06, 0), (GREEN, -.09, 0), (MANILA, .01, 0),
               (RED, -.05, -7), (MANILA, .05, -13)]
    x = -.189
    for n, (paint, tab, lean) in enumerate(folders):
        high = .232 + .006 * (n % 3)
        shape = [(-.146, 0), (.146, 0), (.146, high), (tab + .046, high), (tab + .038, high + .020),
                 (tab - .038, high + .020), (tab - .046, high), (-.146, high)]
        x += .026 + .035 * (lean < 0) - .010 * (lean < -10)
        part(bm, panel, shape, -.021, 0, paint, place=Matrix.Translation((x, 0, 0)) @ tilt(lean, 'Y') @ tilt(-90, 'Z'), rest=.0105)
    # The lid leans on the east end, showing its hollow side.
    part(bm, loft, [block(.166, .206, .010, 0), block(.172, .212, .014, .006), block(.172, .212, .014, .066),
                    block(.165, .205, .008, .066), block(.165, .205, .008, .007)], LID, (LID, SHADE),
         place=Matrix.Translation((.272, 0, 0)) @ tilt(-15, 'Y') @ Matrix.Translation((0, 0, .172)) @ tilt(90, 'Y'), rest=0)
    save('record_box_open', bm, BOX)


def library_steps():
    bm = bmesh.new()
    side, tread, baize, brass = range(4)
    arch = [(.235, 0), (.185, .070), (.095, .105), (-.095, .105), (-.185, .070), (-.235, 0)]
    for x in (-.225, .197):
        part(bm, panel, [(-.310, 0), (-.310, .205), (-.105, .205), (-.105, .435), (.100, .435), (.100, .665),
                         (.305, .665), (.305, 0)] + arch, -x - .028, -x, side, place=SIDEWAYS)
    for y, z in ((-.330, .205), (-.125, .435), (.080, .665)):
        part(bm, add_box, (-.245, y, z), (.245, y + .240, z + .034), tread, soft=.008)
        add_box(bm, (-.200, y + .022, z + .032), (.200, y + .196, z + .040), baize)
        add_box(bm, (-.198, y + .040, z - .196), (.198, y + .056, z), side)
    # A pole to hold on the way up, clamped to the east side.
    pipe(bm, [(.264, .262, 0), (.264, .262, 1.42)], .018, tread, sides=ROUND)
    for z in (.10, .56):
        add_box(bm, (.222, .238, z), (.286, .286, z + .036), brass)
    lathe(bm, [(0, 1.412), (.024, 1.412), (.027, 1.430), (.018, 1.442), (.036, 1.468), (.036, 1.490), (.020, 1.512),
               (0, 1.516)], Vector((.264, .262, 0)), sides=ROUND, mat_idx=brass)
    save('library_steps', bm, ['#8A4629', '#BC7A3E', '#3F7260', '#E0A83C'])


def log_basket():
    bm = bmesh.new()
    cane, rim, bark, cut = range(4)
    # Four fat coils of cane. The basket opens a little towards the top.
    coils = [(.172 + .010 * i + bulge, .012 + .066 * i + rise) for i in range(4)
             for bulge, rise in ((0, 0), (.013, .016), (.013, .048))]
    lathe(bm, [(0, 0), (.164, 0)] + coils + [(.214, .276), (.228, .284), (.230, .304), (.216, .314), (.202, .304),
                                             (.176, .030), (0, .030)], Vector(), sides=20, mat_idx=cane)
    dye(bm, cane, rim, lambda p: p.z > .277)
    for side in (-1, 1):
        pipe(bm, [(side * x, y, z) for x, y, z in
                  [(.214, -.066, .296), (.228, -.056, .346), (.236, -.028, .370), (.236, .028, .370), (.228, .056, .346),
                   (.214, .066, .296)]], .012, rim, sides=ROUND)

    def log(foot, top, shape):
        """Bark all round, pale wood at both ends and on the two sides that meet at the heart."""
        run = Vector(top) - Vector(foot)
        loops = part(bm, loft, [[(x, y, z) for x, y in shape] for z in (0, run.length)], bark, (cut, cut), rest=.0305,
                     place=Matrix.Translation(foot) @ run.to_track_quat('Z', 'X').to_matrix().to_4x4())
        if len(shape) < 14:
            for f in loops[0][-1].link_faces:
                f.material_index = cut

    def whole(r):
        return [(r * math.cos(i * math.tau / 14), r * math.sin(i * math.tau / 14)) for i in range(14)]

    def split(r, spread, turn):
        """A wedge: an arc of bark and two split faces meeting at the heart."""
        arc = [(r * math.cos(math.radians(turn + spread * (i / 6 - .5))), r * math.sin(math.radians(turn + spread * (i / 6 - .5))))
               for i in range(7)]
        middle = (sum(x for x, _ in arc) / 14, sum(y for _, y in arc) / 14)
        return [(x - middle[0], y - middle[1]) for x, y in arc + [(0, 0)]]

    log((0, 0, 0), (.004, .006, .475), whole(.045))
    for i, (long, r, spread) in enumerate([(.45, .045, 0), (.41, .074, 105), (.50, .080, 95), (.42, .044, 0), (.46, .082, 100)]):
        out = tilt(72 * i + 20, 'Z') @ Vector((1, 0, 0))
        log(out * .106, out * .155 + Vector((0, 0, long)), split(r, spread, 72 * i + 200) if spread else whole(r))
    save('log_basket', bm, ['#B98A4E', '#7E4E2C', '#6A4636', '#E9C084'])


def fire_irons():
    bm = bmesh.new()
    iron, brass, bristle = range(3)
    lathe(bm, [(0, 0), (.118, 0), (.124, .010), (.116, .024), (.040, .034), (.016, .052), (0, .052)], Vector(),
          sides=18, mat_idx=iron)
    pipe(bm, [(0, 0, .05), (0, 0, .70)], .010, iron, sides=ROUND)
    lathe(bm, [(0, .552), (.096, .552), (.100, .558), (.096, .566), (0, .566)], Vector(), sides=18, mat_idx=brass)
    lathe(bm, [(0, .695), (.014, .695), (.028, .722), (.026, .742), (0, .756)], Vector(), sides=ROUND, mat_idx=brass)
    # Each tool hangs by its handle through the round plate.
    for turn, tool in ((-90, 'shovel'), (30, 'brush'), (150, 'poker')):
        x, y = .074 * math.cos(math.radians(turn)), .074 * math.sin(math.radians(turn))
        at = Vector((x, y, 0))
        lathe(bm, [(0, .566), (.013, .566), (.016, .600), (.010, .640), (.018, .668), (0, .690)], at, sides=ROUND, mat_idx=brass)
        pipe(bm, [(x, y, .12), (x, y, .56)], .0075, iron, sides=ROUND)
        if tool == 'shovel':
            scoop = [(-.050, -.022), (-.044, .004), (.044, .004), (.050, -.022), (.043, -.022), (.037, -.005), (-.037, -.005),
                     (-.043, -.022)]
            loft(bm, [[(x + u, y + v, z) for u, v in scoop] for z in (.040, .165)], iron)
        elif tool == 'brush':
            lathe(bm, [(0, .038), (.030, .038), (.035, .056), (.024, .130), (0, .130)], at, sides=ROUND, mat_idx=bristle)
            lathe(bm, [(0, .130), (.026, .130), (.022, .156), (0, .156)], at, sides=ROUND, mat_idx=brass)
        else:
            sweep_tube(bm, [Vector((x, y, .13)), Vector((x, y, .075)), Vector((x, y, .040))], [.0075, .009, .003],
                       sides=ROUND, cap_start=True, cap_end=True, mat_idx=iron)
            pipe(bm, [(x, y, .128), (x - .026, y + .015, .108), (x - .033, y + .019, .136)], .0065, iron, sides=ROUND)
    save('fire_irons', bm, ['#37323F', '#E0A83C', '#C79A58'])


def table_lamp():
    bm = bmesh.new()
    brass, green, white = range(3)
    lathe(bm, [(0, 0), (.092, 0), (.097, .008), (.090, .018), (.028, .034), (.012, .056), (0, .056)],
          Vector(), sides=20, mat_idx=brass)
    lathe(bm, [(0, .055), (.010, .055), (.010, .170), (.019, .185), (.010, .200), (.009, .424), (0, .424)],
          Vector(), sides=ROUND, mat_idx=brass)
    # An oval glass shade, white inside, tipped towards the reader.
    shade = Matrix.Translation((0, -.012, .335)) @ tilt(-14, 'X')
    part(bm, lathe, [(0, .098), (.034, .095), (.060, .078), (.076, .046), (.083, 0), (.077, 0), (.064, .055),
                     (.036, .083), (0, .090)], Vector(), sides=24, mat_idx=green, scale_xy=(1.75, 1), place=shade)

    def under(p):
        x, y, z = shade.inverted() @ p
        return math.hypot(x / 1.75 / .083, y / .083, z / .098) < .97

    dye(bm, green, white, under)
    part(bm, lathe, [(0, .094), (.016, .094), (.018, .104), (.009, .114), (.012, .124), (0, .132)], Vector(), sides=ROUND,
         mat_idx=brass, place=shade)
    save('table_lamp', bm, ['#E0A83C', '#2F8562', '#FBF3DC'])


def paper_basket():
    bm = bmesh.new()
    tin, trim, sheet = range(3)
    lathe(bm, [(0, 0), (.104, 0), (.110, .008), (.137, .272), (.146, .280), (.146, .296), (.136, .302), (.128, .290),
               (.117, .165), (0, .165)], Vector(), sides=20, mat_idx=tin)
    dye(bm, tin, trim, lambda p: p.z > .274)
    dye(bm, tin, sheet, lambda p: abs(p.z - .165) < .001)

    # Screwed-up sheets are balls with their corners knocked in and out.
    # Three lie in the basket, one on top of them, and one missed.
    for seed, (x, y, z, r) in enumerate([(.039, .046, .166, .053), (-.059, .010, .166, .053), (.020, -.056, .166, .053),
                                         (.004, .002, .258, .052), (.215, -.070, 0, .046)]):
        dice = random.Random(seed)
        ball = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r)['verts']
        for v in ball:
            v.co = v.co * dice.uniform(.72, 1.12) + Vector([dice.uniform(-.1, .1) * r for _ in range(3)])
        bmesh.ops.translate(bm, verts=ball, vec=(x, y, z - min(v.co.z for v in ball)))
        for f in {f for v in ball for f in v.link_faces}:
            f.material_index = sheet
    save('paper_basket', bm, ['#3F7280', '#E0A83C', '#F6F0DF'])


def loose_papers():
    bm = bmesh.new()
    paper, ink, pen, cap = range(4)
    for n, (x, y, turn) in enumerate([(.028, .012, -13), (-.022, -.006, 9), (0, 0, -2)]):
        add_box(bm, (-.105, -.1485, n * .003), (.105, .1485, n * .003 + .003), paper,
                Matrix.Translation((x, y, 0)) @ tilt(turn, 'Z'))
    right, up = [(tilt(-2, 'Z') @ Vector(v)) for v in ((1, 0, 0), (0, 1, 0))]
    widths = (.150, .140, .150, .090, .150, .120, .060)
    typed = [(-.075, .100, .060, .012)] + [(-.075, .070 - .022 * i, w, .006) for i, w in enumerate(widths)]
    printed(bm, (0, 0, .009), right, up, [(ink, [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]) for x, y, w, h in typed])
    pipe(bm, [(.050, -.090, .0145), (.086, .045, .0145)], .0055, pen, sides=ROUND)
    pipe(bm, [(.086, .045, .0145), (.092, .068, .0145)], .0062, cap, sides=ROUND)
    save('loose_papers', bm, ['#F6F0DF', '#8E8798', '#2F505B', '#C8553F'])


def side_chair():
    bm = bmesh.new()
    wood, seat = range(2)
    part(bm, add_box, (-.215, -.205, .400), (.215, .205, .442), wood, soft=.008)
    part(bm, loft, [block(.186, .172, .050, .441), block(.202, .188, .060, .456), block(.202, .188, .060, .474),
                    block(.168, .154, .050, .492)], seat, place=Matrix.Translation((0, -.008, 0)))
    lean = tilt(-8, 'X')
    for x in (-.190, .190):
        loft(bm, [[(x + u * r, -.180 + v * r, z) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                  for r, z in ((.014, 0), (.021, .402))], wood)
        loft(bm, [[(x + u * .018, y + v * .018, z) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                  for y, z in ((.232, 0), (.196, .40), (.200, .46), (.262, .90))], wood)
        add_box(bm, (x - .010, -.170, .170), (x + .010, .215, .198), wood)
    add_box(bm, (-.182, .010, .172), (.182, .030, .196), wood)
    crest = [(-.216, .800), (.216, .800), (.222, .888), (.150, .924), (.075, .940), (0, .945), (-.075, .940), (-.150, .924),
             (-.222, .888)]
    back = Matrix.Translation((0, .200, .46)) @ lean @ Matrix.Translation((0, 0, -.46))
    part(bm, panel, crest, -.020, .012, wood, soft=.006, place=back)
    for x in (-.095, 0, .095):
        part(bm, add_box, (x - .024, -.008, .436), (x + .024, .006, .806), wood, place=back)
    save('side_chair', bm, ['#A65A30', '#3F7260'])


if __name__ == '__main__':
    wanted = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for make in (coat_stand, water_cooler, closed_box, open_box, library_steps, log_basket, fire_irons, table_lamp, paper_basket,
                 loose_papers, side_chair):
        if not wanted or make.__name__ in wanted:
            make()
