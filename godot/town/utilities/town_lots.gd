# The town roster: every serviced building, its block, kind, roof area and
# where its downspout meets the kerb. An entirely original cartoon street
# grid, laid out around the built house so the lead can hang facades on it.
#
# Frame and units: Godot world metres, x east, y up, north is -z. A lot's
# `rect` is its plan footprint: `position.x` is the west edge, `position.y`
# the north edge (a Godot z), `size` runs east and south. `outlet` is the
# downspout mouth on the street face, 2.2 m in from the lot's west edge and
# 0.12 m over the pavement. `entry` is the front door at ground level in the
# middle of the street face. The home lot ("742") is a placeholder: the lead
# reseats it on the real yard, and its roof is never simulated by the grid.
#
# Layout: seven residential streets run east to west, sixty metres apart,
# with twenty 16 m lots on each side. The home street (z = 0) keeps bare
# house numbers on its north side, so the home is "742" and next door is
# "flanders" at 744. Main Street's shops sit north at z = -72, the civic row
# behind it, the school west of those, and the mansion and the power plant
# on the hill east of town. 317 buildings in all.
class_name TownLots
extends RefCounted

const STREETS := ["evergreen", "maple", "oak", "elm", "walnut", "cedar", "birch"]
const LOT_W := 16.0
const LOT_D := 24.0
const HALF_ROAD := 6.0
const ROW_PITCH := 60.0
const LOTS_PER_SIDE := 20
const X0 := -168.0        # puts the home lot's west edge at x = -8
const SETBACK := 7.0      # street face of a house, in from the kerb line
const SHOP_W := 12.0
const SHOP_D := 20.0


static func build(origin := Vector3.ZERO) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 742   # the roster is the same for everyone
	for r in STREETS.size():
		var street_z := r * ROW_PITCH
		_residential_side(out, rng, STREETS[r], street_z, true)
		_residential_side(out, rng, STREETS[r], street_z, false)
	_main_street(out, rng)
	_civic_row(out)
	_school(out)
	_hilltop(out)
	if origin != Vector3.ZERO:
		var flat := Vector2(origin.x, origin.z)
		for lot in out:
			lot["rect"] = Rect2(lot["rect"].position + flat, lot["rect"].size)
			lot["outlet"] += origin
			lot["entry"] += origin
	return out


static func _lot(id: String, block: String, kind: String, special: bool,
		roof: float, rect: Rect2, front_z: float) -> Dictionary:
	return {
		"id": id, "block": block, "kind": kind, "special": special,
		"roof_area": roof, "rect": rect,
		"outlet": Vector3(rect.position.x + 2.2, 0.12, front_z),
		"entry": Vector3(rect.position.x + rect.size.x * 0.5, 0.0, front_z),
	}


static func _residential_side(out: Array, rng: RandomNumberGenerator,
		street: String, street_z: float, north: bool) -> void:
	var block := "%s-%s" % [street, "n" if north else "s"]
	for i in LOTS_PER_SIDE:
		var x := X0 + i * LOT_W
		var rect := Rect2(x, street_z - HALF_ROAD - LOT_D, LOT_W, LOT_D) if north \
				else Rect2(x, street_z + HALF_ROAD, LOT_W, LOT_D)
		var front_z := rect.end.y - SETBACK if north else rect.position.y + SETBACK
		var number := (722 + 2 * i) if north else (723 + 2 * i)
		var id := "%s-%d" % [street, number]
		var kind := "house"
		var roof := 110.0 + rng.randf_range(0.0, 70.0)
		var special := false
		if i % 13 == 5:
			kind = "apartments"
			roof = 420.0
		if street == "evergreen" and north:
			id = str(number)   # the 700 block keeps its bare house numbers
			if number == 742:
				special = true
				kind = "house"
				roof = 150.0   # unused by the grid: the house's own gutters run it
			elif number == 744:
				id = "flanders"
				special = true
				kind = "house"
				roof = 160.0
		elif street == "evergreen" and not north and i == 9:
			id = "milhouse"
			special = true
			kind = "house"
			roof = 150.0
		out.append(_lot(id, block, kind, special, roof, rect, front_z))


static func _main_street(out: Array, rng: RandomNumberGenerator) -> void:
	var street_z := -72.0
	var kinds := ["shop", "diner", "shop", "office", "shop", "shop", "office"]
	for side in 2:
		var north := side == 0
		var block := "main-n" if north else "main-s"
		for i in 14:
			var x := -84.0 + i * SHOP_W
			var rect := Rect2(x, street_z - HALF_ROAD - SHOP_D, SHOP_W, SHOP_D) if north \
					else Rect2(x, street_z + HALF_ROAD, SHOP_W, SHOP_D)
			var front_z := rect.end.y - 2.0 if north else rect.position.y + 2.0
			var id := "%s-%d" % [block, 100 + i]
			var kind: String = kinds[i % kinds.size()]
			var roof := 130.0 + rng.randf_range(0.0, 70.0)
			var special := false
			if north and i == 3:
				id = "kwik"
				kind = "shop"
				roof = 240.0
				special = true
			elif not north and i == 6:
				id = "moes"
				kind = "tavern"
				roof = 210.0
				special = true
			out.append(_lot(id, block, kind, special, roof, rect, front_z))


static func _civic_row(out: Array) -> void:
	var names := ["town-hall", "library", "first-church", "firehouse", "post-office"]
	var kinds := ["civic", "civic", "church", "civic", "civic"]
	var roofs := [520.0, 380.0, 260.0, 340.0, 300.0]
	for i in names.size():
		var rect := Rect2(-50.0 + i * 20.0, -126.0, 20.0, 24.0)
		out.append(_lot(names[i], "civic", kinds[i], false, roofs[i], rect,
				rect.position.y + 4.0))


static func _school(out: Array) -> void:
	var rect := Rect2(-130.0, -200.0, 64.0, 46.0)
	out.append(_lot("school", "school-block", "school", true, 1900.0, rect,
			rect.end.y - 8.0))


static func _hilltop(out: Array) -> void:
	var mansion := Rect2(220.0, -140.0, 60.0, 44.0)
	out.append(_lot("mansion", "burns-hill", "mansion", true, 950.0, mansion,
			mansion.end.y - 10.0))
	var plant := Rect2(220.0, -40.0, 70.0, 60.0)
	out.append(_lot("plant", "plant-road", "plant", true, 2300.0, plant,
			plant.end.y - 10.0))
	var office := Rect2(220.0, 26.0, 26.0, 18.0)
	out.append(_lot("plant-office", "plant-road", "office", true, 380.0, office,
			office.position.y + 4.0))
