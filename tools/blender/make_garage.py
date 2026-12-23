"""Original CC0 garage and kerbside props. Run Blender in the background with --python tools/blender/make_garage.py.
Put names after "--" to make just those: thrower, lead, mailbox."""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_hero_models import add_box, clear_scene, export_glb, make_mat, sweep_tube

INK, RUBBER, STEEL, CHROME = '#302532', '#453C4C', '#8794A6', '#D6DEE1'
WOOD, RED, GOLD, CREAM = '#D29052', '#C73E42', '#F6B537', '#FFF0C2'
TEAL, BLUE = '#32918A', '#386080'


class Model:
    def __init__(self, name):
        clear_scene()
        self.name = name
        self.bm = bmesh.new()
        self.palette = {}

    def colour(self, paint):
        return self.palette.setdefault(paint, len(self.palette))

    def box(self, paint, centre, size, angle=0, axis='X'):
        h = Vector(size) / 2
        matrix = Matrix.Translation(centre) @ Matrix.Rotation(angle, 4, axis)
        add_box(self.bm, -h, h, self.colour(paint), matrix)

    def pipe(self, paint, radius, *points, sides=10):
        radii = radius if isinstance(radius, list) else [radius] * len(points)
        sweep_tube(self.bm, list(map(Vector, points)), radii, sides, True, True, self.colour(paint))

    def rings(self, paint, rings):
        """Join corresponding corners of convex sections. Both ends have a cap."""
        rings = [[self.bm.verts.new(p) for p in row] for row in rings]
        def face(points):
            self.bm.faces.new(points).material_index = self.colour(paint)
        face(rings[0][::-1])
        for a, b in zip(rings, rings[1:]):
            for i in range(len(a)):
                face([a[i-1], a[i], b[i], b[i-1]])
        face(rings[-1])

    def slab(self, paint, outline, x0, x1):
        """A flat plate with a convex outline of (y, z) points, lying across x."""
        self.rings(paint, [[(x, y, z) for y, z in outline] for x in (x0, x1)])

    def save(self, crease=None):
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))
        mesh = bpy.data.meshes.new(self.name)
        for paint in self.palette:
            mesh.materials.append(make_mat(self.name + paint, paint))
        self.bm.to_mesh(mesh)
        self.bm.free()
        # Preserve the connected islands used by "pieces" selections on the room spec.
        for face in mesh.polygons:
            face.use_smooth = True
        if crease:
            mesh.set_sharp_from_angle(angle=math.radians(crease))
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(self.name, mesh))
        export_glb(self.name + '.glb')


