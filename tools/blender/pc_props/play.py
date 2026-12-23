"""Balls, pins and toys."""
from math import cos, radians, sin

from mathutils import Vector

from . import draw
from .kit import Prop


@draw('practice_ball')
def bowling_ball(p: Prop):
    """A polished ball with three real finger holes, each with an eased lip."""
    r = p.size.x / 2
    if 'colour' in p.prop:                    # a painted one is a child's rubber ball: a moulded seam and the valve
        p.turn(p.mid, [(0, -r), *[(cos(a) * (r - .9 * max(0, 1 - abs(a) / .035)), sin(a) * r) for a in
                                  (radians(d) for d in (-80, -70, -60, -50, -40, -30, -20, -12, -6, -2, -1, 0, 1, 2, 6, 12, 20, 30, 40, 50, 60, 70, 80))],
                       (0, r)], '#79358B', n=72)
        return

    def bores(q: Prop):
        for way, wide in (((-.16, .12, 1), 12.5), ((.16, .12, 1), 12.5), ((0, -.24, 1), 15)):
            out = Vector(way).normalized()
            q.tube([p.mid + out * (r - 62), p.mid + out * (r + 9)], wide, '#211D37', 36)

    p.cut(lambda q: q.ball(p.mid, r, '#79358B', 104), bores, lip=2.2)
