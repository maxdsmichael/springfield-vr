"""CC0 utility room and family games. Run blender -b --python tools/blender/make_basement.py."""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_dining import save
from make_hall import disc, panel
from make_hero_models import add_box, lathe, sweep_tube


def pipe(bm, points, radius, mat, sides=10):
    sweep_tube(bm, [Vector(p) for p in points], [radius] * len(points), sides=sides,
               cap_start=True, cap_end=True, mat_idx=mat)


def tub():
    bm = bmesh.new()
    for x in [-.315, .315]:
        for y in [-.245, .245]:
            add_box(bm, (x - .026, y - .025, .02), (x + .026, y + .025, .542), 1)
            add_box(bm, (x - .029, y - .03, 0), (x + .029, y + .03, .035), 2)
    # One thick casting with a rolled rim and a full-depth basin.
    rings = []
    for x, front, back, z in [(.35, -.27, .275, .54), (.37, -.29, .295, .856),
                              (.39, -.31, .31, .856), (.39, -.31, .31, .90),
                              (.32, -.25, .17, .9), (.32, -.25, .17, .59)]:
        rings.append([bm.verts.new((a, b, z)) for a, b in
                      [(-x, front), (x, front), (x, back), (-x, back)]])
    for low, high in zip(rings, rings[1:]):
        for i in range(4):
            bm.faces.new((low[i-1], low[i], high[i], high[i-1]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1]).material_index = 3
    lathe(bm, [(0, .59), (.037, .59), (.037, .595), (0, .595)], Vector(), sides=14, mat_idx=2)
    pipe(bm, [(0, 0, .54), (0, 0, .29), (0, .04, .25), (0, .101, .25),
              (0, .146, .29), (0, .146, .35), (0, .18, .389), (0, .31, .389)], .036, 1)
    pipe(bm, [(0, .24, .90), (0, .24, 1.144), (0, .215, 1.2), (0, .17, 1.23),
              (0, .045, 1.23), (0, .005, 1.204), (0, -.02, 1.16), (0, -.02, 1.126)], .019, 1)
    for x in [-.151, .151]:
        pipe(bm, [(x, .24, .9), (x, .24, .947)], .028, 1)
    save('utility_tub', bm, ['#BBC9C9', '#8FA3B0', '#3D455A', '#95B3B8'])


def detergent():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.076, 0), (.092, .02), (.092, .178), (.082, .194),
               (.063, .22), (.037, .252), (.037, .267), (.045, .269), (.045, .32),
               (.042, .325), (0, .325)], Vector(), sides=16, scale_xy=(1, .69))
    for f in bm.faces:
        f.material_index = int(f.calc_center_median().z > .266)
    pipe(bm, [(.026, 0, .241), (.105, 0, .241), (.123, 0, .21),
              (.123, 0, .124), (.077, 0, .103)], .015, 0)
    disc(bm, (0, -.064, .109), (.068, .009, .058), 2)
    for x, z, r in [(-.018, .098, .025), (.023, .126, .019), (-.017, .145, .01)]:
        disc(bm, (x, -.073, z), (r, .004, r), 3, 12)
    save('soap_jug', bm, ['#EC6042', '#3863A1', '#FFE263', '#FBFFEB'])


def basket():
    bm = bmesh.new()
    add_box(bm, (-.27, -.18, 0), (.27, .18, .024), 1)
    # Real open slots on all four sides, with a broad top lip.
    for angle, length, across, count in [(0, .54, .17, 10), (math.pi / 2, .32, .26, 6)]:
        turn = Matrix.Rotation(angle, 4, 'Z')
        for side in [-across, across]:
            for i in range(count + 1):
                x = (i / count - .5) * (length - .022)
                add_box(bm, (x - .011, side - .01, .024), (x + .011, side + .01, .235), 0, turn)
            add_box(bm, (-length/2 + .005, side - .013, .112), (length/2 - .005, side + .013, .132), 1, turn)
            add_box(bm, (-length/2, side - .016, .235), (length/2, side + .016, .271), 1, turn)
    save('wash_basket', bm, ['#62CECE', '#328A9F'])


def linen():
    bm = bmesh.new()
    for i, off in enumerate([0, .014, -.008]):
        z = .035 + i * .07
        # A rounded fold on one side, two narrower lips on the other.
        points = [(-.143, -.035), (.144, -.035), (.165, -.022), (.17, 0), (.165, .022),
                  (.144, .035), (-.143, .035), (-.158, .021), (-.154, .009), (-.13, 0),
                  (-.154, -.009), (-.158, -.021)]
        panel(bm, [(x + off, z + dz) for x, dz in points], -.119 + off, .119 + off, i)
    save('folded_towels', bm, ['#F6986E', '#FFE08B', '#8FDAD5'])