def rack():
    m = Model('yard_rack')
    m.box('#935B3E', (.022, 0, 1.18), (.044, 1.4, .118))
    for y in (-.657, .657, .021):
        m.pipe(STEEL, .014, (.043, y, 1.18), (.049, y, 1.18), sides=6)
    for i, y in enumerate((-.49, -.107, .208, .506)):
        for side in (-1, 1):
            p = y + side * .047
            m.pipe(RUBBER, .011, (.043, p, 1.178), (.139, p, 1.178), (.139, p, 1.20))
            # Flat rubber saddles meet the shoulders of each tool, clear of the shaft.
            m.box(RUBBER, (.078, p, 1.184), (.070, .03, .012))
        start = (0, .035, .105, .22)[i]
        band = (RED, TEAL, BLUE, RED)[i]
        m.pipe(WOOD, .017, (.091, y, start + .08), (.091, y, 1.192))
        m.pipe(band, [.018, .021, .019], (.091, y, start), (.091, y, start + .018), (.091, y, start + .16))
        m.pipe(CREAM, .020, (.091, y, start + .135), (.091, y, start + .147))
        m.pipe(STEEL, [.019, .027], (.091, y, 1.087), (.091, y, 1.198))
        m.box(band, (.091, y, 1.206), (.048, .136, .032))
        if i == 0:
            for k in range(-8, 9):
                f = k / 8
                h = 1.545 - .048 * f*f
                m.pipe(RED, .005, (.091, y+.057*f, 1.218), (.091, y+.188*f, h-.027),
                       (.123, y+.19*f, h), sides=6)
            m.box('#953442', (.09, y, 1.35), (.019, .256, .017))
        elif i == 1:
            m.box(TEAL, (.091, y, 1.224), (.045, .292, .034))
            for k in range(-5, 6):
                m.pipe(STEEL, [.007, .006, .003], (.091, y+k*.027, 1.237), (.1, y+k*.027, 1.299),
                       (.144, y+k*.027, 1.333), sides=6)
        elif i == 2:
            for k in range(-6, 7):
                m.pipe(GOLD if k % 2 else '#DF8F35', [.009, .014, .015],
                       (.091, y+k*.009, 1.217), (.091, y+k*.017, 1.323), (.091, y+k*.019, 1.415), sides=6)
            for z in (1.265, 1.295):
                m.box(BLUE, (.091, y, z), (.042, .244, .014))
        else:
            # A folded scoop with a rolled edge and two raised stiffening ribs.
            m.rings(STEEL, [[(.064, y-w, z), (.064, y+w, z), (x, y+w, z), (x, y-w, z)]
                            for z, w, x in [(1.217, .067, .111), (1.268, .12, .088), (1.48, .118, .076)]])
            for side in (-1, 1):
                m.pipe(CHROME, .007, (.088, y+.043*side, 1.262), (.079, y+.045*side, 1.431))
            m.box(CHROME, (.07, y, 1.484), (.019, .242, .012))
    m.save()


def blower():
    m = Model('leaf_blower')
    # Points east on its shelf. The handle is hollow with a trigger just under the grip.
    m.pipe('#E46330', [.115, .14, .14, .115], (-.36,0,.16), (-.345,0,.16),
           (-.19,0,.16), (-.172,0,.16), sides=18)
    m.pipe(INK, .097, (-.372,0,.16), (-.357,0,.16), sides=16)
    for i in range(-3,4):
        span = math.sqrt(.086**2 - (.022*i)**2)
        m.box(STEEL, (-.373,0,.16+.022*i), (.01,span*2,.009))
    m.box(RUBBER, (-.26,0,.022), (.18,.18,.044))
    m.pipe(GOLD, .019, (-.34,0,.213), (-.34,0,.362), (-.316,0,.383), (-.159,0,.383), (-.132,0,.36), (-.132,0,.16))
    m.pipe(INK, .021, (-.305,0,.383), (-.177,0,.383))
    m.box(RED, (-.192,0,.35), (.046,.025,.026), -.2, 'Y')
    m.pipe('#ED813D', [.099,.099,.069], (-.225,0,.132), (-.139,0,.132), (-.047,0,.132))
    m.pipe(RUBBER, [.068,.064,.047,.044], (-.052,0,.132), (.03,0,.132), (.395,0,.132), (.526,0,.132), sides=14)
    for x in (-.041, -.018, .006, .03, .403):
        m.pipe(INK, .071 if x<.1 else .05, (x,0,.132), (x+.01,0,.132), sides=14)
    m.pipe('#140F20', .038, (.524,0,.132), (.528,0,.132))
    m.save()


