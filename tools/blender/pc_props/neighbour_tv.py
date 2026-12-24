"""The television of the neighbours to the west: its wooden case, and the chest it stands on. The screen, the dials and the
doors of the chest are not here: the town draws them (_television in godot/town/domestic/domestic.gd). They lie on the plane
of the old front, so the face of the case stays there."""
from . import draw
from .electronics import grille
from .kit import Prop, oblong, turned

NORTH = turned(x=90, z=180)     # draws on a face that looks at +y: the side of the screen
SOUTH = turned(x=90)            # ... and at -y: the side of the wall
RUBBER = ('#2B272E', 'rubber')
BACK = ('#4A3530', 'dull_plastic')


@draw('flanders/television cabinet')
def case(p: Prop):
    """One bent board that slopes down to a face 6 mm deeper. The slope is wide enough to be seen across the room, and
    the face reaches under it: an open joint showed its lit edge as a line one pixel wide. The top of the chest is a
    board that the town lays on, 15 mm thick. So the feet are longer than they look."""
    mid = (0, 0, 244.5)
    p.stack(mid, [(-152, 634, 431, 26), (187, 634, 431, 26), (187, 610, 407, 16), (171, 578, 375, 4)], 0, 3, NORTH, 7)
    p.slab((0, 173, 244.5), oblong(606, 403, 12), 16, 0, 0, NORTH)
    p.stack(mid, [(-181, 510, 316, 40), (-170, 580, 380, 30), (-146, 600, 396, 24)], BACK, 5, NORTH, 6)
    grille(p, (0, -181, 300), (240, 110), 7, BACK, SOUTH, 3, 8)
    for x in (-250, 250):
        for y in (-125, 135):
            p.turn((x, y, 0), [(0, 0), (15, 0), (17.5, 2), (19, 14), (18, 31), (0, 31)], RUBBER)


@draw('flanders/television console')
def chest(p: Prop):
    """A plain body with soft edges on a plinth that stands back, so that there is room for the toes."""
    p.box((0, 0, 268), (870, 460, 430), 5, 0)
    p.box((0, -4, 28), (818, 408, 56), 2, 0)
