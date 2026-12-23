"""Props redrawn for the PC: real thickness, soft edges, round curves and small parts. Docs: docs/pc-props.md.

Each module here draws some props with the kit (kit.py). A drawing takes the place of the old shape in the PC's
copy of a room (pc_edges.py). The old model still gives the size, the grips, the collision and the paints, and the
Quest still shows it.

    @draw('trash_can')              every prop made from models/trash_can.glb, in that model's own frame
    @draw('kitchen/fridge')         one part of one room, also a moving one, in that part's own frame
"""
import importlib
import pkgutil

DRAWINGS = {}


def draw(*names):
    def put(function):
        for name in names:
            assert name not in DRAWINGS, f'{name} is drawn twice'
            DRAWINGS[name] = function
        return function
    return put


def load(only=None):
    """Reads the modules once. only: a list of modules, so a mistake in one of the others does no harm."""
    for module in pkgutil.iter_modules(__path__):
        if module.name not in ('kit', 'preview') and (only is None or module.name in only):
            importlib.import_module(f'{__name__}.{module.name}')
    return DRAWINGS


def find(ob, spec):
    """The drawing for a part of a built room: (name, function, the prop's entry in the spec or None)."""
    name = f"{spec['room'].removeprefix('town-')}/{ob.name}"
    if name in DRAWINGS:
        return name, DRAWINGS[name], None
    prop = next((p for p in spec['props'] if p['name'] == ob.name), None)
    if prop and prop['source'].get('model') in DRAWINGS:
        return prop['source']['model'], DRAWINGS[prop['source']['model']], prop
    return None