def thrower():
    m = Model('snow_thrower')
    # A little red pickup as the engine cover. Keep the chute on the nose,
    # the open intake and both grips at their measured working positions.
    m.box(RED, (0, .02, .175), (.408,.42,.196))
    m.box(RED, (0, .026, .35), (.43,.388,.20))
    m.box('#E65345', (0,-.105,.456), (.426,.135,.027))
    m.box(CHROME, (0,-.176,.328), (.446,.022,.037))
    m.box(INK, (0,-.17,.394), (.415,.017,.084))
    for i in range(3):
        m.box(STEEL, (0,-.181,.371+i*.023), (.233,.01,.009))
    m.box(CHROME, (0,.225,.267), (.43,.027,.033))
    m.box('#952F3B', (0,.222,.344), (.325,.011,.103))
    # Sloping windshield, thick pillars and a rear window for the operator.
    m.rings('#96DDE7', [[(-w,a,z),(w,a,z),(w,b,z),(-w,b,z)]
                        for w,a,b,z in [(.19,-.044,.212,.449),(.168,.012,.197,.595)]])
    for d in (-1,1):
        m.pipe(RED,.015,(d*.188,-.046,.448),(d*.166,.013,.6),sides=6)
        m.pipe(RED,.019,(d*.188,.211,.45),(d*.166,.196,.6),sides=6)
        m.box(CREAM,(d*.161,-.183,.395),(.066,.02,.057))
        m.box(GOLD,(d*.193,.223,.391),(.031,.014,.067))
        m.box(CHROME,(d*.217,.149,.426),(.012,.052,.012))
        m.pipe(INK,.007,(d*.19,-.004,.482),(d*.241,-.032,.522),sides=6)
        m.box(RUBBER,(d*.246,-.027,.525),(.047,.023,.059))
        m.box(CHROME,(d*.246,-.014,.525),(.038,.005,.048))
    m.box(RED,(0,.097,.602),(.39,.236,.028))
    m.pipe(INK,.052,(0,.112,.615),(0,.112,.634))
    m.pipe('#FF8F18',[.043,.039,.031],(0,.112,.634),(0,.112,.69),(0,.112,.697))
    m.box(CREAM,(0,.156,.662),(.013,.004,.033))
    for d in (-1,1):
        x = d*.235
        m.pipe(INK,.127,(d*.185,.07,.127),(d*.277,.07,.127),sides=16)
        m.pipe(GOLD,.073,(d*.272,.07,.127),(d*.285,.07,.127),sides=12)
        m.pipe(STEEL,.028,(d*.284,.07,.127),(d*.293,.07,.127),sides=6)
        m.pipe(STEEL,.016,(d*.169,.088,.18),(d*.169,.38,.79),(d*.213,.49,.93))
        m.box(GOLD, (d*.255,-.298,.153), (.026,.277,.288))
        # Rolled plow wings wrap round the auger instead of hiding it.
        m.rings(GOLD, [[(d*.266,y,z),(d*.289,y-.026,z),(d*.289,y-.002,z),(d*.266,y+.024,z)]
                       for y,z in [(-.436,.014),(-.389,.115),(-.389,.22),(-.436,.309)]])
        m.pipe(INK,.011,(d*.277,-.418,.278),(d*.277,-.418,.432),sides=6)
        m.pipe('#F66931',.012,(d*.277,-.418,.428),(d*.277,-.418,.466),sides=6)
    m.pipe(RUBBER,.022,(-.216,.49,.93),(.216,.49,.93))
    m.pipe(GOLD,.009,(-.19,.45,.891),(-.158,.493,.975),(.158,.493,.975),(.19,.45,.891))
    m.box(GOLD, (0,-.257,.308), (.537,.192,.056))
    m.box(INK, (0,-.18,.156), (.508,.022,.265))
    m.box(STEEL, (0,-.336,.026), (.53,.244,.025))
    m.pipe(RUBBER, .024, (-.253,-.318,.155), (.253,-.318,.155))
    for d in (-1,1):
        for i in range(18):
            t = i*math.pi/6
            x = d*.012*i
            m.pipe(STEEL,.013,(x,-.318+.094*math.sin(t),.155+.094*math.cos(t)),
                   (x+.012*d,-.318+.094*math.sin(t+math.pi/6),.155+.094*math.cos(t+math.pi/6)), sides=6)
        for x in (.05,.19):
            m.box(STEEL,(d*x,-.318,.155),(.014,.02,.202), .37 if x==.05 else -.55)
    m.pipe(INK,.09,(0,-.236,.321),(0,-.236,.38))
    m.pipe(RED,[.079,.069,.068,.084],(0,-.236,.36),(0,-.236,.522),(-.05,-.236,.605),(-.172,-.236,.66))
    m.pipe(INK,.073,(-.168,-.236,.66),(-.177,-.236,.664))
    m.save()


