## What a building's named paints are made of, for the fire (lib/fuel.gd). OAK and BRASS say it by
## themselves. Where a name says nothing, or something else, the script's own MADE has the last word:
## const MADE := {"RED": "shingle"}, or {"#ba6d36": "wood"} for a paint without a name. One that says nothing
## is on whatever the wall there is made of.
extends RefCounted

const WORDS := {
	"wood": "WOOD OAK MAPLE WALNUT TIMBER PINE CEDAR LOUVRE FASCIA SOFFIT",
	"shingle": "ROOF MANSARD SHINGLE",
	"metal": "BRASS BRONZE IRON STEEL METAL GALV CHROME PEWTER LEAD COPPER GOLD",
	"brick": "BRICK MORTAR",
	"stone": "STONE SLATE MARBLE PLINTH",
	"ceramic": "TILE TERRA",
	"glass": "GLASS CLEAR",
	"foliage": "HEDGE",
	"rubber": "RUBBER TIRE",
	"carpet": "RUG",
	"paper": "PAPER BOOKS",
	"cloth": "CLOTH",
}
const SAME := 0.06    # colours nearer than this, lit or shaded, are one paint

# While the town is built: every mesh that is painted by its corners -> [points, corners, colours]. A fire can
# then take hold of it (town/kindling.gd), whoever made it.
static var drawn := {}
static var building := true
static var _known := {}   # a script -> its paints


static func note(mesh: ArrayMesh, points: PackedVector3Array, corners: PackedInt32Array, colours: PackedColorArray) -> void:
	if building:
		drawn[mesh] = [points, corners, colours]


# The paints of a script, and of the scripts it works with: every colour asked for once is kept in it beside
# the list they are read from.
static func of(script: Script) -> Dictionary:
	if not _known.has(script):
		var tints := []
		for one in _with(script):
			var named := one.get_script_constant_map()
			var made: Dictionary = named.get("MADE", {})
			if one.get_base_script() and not named.has("MADE"):
				made = one.get_base_script().get_script_constant_map().get("MADE", {})
			for name: String in named:
				for tint: Variant in named[name] if named[name] is Array else [named[name]]:
					if tint is Color:
						tints.append([tint, StringName(made.get(name, _said_by(name)))])
			for name: String in made:
				if name.begins_with("#"):
					tints.append([Color(name), StringName(made[name])])
		_known[script] = {&"tints": tints}
	return _known[script]


# A script, those it names, and what each of them is built on.
static func _with(script: Script) -> Array[Script]:
	var all: Array[Script] = [script]
	for named: Variant in script.get_script_constant_map().values():
		for one: Variant in named if named is Array else [named]:
			for it: Variant in one if one is Array else [one]:
				if it is Script and it not in all:
					all.append(it)
	for one in all:
		if one.get_base_script() and one.get_base_script() not in all:
			all.append(one.get_base_script())
	return all


static func _said_by(name: String) -> String:
	for stuff: String in WORDS:
		for word: String in WORDS[stuff].split(" "):
			if word in name.split("_"):
				return stuff
	return ""


static func stuff_of(tint: Color, paints: Dictionary, said: StringName) -> StringName:
	var stuff: Variant = paints.get(tint)
	if stuff == null:
		stuff = _nearest(tint, paints[&"tints"])
		paints[tint] = stuff
	return said if stuff == &"" else stuff


# The paint this is a darker or a lighter shade of.
static func _nearest(tint: Color, tints: Array) -> StringName:
	var best := SAME
	var stuff := &""
	var here := Vector3(tint.r, tint.g, tint.b)
	for paint: Array in tints:
		var full := Vector3(paint[0].r, paint[0].g, paint[0].b)
		var dark := full * clampf(here.dot(full) / full.length_squared(), 0.4, 1.0)
		var white := Vector3.ONE - full
		var pale := full + white * clampf((here - full).dot(white) / maxf(white.length_squared(), 0.001), 0.0, 0.6)
		var off := minf(here.distance_to(dark), here.distance_to(pale))
		if off < best:
			best = off
			stuff = paint[1]
	return stuff
