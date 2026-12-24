# What a surface is made of, as far as fire cares: how hot it must get to catch, how long a patch of it
# burns, how much water stays on it. One table, so every curtain burns like a curtain and nobody marks a
# single prop as burnable. Fire asks on() about the spot it touches, and gets one of these.
#
# This is not Matter.surface(). That one names a sound: it calls a cork board rubber, sand grass, and
# whatever says nothing wood, which is right for a knock and wrong for a flame. Here a surface nobody
# named is read from its kind, its name and its paint, and what is still unknown does not burn.
#
# To make one part burn differently, give it "burns" in its room's spec (docs/room-spec.md), or a body
# made in code the meta "burns". To add a material, add a line.
#   catches   kelvin above the air at which it catches. Left out: it never burns, it only takes soot
#   heats     kilojoules that warm a square metre of its face by one kelvin: low catches fast
#   lasts     seconds one patch burns, for a piece as thick as `thick`. Thicker lasts longer
#   gives     kilowatts from a burning square metre
#   holds     litres of water that stay on a square metre
#   runs      metres a second a flame creeps over it on the level. Left out: a hand's breadth in the time it
#             takes to catch
#   eaten     it burns away to nothing. The rest stays standing, black
#   takes     how black it can get. Soot lies thin on what is smooth, and you can still read a sign through it
extends RefCounted

const TABLE := {
	"paper": {"catches": 210.0, "heats": 0.15, "lasts": 4.0, "gives": 300.0, "holds": 0.35, "runs": 0.05, "eaten": true, "thick": 0.003},
	"leaves": {"catches": 210.0, "heats": 0.15, "lasts": 5.0, "gives": 260.0, "holds": 0.3, "runs": 0.08, "eaten": true, "thick": 0.05},
	"cloth": {"catches": 270.0, "heats": 0.35, "lasts": 9.0, "gives": 280.0, "holds": 0.8, "eaten": true, "thick": 0.006},
	"foliage": {"catches": 280.0, "heats": 0.6, "lasts": 14.0, "gives": 350.0, "holds": 0.15, "thick": 0.3},
	"carpet": {"catches": 300.0, "heats": 0.9, "lasts": 40.0, "gives": 250.0, "holds": 1.0, "thick": 0.01},
	"upholstery": {"catches": 280.0, "heats": 0.6, "lasts": 70.0, "gives": 300.0, "holds": 1.2, "thick": 0.3},
	"wood": {"catches": 330.0, "heats": 1.2, "lasts": 130.0, "gives": 250.0, "holds": 0.25, "thick": 0.02},
	"picture_frame": {"catches": 320.0, "heats": 0.9, "lasts": 60.0, "gives": 250.0, "holds": 0.2, "thick": 0.02},
	"shingle": {"catches": 350.0, "heats": 1.6, "lasts": 200.0, "gives": 300.0, "holds": 0.1, "thick": 0.02},
	"plastic": {"catches": 380.0, "heats": 2.2, "lasts": 60.0, "gives": 350.0, "holds": 0.03, "thick": 0.02},
	"rubber": {"catches": 400.0, "heats": 3.0, "lasts": 120.0, "gives": 400.0, "holds": 0.03, "thick": 0.02},
	# These take soot and never burn.
	"metal": {"heats": 3.0, "holds": 0.03, "takes": 0.13}, "sheet_metal": {"heats": 1.5, "holds": 0.03, "takes": 0.13},
	"glass": {"heats": 3.0, "holds": 0.03, "takes": 0.13}, "ceramic": {"heats": 4.0, "holds": 0.05, "takes": 0.13},
	"concrete": {"heats": 8.0, "holds": 0.3}, "plaster": {"heats": 5.0, "holds": 0.3},
	"brick": {"heats": 8.0, "holds": 0.3}, "stone": {"heats": 8.0, "holds": 0.1},
	"slate": {"heats": 6.0, "holds": 0.1}, "asphalt": {"heats": 8.0, "holds": 0.2},
	"soil": {"heats": 8.0, "holds": 2.0}, "grass": {"heats": 6.0, "holds": 1.5},
	"ice": {"heats": 20.0, "holds": 0.0}, "unknown": {"heats": 5.0, "holds": 0.0},
}
const AIR := 0.035       # kW a square metre loses for each kelvin it is above the air
const SPREADS := 24.0    # kW a square metre that a burning patch gives the one beside it (lib/blaze.gd)
const BOILS := 2600.0    # kilojoules that turn a litre of water to steam
const HASTE := 16.0      # A page burns here in the time it takes. A plank burns an hour in two minutes, so
                         # water on it does as much more: whatever lasts longer than these seconds counts for more