def supplies():
    m = Model('paint_tin')
    m.pipe(TEAL, .085, (0,0,.006), (0,0,.204), sides=18)
    for z in (.0, .2):
        m.pipe(CHROME, .09, (0,0,z), (0,0,z+.012), sides=18)
    m.pipe(CREAM,.078,(0,0,.21),(0,0,.214),sides=18)
    m.pipe(CREAM,.088,(0,0,.045),(0,0,.137),sides=18)
    m.pipe('#DE8AA3', .0885, (0,0,.145), (0,0,.198), sides=18)
    for d in (-1,1):
        m.pipe(STEEL,.014,(0,d*.082,.167),(0,d*.096,.167))
    m.pipe(STEEL,.004,(0,-.093,.167),(.077,-.093,.077),(.099,-.058,.058),
           (.099,.058,.058),(.077,.093,.077),(0,.093,.167),sides=6)
    m.pipe(INK,.009,(.099,-.049,.058),(.099,.049,.058))
    m.save()


def bench():
    # One position is empty. The little spring clip is still on the rail.
    m = Model('socket_strip')
    m.box(INK,(0,0,.007),(.064,.333,.014))
    for i in range(8):
        y = (i-3.5)*.041
        m.box(RED,(0,y,.016),(.015,.015,.017))
        if i != 4:
            r = .010 + .001*i
            m.pipe(CHROME,r,(0,y,.014),(0,y,.051),sides=12)
            m.pipe(INK,r*.67,(0,y,.049),(0,y,.052),sides=6)
    m.save()
    # A conspicuously hand-built rack. Uneven ends and slopes, with one nail bent over.
    m = Model('crooked_rack')
    m.box(WOOD,(0,0,.012),(.137,.426,.024))
    for y, a, h in [(-.184,.084,.277),(.186,-.062,.329)]:
        m.box('#AB6537',(0,y,h/2+.012),(.134,.026,h),a)
        m.pipe(STEEL,.006,(-.07,y,.114),(-.055,y,.114),sides=6)
    m.box(WOOD,(0,0,.144),(.122,.39,.022),.104)
    m.box(WOOD,(0,0,.275),(.148,.454,.023),-.12)
    m.box('#AF6A39',(-.064,0,.058),(.012,.363,.024),-.056)
    m.pipe(STEEL,.003,(-.048,.119,.254),(-.048,.119,.286),(-.048,.13,.296),sides=6)
    m.save()


