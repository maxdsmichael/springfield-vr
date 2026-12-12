"""CC0 models for the hall. Run blender -b --python tools/blender/make_hall.py."""
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_dining import save
from make_hero_models import add_box, lathe, sweep_tube

WOOD = ['#9F492E', '#653347', '#D57839', '#F1AE41', '#FFDB76', '#392638']


def panel(bm, points, front, back, colour):
    """Closed relief in the XZ plane, viewed from the south."""
    a, b = [[bm.verts.new((x, y, z)) for x, z in points] for y in (front, back)]
    bm.faces.new(a).material_index = colour
    bm.faces.new(b).material_index = colour
    for i in range(len(a)):
        bm.faces.new((a[i - 1], a[i], b[i], b[i - 1])).material_index = colour


def disc(bm, centre, radii, colour, sides=20):
    x, y, z = centre
    rx, ry, rz = radii
    panel(bm, [(x + rx * math.cos(i * math.tau / sides), z + rz * math.sin(i * math.tau / sides))
               for i in range(sides)], y - ry, y + ry, colour)


def grandfather():
    bm = bmesh.new()
    for x in (-.175, .175):
        for y in (-.095, .095):
            lathe(bm, [(0, 0), (.041, 0), (.042, .03), (.03, .065), (0, .065)],
                  Vector((x, y, 0)), sides=10, mat_idx=1)
    for width, depth, bottom, top, mat in [
            (.235, .150, .065, .118, 1), (.222, .140, .118, .152, 2),
            (.208, .122, .152, .335, 0), (.225, .142, .335, .37, 1),
            (.21, .139, .37, .395, 2), (.215, .137, 1.318, 1.357, 1),
            (.24, .15, 1.357, 1.405, 2)]:
        add_box(bm, (-width, -depth, bottom), (width, depth, top), mat)
    panel(bm, [(-.10, .243), (0, .31), (.10, .243), (0, .177)], -.135, -.122, 3)

    # Recess the weight chamber. The pendulum swings in front of both weights.
    add_box(bm, (-.173, -.037, .395), (.173, .115, 1.318), 5)
    for sign in [-1, 1]:
        x = sign * .167
        add_box(bm, (x - .018, -.114, .395), (x + .018, .108, 1.318), 0)
        lathe(bm, [(0, 0), (.025, 0), (.025, .04), (.018, .075), (.017, .845),
                   (.024, .87), (.024, .923), (0, .923)], Vector((x, -.118, .395)), sides=12, mat_idx=2)
        x = sign * .081
        h = .85 + sign * .048
        lathe(bm, [(0, h), (.022, h), (.029, h + .017), (.029, h + .20),
                   (.018, h + .222), (.004, h + .232), (.004, 1.318), (0, 1.318)],
              Vector((x, -.072, 0)), sides=12, mat_idx=3)
    arch = [(.217 * math.cos(i * math.pi / 24), 1.69 + .21 * math.sin(i * math.pi / 24))
            for i in range(25)]
    panel(bm, [(-.217, 1.405), (.217, 1.405)] + arch, -.122, .126, 0)
    sweep_tube(bm, [Vector((x, -.121, z)) for x, z in arch], [.018] * len(arch), sides=10,
               ref_normal=Vector((0, 1, 0)), mat_idx=1, cap_start=True, cap_end=True)
    for x, z in [(-.19, 1.79), (0, 1.9), (.19, 1.79)]:
        lathe(bm, [(0, 0), (.024, 0), (.017, .033), (.03, .062), (.028, .077),
                   (0, .11)], Vector((x, 0, z)), sides=12, mat_idx=3)
    disc(bm, (0, -.128, 1.63), (.198, .006, .198), 1, 36)
    disc(bm, (0, -.141, 1.63), (.18, .007, .18), 3, 36)
    for hour in range(12):
        angle = hour * math.pi / 6
        r = .011 if hour % 3 == 0 else .007
        disc(bm, (.163 * math.sin(angle), -.148, 1.63 + .163 * math.cos(angle)), (r, .002, r), 5, 8)
    save('longcase_clock', bm, WOOD)


def console():
    bm = bmesh.new()
    add_box(bm, (-.165, -.47, .724), (.165, .47, .761), 0)
    add_box(bm, (-.161, -.463, .761), (.161, .463, .776), 2)
    add_box(bm, (-.13, -.42, .137), (.13, .42, .165), 2)
    for x in [-.11, .11]:
        for y in [-.389, .389]:
            lathe(bm, [(0, 0), (.025, 0), (.032, .034), (.019, .065), (.02, .13),
                       (.029, .137), (.029, .165), (.02, .19), (.025, .493),
                       (.037, .536), (.03, .58), (0, .58)], Vector((x, y, 0)), sides=12)
    save('entry_console', bm, WOOD)


