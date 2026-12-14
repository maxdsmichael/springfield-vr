"""The lawn, leaves and snow share the same two sections through the driveway."""


def profile(spec):
    boxes = {box['name']: box for box in spec.get('boxes', [])}
    slope = boxes.get('driveway slope', {})
    if 'verges' not in slope:
        return [], []
    lo, hi = slope['box']
    across = []
    for side, edge, direction in [('west', lo[0], -1), ('east', hi[0], 1)]:
        width, lip = slope['verges'][side]
        # Roll off over the first and last fifth, with a constant grade
        # between. Even the short bank by the drain stays under 30 degrees.
        across.append((edge, 1))
        for t in (0, .1, .2, .35, .5, .65, .8, .9, 1):
            distance = lip + (width - lip) * t
            end = min(t, 1 - t)
            drop = end * end / .32 if end < .2 else (end - .1) / .8
            across.append((edge + direction * distance, 1 - drop if t <= .5 else drop))
    start = boxes['driveway']['box'][0][1]
    end = boxes['driveway apron']['box'][1][1]
    # Behind the garage corner the side garden returns to lawn level.
    along = [(start, 0), (lo[1], lo[2]), (hi[1], hi[2]), (end, hi[2]), (end + 1, 0)]
    return sorted(across), along


def sample(section, at):
    for (a, low), (b, high) in zip(section, section[1:]):
        if a <= at <= b:
            return low + (high - low) * (at - a) / (b - a)
    return 0