def lead():
    """A long lead gathered by hand: one cable, wound five times round and tied with a strap.
    The wall is at x = 0. The hook stays on it when the coil comes off."""
    m = Model('extension_lead')
    m.box(STEEL, (-.004, 0, .232), (.008, .052, .105))
    for z in (.2, .264):
        m.pipe(CHROME, .007, (-.006, 0, z), (-.012, 0, z), sides=8)
    m.pipe(STEEL, .008, (-.004, 0, .225), (-.115, 0, .225), (-.127, 0, .232), (-.131, 0, .254), sides=8)
    # No two turns drop as far or spread as wide. The strap draws them together on one side.
    across = (.196, .221, .203, .228, .210, .216)
    drop = (.437, .478, .455, .497, .446, .470)
    tie = math.radians(112)
    points = []
    steps = 26
    for n in range(5 * steps + 1):
        turn, a = n / steps, tie + n * math.tau / steps
        i, f = min(int(turn), 4), turn - min(int(turn), 4)
        loose = 1 - math.exp(-(math.remainder(a - tie, math.tau) / .55) ** 2)
        w, d = (.212 + (row[i] + (row[i+1] - row[i]) * f - .212) * loose if row is across
                else row[i] + (row[i+1] - row[i]) * f for row in (across, drop))
        d = .466 + (d - .466) * loose
        # Weight pulls the round of the coil down, so it is narrower over the hook.
        y = w * math.sin(a) * (1 - .13 * math.cos(a))
        points.append((-.030 - .0165 * turn - .005 * math.sin(2 * a + i) * loose, y,
                       .241 - d * (1 - math.cos(a)) / 2))
    m.pipe('#EB702A', .0082, *points, sides=8)
    y, z = points[0][1:]
    # The strap is a band round the bundle, square to the cable, and the cable passes through it.
    down = (Vector(points[1]) - Vector(points[0])) * Vector((0, 1, 1))
    down.normalize()
    across_it, middle = Vector((0, -down.z, down.y)), Vector((-.0713, y, z))
    def loop(grow, along):
        w, d, r = .0535 + grow, .0128 + grow, .007 + grow
        return [m.bm.verts.new(middle + down * along + Vector((sx * (w - r) + r * math.cos(t), 0, 0))
                               + across_it * (sy * (d - r) + r * math.sin(t)))
                for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1)))
                for t in ((q + k / 4) * math.pi / 2 for k in range(5))]
    loops = [loop(0, -.015), loop(.0025, -.015), loop(.0025, .015), loop(0, .015)]
    for a, b in zip(loops, loops[1:] + loops[:1]):
        for i in range(len(a)):
            m.bm.faces.new((a[i-1], a[i], b[i], b[i-1])).material_index = m.colour(GOLD)
    tilt = math.atan2(down.y, -down.z)
    m.box(INK, middle + Vector((-.0572, 0, 0)), (.004, .021, .02), tilt)
    m.box(GOLD, middle + Vector((-.0594, 0, 0)), (.0016, .013, .03), tilt)   # its loose end, through the buckle
    # Both ends hang out of the strap. The plug end is longer.
    out = Vector((0, y, z)) + down * .022
    m.pipe('#EB702A', .0082, (-.045, y, z), (-.045, out.y, out.z), (-.048, y+.012, z-.06), (-.05, y+.036, z-.13), (-.05, y+.034, z-.19), (-.05, y+.026, z-.255))
    m.pipe(INK, [.012, .02, .021, .017], (-.05, y+.025, z-.240), (-.05, y+.024, z-.260), (-.05, y+.022, z-.290), (-.05, y+.021, z-.307), sides=10)
    for d in (-1, 1):
        m.box(CHROME, (-.05, y+.021+d*.008, z-.319), (.008, .003, .026))
    m.pipe('#EB702A', .0082, (-.098, y, z), (-.098, out.y, out.z), (-.1, y-.018, z-.045), (-.1, y-.036, z-.08), (-.1, y-.05, z-.12))
    m.pipe(INK, [.012, .021, .023, .022], (-.1, y-.048, z-.112), (-.1, y-.052, z-.134), (-.1, y-.057, z-.169), (-.1, y-.059, z-.186), sides=10)
    m.save(40)