def tank():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.259, 0), (.285, .035), (.285, .119), (.295, .14), (.295, 1.38),
               (.306, 1.402), (.306, 1.437), (.282, 1.453), (.07, 1.453),
               (.07, 1.502), (.052, 1.53), (.052, 1.84), (.07, 1.86),
               (.07, 1.9), (0, 1.9)], Vector(), sides=28)
    for f in bm.faces:
        p = f.calc_center_median()
        if p.z < .14 or p.z > 1.38:
            f.material_index = 1
    for x, mat in [(-.161, 2), (.161, 3)]:
        pipe(bm, [(x, 0, 1.45), (x, 0, 1.65), (x, .047, 1.71), (x, .36, 1.71)], .025, 4)
        pipe(bm, [(x, 0, 1.455), (x, 0, 1.531)], .041, mat)
    add_box(bm, (-.112, -.305, .088), (.112, -.25, .336), 1)
    for z in [.149, .202, .255]:
        add_box(bm, (-.077, -.313, z), (.077, -.304, z + .021), 5)
    disc(bm, (0, -.307, 1.074), (.097, .025, .097), 1)
    disc(bm, (0, -.336, 1.074), (.082, .006, .082), 6)
    panel(bm, [(-.011, 1.069), (.009, 1.065), (.043, 1.125)], -.347, -.34, 2)
    disc(bm, (0, -.346, 1.074), (.014, .006, .014), 5, 10)
    save('hot_water_tank', bm, ['#A6C9D3', '#596879', '#DB4B38', '#426CC6',
                               '#B87042', '#302F46', '#FFF0BA'])


def rack():
    bm = bmesh.new()
    for x in [-.937, .937]:
        for y in [-.207, .207]:
            add_box(bm, (x - .022, y - .022, 0), (x + .022, y + .022, 1.84), 0)
        for z in [.535, 1.015, 1.491]:
            add_box(bm, (x - .019, -.202, z), (x + .019, .202, z + .038), 0)
    for z in [.15, .635, 1.11, 1.585]:
        add_box(bm, (-.916, -.224, z - .046), (.916, .224, z), 1)
        add_box(bm, (-.915, -.229, z - .036), (.915, -.222, z - .024), 2)
    for sign in [-1, 1]:
        pipe(bm, [(sign * .93, .197, .13), (-sign * .93, .197, 1.68)], .012, 0, sides=6)
    save('storage_shelves', bm, ['#394963', '#BE7953', '#F7B558'])


def tote():
    bm = bmesh.new()
    add_box(bm, (-.268, -.165, 0), (.268, .165, .291), 0)
    add_box(bm, (-.281, -.178, .291), (.281, .178, .333), 1)
    add_box(bm, (-.078, -.17, .137), (.078, -.162, .218), 2)
    for x in [-.183, .183]:
        add_box(bm, (x - .025, -.186, .24), (x + .025, -.163, .321), 3)
    for z, w in [(.19, .046), (.167, .026)]:
        add_box(bm, (-.053, -.173, z), (w, -.168, z + .008), 3)
    save('storage_tote', bm, ['#2E979E', '#63C7B9', '#FFE5B2', '#343852'])


def stool():
    bm = bmesh.new()
    for i in range(4):
        turn = Matrix.Rotation(math.pi / 2 * i, 3, 'Z')
        pipe(bm, [turn @ Vector((.157, 0, 0)), turn @ Vector((.117, 0, .54))], .021, 0)
    lathe(bm, [(.13, .18), (.157, .18), (.157, .203), (.13, .203), (.13, .18)],
          Vector(), sides=20)
    lathe(bm, [(0, .525), (.161, .525), (.175, .54), (.175, .59), (.167, .602), (0, .602)],
          Vector(), sides=24, mat_idx=1)
    save('shop_stool', bm, ['#555970', '#C0473B'])


def work_light():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.109, 0), (.11, .027), (.062, .046), (.027, .051), (0, .051)],
          Vector(), sides=18)
    pipe(bm, [(0, 0, .045), (-.074, 0, .26), (-.042, 0, .34),
              (.014, 0, .382), (.106, 0, .386), (.17, 0, .352), (.17, 0, .31)], .015, 1)
    lathe(bm, [(0, .32), (.033, .32), (.055, .29), (.101, .222),
               (.098, .215), (.088, .215), (.035, .28), (0, .28)], Vector((.17, 0, 0)), sides=20)
    save('work_light', bm, ['#DD5433', '#30354D'])


def keg():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.225, 0), (.225, .035), (.24, .13), (.251, .18),
               (.255, .316), (.251, .45), (.24, .50), (.225, .598), (.225, .64),
               (.205, .64), (.205, .616), (0, .616)], Vector(), sides=18)
    for f in bm.faces:
        p = f.calc_center_median()
        if p.z < .035 or p.z > .596 and p.xy.length > .205 or .13 < p.z < .18 or .449 < p.z < .5:
            f.material_index = 1
        elif int((math.atan2(p.y, p.x) + math.pi) * 18 / math.tau) % 2:
            f.material_index = 2
    lathe(bm, [(0, .616), (.048, .616), (.048, .643), (0, .643)], Vector((0, -.076, 0)), sides=10)
    save('oak_keg', bm, ['#B97032', '#4F5060', '#D38D40'])