def aloe():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.062, 0), (.074, .017), (.093, .134), (.103, .134),
               (.103, .161), (.086, .163), (.084, .146), (0, .146)], Vector(), sides=18)
    for f in bm.faces:
        z = f.calc_center_median().z
        f.material_index = 1 if .134 < z and f.calc_center_median().xy.length > .085 else 0
        if abs(z - .146) < .001:
            f.material_index = 2
    for i in range(12):
        angle = i * 2.4
        rot = Matrix.Rotation(angle, 3, 'Z')
        out = .145 - .009 * i
        height = .22 + .018 * i
        # Four faces meet along the fold in each leaf.
        vs = [bm.verts.new(rot @ Vector(v)) for v in
              [(.023, 0, .139), (out, 0, height), (out * .46, -.03, .205),
               (out * .40, 0, .253), (out * .46, .03, .205), (out * .55, 0, .192)]]
        for j in range(4):
            u, v = vs[j + 2], vs[(j + 1) % 4 + 2]
            for end in vs[:2]:
                bm.faces.new((end, u, v)).material_index = 3 + (i + j // 2) % 3
    save('potted_aloe', bm, ['#C44843', '#FF9671', '#613032', '#398449', '#8BC553', '#4EAC65'])


def keys():
    bm = bmesh.new()
    path = [Vector((.024 * math.cos(i * math.tau / 24), .024 * math.sin(i * math.tau / 24), .006))
            for i in range(25)]
    sweep_tube(bm, path, [.003] * len(path), sides=8, cap_start=True, cap_end=True)
    for i, angle in enumerate([-.56, .42]):
        rot = Matrix.Rotation(angle, 4, 'Z')
        for low, high in [((-.013, .017, .002), (.013, .041, .01)),
                          ((-.004, .041, .002), (.004, .086, .01)),
                          ((.004, .074, .002), (.012, .083, .01)),
                          ((.004, .06, .002), (.009, .067, .01))]:
            add_box(bm, low, high, i + 1, rot)
    lathe(bm, [(0, 0), (.021, 0), (.022, .012), (0, .012)], Vector((0, -.04, 0)), sides=14, mat_idx=3)
    save('house_keys', bm, ['#B0C3D7', '#FBC742', '#AFBDCD', '#E43E4A'])


def mail():
    bm = bmesh.new()
    for i in range(3):
        z = i * .007
        add_box(bm, (-.057, -.101, z), (.057, .101, z + .007), i,
                Matrix.Rotation([-.07, .105, 0][i], 4, 'Z'))
    add_box(bm, (.022, -.09, .019), (.047, -.058, .024), 3)
    for y, w in [(.06, .033), (.046, .029), (.032, .036)]:
        add_box(bm, (-.025, y, .019), (w, y + .004, .023), 4)
    save('letters', bm, ['#D59744', '#A9D4DB', '#FFF6CE', '#DF4F55', '#534265'])


def runner():
    bm = bmesh.new()
    lathe(bm, [(0, 0), (.33, 0), (.33, .006), (.308, .006), (.295, .006),
               (.256, .006), (.245, .006), (.213, .006), (0, .006)], Vector(),
          sides=36, scale_xy=(1, 3.24))
    for face in bm.faces:
        p = face.calc_center_median()
        r = math.hypot(p.x, p.y / 3.24)
        face.material_index = (0 if r > .307 else 1 if r > .294 else 2 if r > .255
                               else 1 if r > .244 else 0 if r > .212 else 3)
    save('hall_runner', bm, ['#69426F', '#FFC05B', '#E45E55', '#AE4F72'])


def landscape():
    bm = bmesh.new()
    add_box(bm, (-.43, -.017, -.268), (.43, .017, .268), 0)
    add_box(bm, (-.409, -.023, -.247), (.409, -.017, .247), 1)
    add_box(bm, (-.379, -.026, -.217), (.379, -.023, .217), 2)
    disc(bm, (.199, -.026, .085), (.086, .002, .086), 3)
    panel(bm, [(-.382, -.21), (-.382, -.01), (-.21, .146), (.03, -.045),
               (.122, .052), (.382, -.07), (.382, -.21)], -.03, -.02, 4)
    panel(bm, [(-.385, -.221), (-.385, -.10), (-.145, -.023), (.07, -.077),
               (.289, -.008), (.385, -.01), (.385, -.221)], -.032, -.024, 5)
    panel(bm, [(-.24, -.223), (-.055, -.113), (.20, -.063), (-.024, -.132),
               (-.09, -.223)], -.034, -.027, 6)
    for x, z, h in [(-.29, -.16, .224), (-.131, -.145, .13), (.265, -.175, .253)]:
        panel(bm, [(x - .013, z), (x + .013, z), (x + .013, z + .055),
                   (x + .078, z + .055), (x, z + h), (x - .078, z + .055),
                   (x - .013, z + .055)], -.036, -.029, 7)
    save('valley_print', bm, ['#824333', '#F4AC4B', '#FFAF71', '#FFF193',
                             '#97679F', '#67A46D', '#89D9DA', '#275D5E'])


def sneaker():
    bm = bmesh.new()
    # The upper rolls down into the ankle opening. Each end of a lace meets the tongue.
    rings = []
    for rx, ry, mid, toe, heel in [
            (.128, .048, 0, 0, 0), (.132, .05, 0, .021, .021),
            (.131, .049, 0, .029, .029), (.119, .046, .003, .055, .085),
            (.066, .042, .053, .10, .116), (.048, .033, .061, .098, .112),
            (.044, .028, .061, .048, .05)]:
        ring = []
        for i in range(18):
            a = i * math.tau / 18
            ring.append(bm.verts.new((mid + rx * math.cos(a), ry * math.sin(a),
                                      toe + (heel - toe) * (.5 + .5 * math.cos(a)))))
        rings.append(ring)
    for mat, row, upper in zip([0, 2, 1, 1, 0, 3], rings, rings[1:]):
        for i in range(len(row)):
            bm.faces.new((row[i-1], row[i], upper[i], upper[i-1])).material_index = mat
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1]).material_index = 3
    for x, h in [(-.071, .076), (-.046, .087), (-.021, .097)]:
        sweep_tube(bm, [Vector((x, y, z)) for y, z in [(-.029, .05), (-.021, h),
                    (.021, h), (.029, .05)]], [.005] * 4, sides=6, cap_start=True, cap_end=True)
    save('sneaker', bm, ['#FFF5DA', '#387BC7', '#D74A35', '#24354E'])


if __name__ == '__main__':
    sneaker()
    grandfather()
    console()
    aloe()
    keys()
    mail()
    runner()
    landscape()