def mailbox():
    """A kerbside box of pressed steel. The street is toward -y. x, y are measured from its post."""
    m = Model('mailbox')
    shell, edge, inside = '#8C9BAC', '#C3CFD8', '#48525E'
    timber, red = '#8A5A2B', '#E03C31'

    def arch(w, low, spring, rise, n=14):
        """Straight sides up to `spring`, then half round."""
        return [(-w, low)] + [(-w * math.cos(k * math.pi / n), spring + rise * math.sin(k * math.pi / n))
                              for k in range(n + 1)] + [(w, low)]

    # The board and its two braces are timber, and sound like it.
    m.rings(timber, [[(-w, -d, z), (w, -d, z), (w, d, z), (-w, d, z)] for w, d, z in
                     ((.113, .21, .960), (.118, .215, .965), (.118, .215, .980), (.113, .21, .985))])
    for side in (-1, 1):
        a, b = Vector((0, side * .036, .752)), Vector((0, side * .176, .95))
        m.box(timber, (a + b) / 2, (.044, .034, (b - a).length), -math.atan2(b.y - a.y, b.z - a.z))

    # One hollow skin, so the paper shows in it. A rolled wire stiffens each end.
    front, back = -.226, .236
    outer, inner = arch(.115, .986, 1.099, .115), arch(.109, .993, 1.099, .109)
    def ring(outline, y):
        return [m.bm.verts.new((x, y, z)) for x, z in outline]
    def skin(paint, a, b):
        for i in range(len(a)):
            m.bm.faces.new((a[i-1], a[i], b[i], b[i-1])).material_index = m.colour(paint)
    mouth, end = ring(outer, front), ring(outer, back)
    lining, deep = ring(inner, front), ring(inner, back - .006)
    skin(shell, mouth, end)
    skin(edge, lining, mouth)
    skin(inside, deep, lining)
    m.bm.faces.new(end).material_index = m.colour(shell)
    m.bm.faces.new(deep).material_index = m.colour(inside)
    for y, r in ((front - .0015, .0068), (back - .004, .006)):
        m.pipe(edge, r, *[(x, y, z) for x, z in arch(.1155, .990, 1.099, .1155)], sides=8)
    # The hinge knuckles under the door, and the catch its latch springs over.
    for side in (-1, 1):
        m.pipe(edge, .0055, (side * .062, -.2335, .9865), (side * .094, -.2335, .9865), sides=8)
    m.pipe(edge, [.009, .0105, .006], (0, -.196, 1.208), (0, -.196, 1.2225), (0, -.196, 1.2275), sides=10)

    # The door is a shallow pan with a rolled rim and a pressed panel. A springy tab at the top is
    # both the latch and what a hand pulls.
    def leaf(paint, w, low, spring, y0, y1):
        m.rings(paint, [[(x, y, z) for x, z in arch(w, low, spring, w)] for y in (y0, y1)])
    leaf(shell, .1075, .994, 1.099, -.2350, -.2445)
    leaf(shell, .1050, .9965, 1.099, -.2245, -.2360)   # its lip goes inside the mouth, so no slit is left
    rim = arch(.1075, .999, 1.099, .1075)
    m.pipe(edge, .006, *[(x, -.2410, z) for x, z in rim + rim[:1]], sides=8)
    leaf('#9DABBA', .076, 1.026, 1.093, -.2430, -.2490)
    m.box(edge, (0, -.2495, 1.190), (.036, .007, .046))
    m.box(edge, (0, -.2600, 1.2085), (.036, .026, .006), .32)

    # The flag turns on a rivet through the side.
    def rounded(y0, y1, z0, z1, r):
        return [(y + r * math.cos(t), z + r * math.sin(t))
                for y, z, q in ((y1-r, z1-r, 0), (y0+r, z1-r, 1), (y0+r, z0+r, 2), (y1-r, z0+r, 3))
                for t in ((q + k / 3) * math.pi / 2 for k in range(4))]
    m.slab(red, rounded(-.1375, -.1125, 1.066, 1.262, .0115), .1255, .1305)
    m.slab(red, rounded(-.1385, -.046, 1.206, 1.264, .016), .1245, .1325)
    m.pipe(edge, .0065, (.111, -.125, 1.08), (.1335, -.125, 1.08), sides=10)
    m.pipe(edge, [.0125, .0125, .008], (.1118, -.125, 1.08), (.1222, -.125, 1.08), (.1238, -.125, 1.08), sides=12)
    m.pipe(edge, [.0115, .0105, .006], (.1312, -.125, 1.08), (.1345, -.125, 1.08), (.1365, -.125, 1.08), sides=12)
    m.save(40)


if __name__ == '__main__':
    only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for build in (rack, blower, thrower, supplies, bench, lead, mailbox):
        if not only or build.__name__ in only:
            build()
