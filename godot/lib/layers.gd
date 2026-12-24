# Physics layers, as bit masks. Godot numbers layers from 1; layer N is the bit 1 << (N - 1).
class_name Layers
extends RefCounted

const WORLD := 1 << 0        # 1: walls, floors, ceilings: what the body always stands on and bumps into
const FURNITURE := 1 << 1    # 2: what the body bumps into while walking with the stick, but not when leaning
const STEPS := 1 << 2        # 3: the slope over a flight of stairs, felt only by the body (it walks up it)
const DOORS := 1 << 3        # 4: doors in doorways, felt by the body: a shut door stops you like a wall, an open one you push
const HAND_WORLD := 1 << 11  # 12: the exact shape of everything, felt only by hands
const ITEMS := 1 << 12       # 13: loose things you can pick up and drop
const MOVING := 1 << 13      # 14: doors and other things that hang on a joint (docs/interactions.md)
const PUSHERS := 1 << 14     # 15: felt only by cloth: the block behind a curtain, which keeps it out of the wall
const HINGED := 1 << 15      # 16: doors, lids and flaps on a hinge. Hands don't bump into them: a hinge turns out of a hand's way itself
const CLOTH_SOUND := 1 << 16 # 17: query the sheet itself without making it stop the rigid hand
const HANDS := 1 << 17       # 18: the hands you see. XR Tools puts them here itself
const BRANCHES := 1 << 18    # 19: only flying snow traces the canopy and forks
const FUEL := 1 << 23       # 24: what stops nobody and still burns: hedges, bushes, crowns, the fronts of the town's houses. XR Tools has 20 to 23