# A part that names no material is read from its kind, then its name, then its paint: the first line that
# fits. Names go before paints because one paint colours many things. These were checked against every
# unnamed part of the house and the town, and docs/room-spec.md says how to name one instead.
const SETTLED := [   # a few paints say it for certain
	["metal", "^(gondola|gondola base|cooler steel|cooler inside|steel|chrome)$"],
	["glass", "^cooler glass$"],
]
const NAMES := [
	["wood", "^side table"],
	["picture_frame", "^(poster|portrait|pony picture|jazz picture|moving picture|wall pictures)|shift photo|corner picture"],
	["cloth", "^canvas hammock|cot (mattress|blanket)|\\bvelvet$|trophy case back|student bench \\d+ (back|seat)"],
	["soil", "\\bsoil$"],
	["foliage", "\\baloe\\b|\\bhedge\\b"],
	["stone", "chalkboard slate"],
	["concrete", "^(floor lines|paint band)$"],
	["paper", "^form boxes|^book row|\\bbooks\\b|copy paper|garland|boat sign|drawings|poster|notice board|menu board|lunch queue|^river |\\bcork$"],
	["glass", "tv screen|vending glass|freezer body"],
	["plastic", "^tv$|^moving tv (knob|button)|record knob|vending button|exit sign|\\bclock$|pencils$|floor marks|^(star )?toy box$"],
	["metal", "cold cupboard|^breaker cabinet|lockers?\\b|locker (bank|pair|plinth)|^tank rail|^register$|antenna|tape hook|\\block$|\\blamps? |\\blamp$|ceiling (bulb|lamp)|tool chest|xylophone|vending|gauge|chandelier|^(door stripes|sector sign|console lights|cable trays|case emblem)$|^basement door$|^(lift frame|pull)$|office files"],
	["wood", "dartboard|closet|bookcase|bookshelf|cubby|pigeonhole|counter|desk|bench|trough|chime post|cradle|umbrella stand|curtains|frame"],
	["wood", "\\btrunk|\\beave|soffit|\\bposts?\\b|\\bbeams?\\b|banister|\\bjamb|skirting|\\btrim\\b|\\bfence|\\bshel(f|ves)\\b"],
]
const PAINTS := [
	["shingle", "^(flanders |doghouse )?roof$|^slot 0$"],
	["brick", "brick"],
	["concrete", "chimney|coping|hearth|firebox|concrete|joint|kerb"],
	["stone", "^(stone|chalkboard)$"],
	["plaster", "^ceiling$|^(corridor|office|principal) (upper|lower)$|^(teaching|side) wall$|^band (blue|orange)$"],
	["glass", "glass|mirror$|viewer|^transom$"],
	["carpet", "^carpet$"],
	["foliage", "leaf|hedge"],
	["soil", "soil|^sand$"],
	["cloth", "fabric|vinyl|velvet|felt|linen|cushion|denim|crimson"],
	["ceramic", "porcelain|\\btile|\\btub\\b"],
	["metal", "chest red|chrome|steel|locker|gondola|console$|cooler|grate|pipe$|^metal|bracket|^brass$|gold$|kitchen green"],
	["paper", "^paper |cardboard|comic|note cream"],
]
const PREFIX := "^(shell|fitted|door bevel|door|prop|part|model|dots|cap)\\s+"
const SHELL := ["wall", "floor", "trim", "ceiling", "beyond", "sky"]


class Stuff:
	var name: String
	var catches: float
	var heats: float
	var lasts: float
	var gives: float
	var holds: float
	var eaten: bool
	var thick: float
	var takes: float
	var burns: bool
	var crosses: float   # seconds beside a burning patch until it catches
	var runs: float      # metres a second a flame creeps over it on the level
	var boils: float     # kilojoules that turn a litre on it to steam


static var _stuffs := {}
static var _rules := {}      # "settled", "names", "paints" -> the lines above with their patterns ready
static var _prefix: RegEx


