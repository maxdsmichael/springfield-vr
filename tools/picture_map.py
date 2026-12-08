"""Where one of the game's own pictures goes on a box a room spec adds ("game_texture" on an "add" part,
docs/room-spec.md, "Added parts").

Plain arithmetic, so tools/test_tools.py can check it without Blender. tools/blender/build_room.py
uses it: it finds the game's faces that show the picture, and paints the box's front with it.

UVs are Blender's: (0, 0) is the bottom left of a texture, (1, 1) its top right. A picture's corners are
"bl", "br", "tl" and "tr": bottom left, bottom right, top left and top right, as you look at it.
"""


def dot(a, b) -> float:
    return sum(x * y for x, y in zip(a, b))


def cross(a, b) -> list:
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def unit(a) -> list:
    length = dot(a, a) ** 0.5
    return [x / length for x in a]


def front(box, room_size) -> tuple[list, list]:
    """The side of an added box the picture goes on, and which way is up on it: (normal, up), each a unit
    [x, y, z] in room axes. A picture is the box's thin side facing the middle of the room, so a panel
    on any wall faces into the room, with up to the ceiling. A box lying flat shows it on top, up to the north."""
    lo, hi = box
    size = [hi[i] - lo[i] for i in range(3)]
    k = size.index(min(size))
    if k == 2:
        return [0, 0, 1], [0, 1, 0]
    normal = [0, 0, 0]
    normal[k] = 1 if (lo[k] + hi[k]) / 2 < room_size[k] / 2 else -1
    return normal, [0, 0, 1]


def right_of(normal, up) -> list:
    """Standing in front of a picture that faces `normal`, the way to your right."""
    return cross([-c for c in normal], up)


def up_on(normal) -> list:
    """Up on a face looking along `normal`: toward the ceiling, or north on a face that lies flat."""
    if abs(normal[2]) > 0.9:
        return [0, 1, 0]
    return unit([-normal[2] * normal[0], -normal[2] * normal[1], 1 - normal[2] * normal[2]])


def crop_corners(crop) -> dict:
    """The corners' UVs for "crop": [[left, top], [right, bottom]], shares of the texture's width and height
    from its top-left corner, as you see it in a picture viewer: the part of a sheet of pictures to show."""
    (x0, y0), (x1, y1) = crop
    return {'bl': (x0, 1 - y1), 'br': (x1, 1 - y1), 'tl': (x0, 1 - y0), 'tr': (x1, 1 - y0)}


def solve3(m, b) -> list:
    """x for the 3x3 system m x = b (Gaussian elimination with pivoting)."""
    a = [list(row) + [v] for row, v in zip(m, b)]
    for col in range(3):
        pivot = max(range(col, 3), key=lambda r: abs(a[r][col]))
        a[col], a[pivot] = a[pivot], a[col]
        if abs(a[col][col]) < 1e-12:
            raise ValueError('the faces showing the picture are a line, not a picture')
        for r in range(3):
            if r != col:
                f = a[r][col] / a[col][col]
                a[r] = [x - f * y for x, y in zip(a[r], a[col])]
    return [a[i][3] / a[i][i] for i in range(3)]


def game_corners(points, uvs, normal) -> dict:
    """The corners' UVs of a picture as the game shows it. `points` are the corners of the game's own faces
    that show the texture, `uvs` their UVs, `normal` the way those faces look. It fits uv = a*s + b*t + c,
    s and t being how far right and up each corner is on the faces, and reads it at the picture's four
    corners. So only the part of the texture the game shows is used (half of a sheet of two pictures), and a
    picture the game stores on its side comes out upright, as the game shows it.

    A picture is never shown mirrored. The game's faces don't reliably say which side they are seen from
    (the app draws both sides), so if the fit reads as a mirror image from `normal`, it is read from the
    other side instead."""
    up = up_on(normal)
    right = right_of(normal, up)
    st = [(dot(p, right), dot(p, up)) for p in points]
    rows = [(s, t, 1.0) for s, t in st]
    m = [[sum(r[i] * r[j] for r in rows) for j in range(3)] for i in range(3)]
    fit_u = solve3(m, [sum(r[i] * uv[0] for r, uv in zip(rows, uvs)) for i in range(3)])
    fit_v = solve3(m, [sum(r[i] * uv[1] for r, uv in zip(rows, uvs)) for i in range(3)])
    if fit_u[0] * fit_v[1] - fit_u[1] * fit_v[0] < 0:   # a mirror image from this side: it is seen from the other
        return game_corners(points, uvs, [-c for c in normal])
    s0, s1 = min(s for s, _ in st), max(s for s, _ in st)
    t0, t1 = min(t for _, t in st), max(t for _, t in st)

    def at(s, t):
        return (round(dot(fit_u, (s, t, 1)), 4), round(dot(fit_v, (s, t, 1)), 4))
    return {'bl': at(s0, t0), 'br': at(s1, t0), 'tl': at(s0, t1), 'tr': at(s1, t1)}


def uv_at(corners: dict, across: float, up: float) -> tuple:
    """The UV at a point of the picture, `across` from its left edge (0) to its right (1) and `up` from its
    bottom (0) to its top (1)."""
    bottom = [corners['bl'][i] + (corners['br'][i] - corners['bl'][i]) * across for i in range(2)]
    top = [corners['tl'][i] + (corners['tr'][i] - corners['tl'][i]) * across for i in range(2)]
    return tuple(bottom[i] + (top[i] - bottom[i]) * up for i in range(2))
