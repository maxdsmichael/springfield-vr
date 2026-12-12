"""The family saloon, an original CC0 model. Run with blender -b --python tools/blender/make_sedan.py."""
import math
import sys
from pathlib import Path

from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from make_garage import Model, INK, RUBBER, CHROME, STEEL, CREAM, RED, GOLD

PINK, LIGHT, SHADE = '#F588AC', '#FFABBF', '#C9567C'
GLASS = '#9CDDEA'


def make():
    m = Model('pink_sedan')
    # Local north is up the drive. The four doors, handles and lamps separate in the room spec.
    m.box(RUBBER, (0, 0, .292), (1.60, 4.39, .134))
    for sign in (-1, 1):
        x = sign*.863
        m.box(SHADE, (x,-.1,.319), (.117,2.08,.112))
        m.box(CHROME, (sign*.927,-.1,.328), (.016,2.08,.025))
        # Squared-off door skins with a turned top lip, and tapered framed glass above the waist.
        for lo, hi in [(-1.116,-.193),(-.135,.87)]:
            m.rings(PINK, [[(x0,lo,z),(x1,lo,z),(x1,hi,z),(x0,hi,z)] for x0,x1,z in [
                (sign*.822,sign*.905,.376), (sign*.822,sign*.943,.482),
                (sign*.811,sign*.929,.8), (sign*.804,sign*.893,.866)]])
            m.box(SHADE, (sign*.942,(lo+hi)/2,.522), (.015,hi-lo-.01,.034))
            m.box(CHROME, (sign*.897,(lo+hi)/2,.861), (.025,hi-lo-.008,.02))
            # Leave the windscreen posts on the body when the framed glass swings out.
            roof_lo, roof_hi = max(lo,-.94), min(hi,.425)
            def pane(paint, bottom, top, width):
                m.rings(paint, [[(a*sign, y, z) for a,y in [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]]
                                for x0,x1,z,y0,y1 in [(.824-width,.824+width,.864,*bottom),
                                                       (.692-width,.692+width,1.263,*top)]])
            pane(GLASS,(lo+.03,hi-.03),(roof_lo+.03,roof_hi-.03),.004)
            for a,b in [(lo,roof_lo),(hi-.035,roof_hi-.035)]:
                pane(PINK,(a,a+.035),(b,b+.035),.018)
            m.box(INK, (sign*.697,(roof_lo+roof_hi)/2,1.262), (.027,roof_hi-roof_lo-.004,.017))
        m.box(SHADE, (sign*.849,-.164,.609), (.102,.057,.493))
        m.pipe(INK, .023, (sign*.814,-.164,.85), (sign*.69,-.164,1.283))
        # The arch has a high inner wall behind the tire and a rolled lip above it.
        for y in (-1.534,1.396):
            m.pipe(INK, .319, (sign*.665,y,.319), (sign*.932,y,.319), sides=20)
            m.pipe(RUBBER, .248, (sign*.922,y,.319), (sign*.94,y,.319), sides=20)
            m.pipe(CHROME,[.184,.162,.124],(sign*.935,y,.319),(sign*.95,y,.319),(sign*.954,y,.319),sides=16)
            m.pipe(STEEL, .101, (sign*.952,y,.319), (sign*.962,y,.319), sides=16)
            m.pipe(CREAM,.043,(sign*.958,y,.319),(sign*.969,y,.319),sides=8)
            pts = [(sign*.912,y+.375*math.cos(i*math.pi/12),.32+.375*math.sin(i*math.pi/12)) for i in range(13)]
            m.pipe(SHADE,.025,*pts,sides=8)
        m.box(PINK, (sign*.866,1.033,.58), (.113,.32,.519))
        m.box(PINK, (sign*.865,2.012,.578), (.131,.521,.47))
        m.box(PINK, (sign*.864,-2.05,.59), (.123,.419,.477))
        # A dent is a crease in the left fender itself, with two tiny folds catching the light.
        for y0,y1 in [(.874,2.205),(-2.221,-1.14)]:
            dent = sign == -1 and y0 > 0
            sections = []
            for t in (0,.30,.56,.69,.83,1):
                y = y0 + t*(y1-y0)
                dip = (.105 if t==.69 else .027 if t==.56 else 0) if dent else 0
                sections.append([(sign*a,y,z) for a,z in [(.695,.66),(.925,.66),(.933-dip,.775),
                                                           (.875-dip,.85-dip*.62),(.695,.837-dip*.27)]])
            m.rings(PINK,sections)
        m.box(RED,(sign*.861,-2.261,.637),(.107,.038,.285))
        m.box(CHROME,(sign*.856,-2.277,.637),(.123,.024,.022))
        m.box(GOLD,(sign*.932,2.116,.526),(.019,.137,.064))
    # A low crown down the bonnet, short rear deck, tapered pillars and broad roof cap.
    for y0,y1 in [(.86,2.278),(-2.28,-1.143)]:
        m.box(PINK,(0,(y0+y1)/2,.537),(1.54,y1-y0-.012,.361))
        m.rings(LIGHT, [[(x,y,z) for x,z in [(-.777,.705),(-.725,h),(-.21,h+.012),(.21,h+.012),(.725,h),(.777,.705)]]
                       for y,h in [(y0,.841 if y0>0 else .797),(y1,.793 if y0>0 else .845)]])
    for y0,y1 in [(1.002,.498),(-1.592,-1.025)]:
        m.rings(GLASS, [[(-w,y-.005,z),(-w,y+.005,z),(w,y+.005,z),(w,y-.005,z)]
                        for y,w,z in [(y0,.805,.843),(y1,.692,1.285)]])
        for sign in (-1,1):
            m.pipe(PINK, .043,(sign*.81,y0,.831),(sign*.693,y1,1.29),sides=8)
            m.rings(PINK,[[(sign*a,b,z) for a,b in [(x-.036,y),(x+.036,y),(x+.036,d),(x-.036,d)]]
                          for z,x,y,d in [(.827,.808,y0, .88 if y0>0 else -1.15),
                                          (1.29,.679,y1, .446 if y0>0 else -.948)]])
    m.rings(PINK, [[(-w+.06,a,z),(w-.06,a,z),(w,a+.06,z),(w,b-.06,z),
                    (w-.06,b,z),(-w+.06,b,z),(-w,b-.06,z),(-w,a+.06,z)]
                   for w,a,b,z in [(.728,-1.073,.55,1.272),(.736,-1.08,.56,1.312),(.641,-.973,.454,1.389)]])
    # Twin round lamps, egg-crate grille, number plate recess and bumper guards.
    m.box(INK,(0,2.28,.594),(.999,.046,.213))
    for i in range(-6,7):
        m.box(STEEL,(i*.074,2.309,.594),(.015,.022,.215))
    for z in (.484,.594,.704):
        m.box(CHROME,(0,2.315,z),(1.02,.028,.021))
    for s in (-1,1):
        m.box(CHROME,(0,s*2.276,.354),(1.91,.148,.142))
        m.box(RUBBER,(0,s*2.345,.35),(1.75,.018,.037))
        m.box(PINK,(0,s*2.264,.24),(1.56,.105,.114))
        for x in (-.54,.54):
            m.box(RUBBER,(x,s*2.345,.359),(.064,.065,.193))
        for i in (.61,.802):
            m.pipe(INK,.102,(i*s,2.231,.61),(i*s,2.298,.61),sides=12)
            m.pipe(CREAM,.084,(i*s,2.296,.61),(i*s,2.319,.61),sides=12)
    m.box(CHROME,(0,-2.286,.568),(.386,.021,.176))
    m.box('#F4CC78',(0,-2.299,.568),(.358,.012,.149))
    m.pipe(INK,.022,(.753,1.042,.84),(.753,1.042,.895))
    m.pipe(STEEL,.006,(.753,1.042,.89),(.754,1.019,1.2),(.84,.933,1.277),(.801,.82,1.567),sides=6)
    m.pipe(INK,.012,(.801,.822,1.562),(.801,.82,1.582))
    # Park on the 34 cm rise across the four metre driveway. Keep tires tangent to the concrete.
    slope = Matrix.Rotation(math.atan(.34/4),3,'X')
    for v in m.bm.verts:
        v.co = slope @ v.co
    low = Vector(min(v.co[i] for v in m.bm.verts) for i in range(3))
    high = Vector(max(v.co[i] for v in m.bm.verts) for i in range(3))
    print("Sedan bounds",low,high,"origin relative to bottom centre",-(low.y+high.y)/2,-low.z)
    m.save()


if __name__ == '__main__':
    make()