# Read once at the start: a pattern made as a flame first touches a wall would be a hitch.
static func ready_up() -> void:
	if not _stuffs.is_empty():
		return
	for name: String in TABLE:
		var line: Dictionary = TABLE[name]
		var s := Stuff.new()
		s.name = name
		s.burns = line.has("catches")
		s.catches = line.get("catches", INF)
		s.heats = line.heats
		s.lasts = line.get("lasts", 0.0)
		s.gives = line.get("gives", 0.0)
		s.holds = line.holds
		s.eaten = line.get("eaten", false)
		s.thick = line.get("thick", 0.02)
		s.takes = line.get("takes", 1.0)
		s.crosses = -s.heats / AIR * log(1.0 - s.catches * AIR / SPREADS) if s.burns else 0.0
		s.runs = line.get("runs", 0.2 / s.crosses) if s.burns else 0.0
		s.boils = BOILS * clampf(s.lasts / HASTE, 1.0, 8.0)
		_stuffs[name] = s
	_prefix = RegEx.create_from_string(PREFIX)
	for list: Array in [["settled", SETTLED], ["names", NAMES], ["paints", PAINTS]]:
		_rules[list[0]] = list[1].map(func(line: Array) -> Array: return [line[0], RegEx.create_from_string(line[1])])


static func of(name: String) -> Stuff:
	ready_up()
	return _stuffs.get(name, _stuffs.unknown)


# What fire finds at `at` on a body, where it struck that body's shape `shape` (-1: not known).
static func on(body: Object, shape := -1, at := Vector3.INF) -> Stuff:
	return of(name_on(body, shape, at))


static func name_on(body: Object, shape := -1, at := Vector3.INF) -> String:
	if body == null:
		return "unknown"
	if shape >= 0 and body is CollisionObject3D:   # one body can stand for many things: the town's fences
		var owner: Object = body.shape_owner_get_owner(body.shape_find_owner(shape))
		if owner and owner.has_meta(&"burns"):
			return owner.get_meta(&"burns")
	if body.has_meta(&"stem") and at.is_finite():   # a tree: wood in the middle, as wide and high as this, and leaves round it
		var stem: Vector2 = body.get_meta(&"stem")
		var there: Vector3 = body.to_local(at)
		if there.y < stem.y and Vector2(there.x, there.z).length() < stem.x:
			return "wood"
	if body.has_meta(&"burns"):
		return body.get_meta(&"burns")
	if body.has_meta(&"surface"):
		return body.get_meta(&"surface")
	var thing := Holdable.of(body)
	if thing is Cloth:
		return "cloth"
	var part := Matter._struck_part(body, shape)
	if part == null:
		var kind := _kind_of(thing)
		return kind if kind else "unknown"
	var boxed := _boxed(part, at)
	if boxed:
		return boxed
	return of_part(part, thing, _slot_at(part, at))


# What one drawn part is made of, or what is in one of its paints. Worked out once for each.
static func of_part(part: Node, thing: Holdable = null, slot := 0) -> String:
	var known := &"fuel" if slot == 0 else StringName("fuel%d" % slot)
	if not part.has_meta(known):
		part.set_meta(known, _named(part, thing, slot))
	return part.get_meta(known)


# A room's walls and trims are drawn in one piece, though one is panelling, the next a ceiling's edge and
# another a pane. Each has its own paint: which one is at `at`?
static func _slot_at(part: Node, at: Vector3) -> int:
	if not at.is_finite() or not House.extras(part).get("batched", false) or part.mesh.get_surface_count() < 2:
		return 0
	var shape: TriangleMesh = part.mesh.generate_triangle_mesh()   # the mesh keeps it
	var here: Vector3 = part.to_local(at)
	for way: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var hit := shape.intersect_segment(here - way * 0.03, here + way * 0.03)
		if hit.is_empty():
			continue
		var face: int = hit.face_index
		for slot in part.mesh.get_surface_count():
			face -= part.mesh.surface_get_array_index_len(slot) / 3
			if face < 0:
				return slot
	return 0