def pins():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.032, 0), (.046, .022), (.058, .08), (.056, .123),
               (.04, .166), (.023, .211), (.022, .229), (.022, .24), (.026, .253),
               (.035, .273), (.036, .296), (.022, .317), (0, .324)], Vector(), sides=14)
    for f in bm.faces:
        if .211 < f.calc_center_median().z < .229 or .24 < f.calc_center_median().z < .253:
            f.material_index = 1
    save('practice_pin', bm, ['#FFF6DE', '#E94337'])

    bm = bmesh.new()
    # Colour three patches of the ball itself. The outer hull stays round as it rolls.
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=.107)
    for f in bm.faces:
        p = f.calc_center_median()
        if p.z > .045 and any(math.hypot(p.x - x, p.y - y) < .014 for x, y in
                              [(-.023, -.037), (.023, -.037), (0, -.078)]):
            f.material_index = 1
    save('practice_ball', bm, ['#79358B', '#211D37'])


def mat():
    bm = bmesh.new()
    # The border and aiming marks are part of the surface, with no raised edge.
    xs = [-.61, -.575, -.526, -.516, -.31, -.1, .1, .31, .516, .526, .575, .61]
    rows = [[bm.verts.new((x, y, z)) for x in xs] for y, z in
            [(-1.55, 0), (-1.55, .005), (.86, .005), (.885, .005), (1.55, .005), (1.55, 0)]]
    for j, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(len(xs)-1):
            mat = [0, 1, 0, 2, 3, 2, 3, 2, 0, 1, 0][i]
            bm.faces.new((a[i], a[i+1], b[i+1], b[i])).material_index = 0 if j == 2 else mat
    for i in range(len(xs)-1):
        bm.faces.new((rows[0][i], rows[0][i+1], rows[-1][i+1], rows[-1][i]))
    for i in [0, -1]:
        bm.faces.new([a[i] for a in rows])
    save('practice_mat', bm, ['#8B3A3C', '#EF6148', '#D58C51', '#E8AA60'])


def crate():
    bm = bmesh.new()
    add_box(bm, (-.24, -.15, 0), (.24, .15, .023))
    for side in [-1, 1]:
        x, y = .23 * side, .14 * side
        add_box(bm, (x - .01, -.13, .023), (x + .01, .13, .212))
        for z in [.023, .118]:
            add_box(bm, (-.24, y - .01, z), (.24, y + .01, z + .08), 1)
    for x in [-.16, -.053, .053, .16]:
        for y in [-.06, .06]:
            lathe(bm, [(0, .022), (.043, .022), (.042, .189), (.037, .224),
                       (.017, .255), (.015, .315), (.02, .317), (.019, .331), (0, .331)],
                  Vector((x, y, 0)), sides=10, mat_idx=2)
    for f in bm.faces:
        if f.calc_center_median().z > .316:
            f.material_index = 3
    save('bottle_crate', bm, ['#894329', '#CB743D', '#632E29', '#FFCA43'])


def sign():
    bm = bmesh.new()
    disc(bm, (0, 0, 0), (.58, .022, .30), 0, 32)
    disc(bm, (0, -.025, 0), (.549, .007, .268), 1, 32)
    star = [((.26 if i % 2 == 0 else .12) * math.cos(math.pi * i / 9) - .16,
             (.228 if i % 2 == 0 else .115) * math.sin(math.pi * i / 9)) for i in range(18)]
    panel(bm, star, -.038, -.03, 2)
    for i, angle in enumerate([.54, -.5, .05]):
        x, z = [-.196, .136, -.034][i], [-.022, -.023, .038][i]
        y = -.044 - i * .007
        curve = [(.03, -.158), (.049, -.133), (.055, -.067), (.022, .028),
                 (.022, .069), (.036, .113), (.025, .148), (0, .156)]
        def turn(p):
            u, v = p
            return x + u * math.cos(angle) - v * math.sin(angle), z + u * math.sin(angle) + v * math.cos(angle)
        panel(bm, [turn(v) for v in curve + [(-u, v) for u, v in reversed(curve[:-1])]], y, -.029 + i * .002, 3)
        panel(bm, [turn(v) for v in [(-.024, .035), (.024, .035), (.024, .056), (-.024, .056)]], y - .003, y + .002, 0)
    disc(bm, (.184, -.051, -.064), (.134, .024, .134), 4)
    for x, z in [(.123, -.037), (.171, -.024), (.161, -.082)]:
        disc(bm, (x, -.076, z), (.015, .003, .015), 5, 10)
    save('bowling_sign', bm, ['#E14F3C', '#439AAB', '#FFC63B', '#FFFADE', '#713876', '#291D39'])


def joists():
    bm = bmesh.new()
    # Leave the centre beam, duct and stair opening clear.
    for i in range(10):
        x = i * .891
        for a, b in [(0, 2.25), (2.37, 3.99)]:
            add_box(bm, (x, a, 0), (x + .079, b, .128))
    save('cellar_joists', bm, ['#92512F'])


if __name__ == '__main__':
    joists()
    crate()
    sign()
    tub()
    detergent()
    basket()
    linen()
    tank()
    rack()
    tote()
    stool()
    work_light()
    keg()
    pins()
    mat()
