"""Original family cars, CC0. Run blender -b --python tools/blender/make_sedan.py.

Both cars face north on level ground. The room builder seats the sedan on
the driveway. Each skin, pane, light and lid is a whole island so the room
specs can separate them without cutting any faces.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from make_garage import Model, INK, RUBBER, CHROME, STEEL, CREAM, RED, GOLD

GLASS = '#9CDDEA'
PINK, ORANGE = '#FF8FBA', '#FF832C'
BAY, CARPET = '#554351', '#66465A'


def arch(m, side, front, wagon, paint):
    """One continuous wing. Its lower edge follows the wheel, even at the dent."""
    sign = 1 if front else -1
    start = .875 if front else 1.12
    end = 2.334 if wagon else 2.26
    axle = 1.427 if front else 1.554
    cuts = [(start, .315), (axle - .37, .301)]
    for j in range(1, 16):
        a = j * math.pi / 16
        cuts.append((axle - .37 * math.cos(a), .301 + .392 * math.sin(a)))
    damaged = front and side == -1 and not wagon
    cuts.append((axle + .37, .301))
    if damaged:
        cuts.extend([(1.858,.305), (1.92,.31)])
    cuts += [(end - .22, .315), (end - .082, .328), (end, .39)]
    rows = []
    for t, low in cuts:
        # Turn the corners into the nose and curl down over the bumpers.
        turn = max(0, (t - end + .22) / .22) ** 2
        h = .87 - .044 * (t-start)/(end-start) - .046*turn
        dent = 0
        if damaged:
            dent = .114 * max(0, 1 - abs(t-1.797)/.148)
        w = .948 - .09 * turn
        lip = h - .055 - dent*.52
        rows.append([(side*x, sign*t, z) for x, z in [
            (.667, low), (w-.027, low), (w, low+.031), (w-dent, lip-.047),
            (w-.022-dent, lip), (w-.079-dent, h-dent*.25), (.667, h-.009)]])
    m.rings(paint, rows)
    if damaged:
        # Two tapered ink strokes follow the folds pressed into the metal.
        crease = rows[17]
        m.pipe(INK, [.002,.007,.004], rows[16][4], crease[4], rows[18][5], sides=6)
        m.pipe(INK, [.005,.003,.001], crease[4], crease[3], rows[16][3], sides=6)
    # One dark well behind the tyre, one domed hubcap, and a small painted centre.
    y = sign * axle
    m.rings(INK, [[(side*x, y + .379*math.cos(j*math.pi/16), .285 + .426*math.sin(j*math.pi/16))
                   for j in range(17)] for x in (.649,.747)])
    m.pipe(RUBBER, [.273,.322,.322,.295,.245],
           *[(side*x, y, .322) for x in (.70,.74,.88,.927,.938)], sides=24)
    m.pipe(INK, .197, (side*.928,y,.322), (side*.942,y,.322), sides=24)
    m.pipe(CHROME, [.176,.156,.088], *[(side*x, y, .322) for x in (.941,.957,.966)], sides=24)
    m.pipe(STEEL, .059, (side*.964,y,.322), (side*.969,y,.322), sides=16)


def window(m, colour, side, lower, upper, width, fixed=False):
    m.rings(colour, [[(side*a, y, z) for a,y in [(x-width,lo),(x+width,lo),(x+width,hi),(x-width,hi)]]
                     for x,z,(lo,hi) in [(.846,.854,lower), (.697,1.283 if fixed else 1.265,upper)]])


def flank(m, side, wagon, paint):
    for front in (True, False):
        arch(m, side, front, wagon, paint)
    # Let the waist tuck in above the door handle. A single seam separates adjacent panels.
    m.box(paint, (side*.858,-.12,.32), (.131,2.02,.085))
    m.box(paint, (side*.864,-.164,.601), (.125,.042,.514))
    window(m, INK, side, (-.184,-.144), (-.19,-.141), .018, fixed=True)
    for lo, hi in [(-1.101,-.195),(-.129,.869)]:
        rows = []
        for x,z in [(.921,.366),(.948,.46),(.948,.739),(.931,.813),(.894,.858)]:
            rows.append([(side*a,y,z) for a,y in [(.825,lo),(x,lo),(x,hi),(.825,hi)]])
        m.rings(paint, rows)
        a = max(lo+.034, -1.038 if wagon else -.899)
        b = min(hi, .416)
        window(m, GLASS, side, (lo+.024,hi-.024), (a+.024,b-.024), .003)
        for y,t in [(lo,a),(hi-.026,b-.026)]:
            window(m, paint, side, (y,y+.026), (t,t+.026), .015)
    window(m, paint, side, (.873,1.023), (.420,.52), .032, fixed=True)
    if wagon:
        window(m, paint, side, (-1.201,-1.116), (-1.188,-1.087), .026, fixed=True)
        window(m, GLASS, side, (-2.141,-1.199), (-1.926,-1.185), .003, fixed=True)
        window(m, paint, side, (-2.232,-2.139), (-2.022,-1.921), .033, fixed=True)
        # Quarter window sill, tapered into the hatch pillar.
        m.box(paint, (side*.768,-1.664,.813), (.166,1.09,.086))
        m.rings(paint, [[(side*x,-y,z) for x,y in [(a,r),(b,r),(b,r-.08),(a,r-.08)]]
                        for a,b,r,z in [(.670,.853,2.244,.766),(.670,.855,2.214,.86),
                                        (.684,.727,2.014,1.284)]])
    else:
        window(m, paint, side, (-1.579,-1.116), (-1.059,-.953), .029, fixed=True)
        m.box(GOLD, (side*.944,2.014,.553), (.021,.137,.067))


def cabin(m, wagon, paint):
    m.box(RUBBER, (0,0,.294), (1.612,4.42,.125))
    for y in (1.427,-1.554):
        m.pipe(INK, .071, (-.77,y,.322),(.77,y,.322))
    for side in (-1,1):
        flank(m, side, wagon, paint)
    # The glass meets the posts of both pairs of doors at the same rake.
    for y0,y1 in [(1.009,.497)] + ([] if wagon else [(-1.559,-1.032)]):
        m.rings(GLASS, [[(-w,y-.004,z),(-w,y+.004,z),(w,y+.004,z),(w,y-.004,z)]
                        for y,w,z in [(y0,.838,.846),(y1,.697,1.292)]])
    rear = -2.022 if wagon else -1.059
    # A crowned roof with round shoulders, one broad patch of colour.
    rows = []
    for width, inset, z in [(.706,.01,1.268),(.731,0,1.3),(.704,.028,1.342),
                            (.613,.10,1.376),(.395,.22,1.401)]:
        row = []
        for x,y,turn in [(1,.55-inset,0),(-1,.55-inset,1),(-1,rear+inset,2),(1,rear+inset,3)]:
            for j in range(4):
                angle = (turn + j/3)*math.pi/2
                row.append((x*(width-.145)+.145*math.cos(angle),
                            y + (.145 if y < 0 else -.145) + .145*math.sin(angle), z))
        rows.append(row)
    m.rings(paint, rows)
    if wagon:
        for x in (-.57,.57):
            m.pipe(STEEL, .025, (x,-1.825,1.344), (x,-1.78,1.49),
                   (x,-1.71,1.504), (x,.148,1.504), (x,.226,1.478), (x,.26,1.342))
            m.pipe(STEEL, .019, (x,-.79,1.35), (x,-.79,1.51))
        for y in (-1.721,.147):
            m.pipe(STEEL, .02, (-.571,y,1.504), (.571,y,1.504))
    else:
        m.pipe(INK,.021,(.782,1.103,.83),(.782,1.103,.897))
        m.pipe(INK,.006,(.782,1.103,.89),(.784,1.072,1.2),(.87,.983,1.277),(.831,.87,1.567),sides=6)
        m.pipe(INK,.012,(.831,.872,1.56),(.831,.87,1.582))


def deck(m, paint, start, end, base):
    """Shallow crown, rolled outer lip and a grip just below it."""
    d = 1 if end > 0 else -1
    for side in (-1,1):
        m.pipe(STEEL, .023, (side*.421,start,base-.004), (side*.544,start,base-.004))
    sections = []
    for t,fall in [(0,0),(.41,.009),(.86,.031),(.978,.043),(1,.069)]:
        y = start+(end-start)*t
        z = base-fall
        sections.append([(x,y,z+h) for x,h in [
            (-.662,-.042),(.662,-.042),(.662,-.009),(.601,0),
            (.36,.011),(0,.016),(-.36,.011),(-.601,0),(-.662,-.009)]])
    m.rings(paint, sections)
    m.box(INK, (0,end-d*.021,base-.114), (.232,.047,.022))
    m.box(CHROME, (0,end+d*.003,base-.103), (.192,.022,.021))
    # Recessed liner and pair of ribs visible from below.
    m.box(BAY, (0,(start+end)/2,base-.064), (1.088,abs(end-start)*.65,.04), -d*.036)
    for x in (-.493,.493):
        m.box(paint, (x,(start+end)/2,base-.09), (.047,abs(end-start)*.74,.026), -d*.036)


def engine(m, wagon, paint):
    # Deep well with a bulkhead at each end and liners behind the wheel arches.
    end = 2.334 if wagon else 2.26
    m.box(paint,(0,.955,.593), (1.688,.171,.528))
    m.box(BAY,(0,1.577,.368), (1.352,1.226,.09))
    for s in (-1,1):
        m.box(BAY, (s*.65,1.582,.574), (.055,1.175,.351))
    # Air cleaner on the V, valve covers, plug leads, oil filler, radiator,
    # battery with contrasting terminals and the translucent coolant bottle.
    m.box(BAY,(0,1.53,.495), (.619,.691,.22))
    for s in (-1,1):
        m.box(STEEL,(s*.259,1.54,.605), (.176,.597,.117), -s*.22,'Y')
        for i in range(4):
            y = 1.35+i*.123
            m.pipe('#A5413C',.014,(s*.316,y,.646),(s*.188,y,.703),(s*.056,1.318,.662),sides=6)
    m.pipe(INK,.249,(0,1.566,.599),(0,1.566,.687),sides=24)
    m.pipe(STEEL,[.263,.263,.23], (0,1.566,.682),(0,1.566,.709),(0,1.566,.732),sides=24)
    m.pipe(CHROME,.041,(0,1.566,.726),(0,1.566,.747))
    m.pipe(GOLD,.038,(-.253,1.267,.646),(-.253,1.267,.69))
    m.box(INK,(0,2.082,.542), (1.126,.094,.295))
    m.box(STEEL,(0,2.082,.689), (1.159,.106,.044))
    m.pipe(RUBBER,.042,(.11,1.827,.575),(.191,1.94,.682),(.274,2.075,.654))
    m.pipe(GOLD,.05,(-.31,2.083,.699),(-.31,2.083,.734))
    m.box(INK,(-.48,1.63,.526),(.24,.373,.246))
    m.box(STEEL,(-.481,1.63,.65),(.247,.389,.035))
    for y,c in [(1.494,RED),(1.767,RUBBER)]:
        m.pipe(c,.036,(-.512,y,.66),(-.512,y,.694))
    m.pipe(CREAM,.105,(.491,1.374,.41),(.491,1.374,.646))
    m.pipe('#428DC1',.063,(.491,1.374,.64),(.491,1.374,.691))
    deck(m,paint,1.045,end+.019,.867)


def hatch(m, paint):
    # One slanted liftgate from the roof to the bumper. Its pane, lower
    # panel and two narrow uprights all turn around the same roof hinge.
    def panel(c, x1, x2, bottom, top, depth):
        m.rings(c, [[(x*width, -y+b, z) for x,b in [(x1,0),(x2,0),(x2,depth),(x1,depth)]]
                   for y,z,width in [bottom,top]])
    sill = (2.337,.438,.661)
    belt = (2.211,.849,.661)
    crown = (2.024,1.302,.678)
    panel(paint,-1,1,sill,belt,.059)
    panel(GLASS,-.94,.94,belt,crown,.009)
    for s in (-1,1):
        panel(paint,s*.94,s,belt,crown,.034)
    m.box(paint,(0,-2.013,1.287),(1.363,.04,.038))
    m.box(INK,(0,-2.260,.701),(.304,.054,.064))
    m.box(CHROME,(0,-2.287,.716),(.277,.026,.028))


def cargo(m, wagon, paint):
    # The mat is the real cargo floor. Objects can rest in the well.
    m.box(CARPET, (0,-1.765,.412), (1.336,1.002,.122))
    for s in (-1,1):
        m.box(CARPET, (s*.651,-1.701,.574), (.056,.894,.313))
    if wagon:
        m.box(BAY,(0,-1.329,.636),(1.38,.098,.431))
        m.box(paint,(0,-2.263,.372),(1.562,.111,.121))
        hatch(m,paint)
    else:
        m.box(paint,(0,-1.356,.608),(1.675,.472,.487))
        m.box(paint,(0,-2.215,.545),(1.536,.096,.354))
        deck(m,paint,-1.598,-2.282,.865)
        m.box(CHROME,(0,-2.269,.559),(.386,.021,.176))
        m.box('#F4CC78',(0,-2.283,.559),(.358,.012,.149))


def face(m, wagon, paint):
    end = 2.334 if wagon else 2.26
    m.box(paint,(0,end-.048,.525),(1.66,.104,.39))
    m.box(INK,(0,end+.006,.579),(1.014,.038,.235))
    if wagon:
        for z in (.517,.58,.643):
            m.box('#FFB468',(0,end+.029,z),(1.025,.02,.025))
    else:
        for i in range(-4,5):
            m.box(STEEL,(i*.11,end+.026,.58),(.032,.017,.224))
        m.box(CHROME,(0,end+.034,.586),(1.018,.012,.023))
    for s in (-1,1):
        for x in ([.697] if wagon else [.603,.798]):
            r = .139 if wagon else .095
            m.pipe(INK,r,(s*x,end-.044,.594),(s*x,end+.033,.594),sides=20)
            m.pipe(CREAM,[r-.015,r-.024],(s*x,end+.031,.594),(s*x,end+.054,.594),sides=20)
        if wagon:
            for x in (.37,.688):
                m.box(INK,(s*x,-2.450,.338),(.238,.014,.104))
                m.box(RED,(s*x,-2.457,.338),(.211,.005,.079))
        else:
            m.box(RED,(s*.788,-2.264,.59),(.159,.03,.203))
        # Broad chrome bumpers wrap around each corner in a single sweep.
        reach = .109 if wagon else .104
        lip = .017 if wagon else 0
        m.rings(CHROME,[[(x,s*(end+dy+y),z) for y,z in [
            (-.109,.263),(.064,.263),(reach,.286),(reach,.394),(.08,.421),(-.109,.421)]]
            for x,dy in [(-.964,-.155),(-.935,-.058),(-.842,lip),(-.815,0),(.815,0),(.842,lip),(.935,-.058),(.964,-.155)]])
        if not wagon:
            for x in (-.551,.551):
                m.box(RUBBER,(x,s*(end+.096),.35),(.069,.042,.206))


def make(wagon):
    m = Model('orange_wagon' if wagon else 'pink_sedan')
    paint = ORANGE if wagon else PINK
    cabin(m, wagon, paint)
    engine(m, wagon, paint)
    cargo(m, wagon, paint)
    face(m, wagon, paint)
    m.save()


if __name__ == '__main__':
    make(False)
    make(True)