# A part made of several things says which box of it is what (tools/blender/build_room.py).
static func _boxed(part: Node, at: Vector3) -> String:
	var info := House.extras(part)
	if not at.is_finite() or not info.has("contact_boxes"):
		return ""
	var point: Vector3 = part.to_local(at)
	var bounds: Array = info.contact_boxes
	var names: PackedStringArray = info.contact_surfaces.split("|")
	for i in names.size():
		var lo := Vector3(bounds[i * 6], bounds[i * 6 + 1], bounds[i * 6 + 2])
		var hi := Vector3(bounds[i * 6 + 3], bounds[i * 6 + 4], bounds[i * 6 + 5])
		if AABB(lo, hi - lo).grow(0.004).has_point(point):
			return names[i]
	return ""


# What a script that builds a loose thing says of it: a tissue, a record in its sleeve, a plug.
static func _kind_of(thing: Holdable) -> String:
	var kind: Variant = Matter.KINDS.find_key(thing.kind) if thing is Carried else null
	return kind if kind else ""


static func _named(part: Node, thing: Holdable, slot := 0) -> String:
	var kind := _kind_of(thing)
	if kind and thing.looks == null:   # it only lies in the prop that made it
		return kind
	var node := part
	while node:   # said outright, by itself or by the prop it is a part of
		var info := House.extras(node)
		if info.has("burns"):
			return info.burns
		if info.has("cloth"):
			return "cloth"
		if info.has("surface") or info.has("material"):
			var said: String = info.get("surface", info.get("material", ""))
			if said == "wood" and info.get("kind", "") in ["wall", "trim"]:   # a room's build writes that on
				var read := _read(part, slot)                               # everything its spec says nothing of
				return said if read == "unknown" else read
			if said == "grass" and not info.get("kind", "prop") in SHELL:
				return "foliage"   # a hedge or a pot plant: it rustles like the lawn, and burns like a bush
			if said == "cloth" and _upholstered(node, thing):
				return "upholstery"
			return said
		if info.get("handle", false):
			return "metal"
		if info.get("kind", "") in SHELL:
			break
		node = node.get_parent()
	return kind if kind and kind != "wood" else _read(part, slot)   # wood is what a thing is when nobody said


# Bedding and seats are cloth over something thick. They blacken where a rag is gone in seconds. A valance
# is as long as a bed, but it hangs.
static func _upholstered(part: Node, thing: Holdable) -> bool:
	if not part is MeshInstance3D or part.mesh == null:
		return false
	var size: Vector3 = part.mesh.get_aabb().size
	return minf(size.x, minf(size.y, size.z)) > 0.1 or (thing == null and size.length() > 1.6 and size.y < 0.15)


static func _read(part: Node, slot := 0) -> String:
	ready_up()
	var kind: String = House.extras(part).get("kind", "prop")
	var name := String(part.name).to_lower()
	if kind in ["ceiling", "sky", "beyond"] or name == "stairwell lid":
		return "plaster" if kind != "beyond" else "unknown"
	if kind == "trim" and ("roof" in name or "gable" in name) and not "frame" in name:
		return "shingle"
	var paint := paint_of(part, slot)
	if kind == "wall" and paint in ["wall", "flanders wall", ""]:
		return "wood" if _outdoors(part) else "plaster"   # a yard's walls are the house's painted siding
	for line: Array in _rules.settled:
		if line[1].search(paint):
			return line[0]
	var many: bool = House.extras(part).get("batched", false) and part.mesh.get_surface_count() > 1
	for rules: String in ["paints", "names"] if many else ["names", "paints"]:   # a name for many things says less
		for line: Array in _rules[rules]:
			if line[1].search(paint if rules == "paints" else name):
				return line[0]
	return "unknown" if kind == "wall" else "wood"   # what is left is joinery: skirting, doors, cabinets, shelves, posts


# The name its paint has in Blender, without the word that says which list it came from.
static func paint_of(part: Node, slot := 0) -> String:
	if not part is MeshInstance3D or part.mesh == null or part.mesh.get_surface_count() <= slot:
		return ""
	var paint: Material = part.get_active_material(slot)
	if paint == null:
		return ""
	var name := paint.resource_name.to_lower()
	var dot := name.rfind(".")
	if dot > 0 and name.substr(dot + 1).is_valid_int():
		name = name.left(dot)
	return _prefix.sub(name.strip_edges(), "")


static func _outdoors(part: Node) -> bool:
	var node := part
	while node:
		if String(node.name).ends_with("front-porch") or String(node.name).ends_with("back-yard"):
			return true
		node = node.get_parent()
	return false
