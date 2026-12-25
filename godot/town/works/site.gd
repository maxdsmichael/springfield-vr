## The street plan puts the working plant north of Summit Drive. Like
## the tavern it uses room meshes in their original coordinate system.
## Change the placement before House instantiates rooms or builds walls.
extends RefCounted

const ROAD := -154.0
const ENTRY := Vector3(177, -.34, ROAD - 17.0)
const SHIFT := ENTRY - Vector3(177, -.34, 156)
const YARD := Rect2(143.5, -226, 67, 62)
const CAMPUS := Rect2(80, -348, 194, 121)
const ROOMS := ["plant", "plant-office"]


static func place(plan: Dictionary) -> void:
	var layout: Dictionary = plan.layout
	if layout.shifts.has("plant"):
		return
	for room: String in ROOMS:
		layout.shifts[room] = [SHIFT.x, SHIFT.y, SHIFT.z]
		_move_box(layout.rooms[room])
	for window: Dictionary in layout.windows:
		if window.room in ROOMS:
			_move_box(window.box)
	for portal: Dictionary in layout.portals:
		if portal.rooms[0] in ROOMS or portal.rooms[1] in ROOMS:
			_move_box(portal.box)
	for lot: Dictionary in plan.lots:
		if lot.id in ROOMS:
			lot.rect[1] += SHIFT.z
			lot.entry[2] += SHIFT.z
			lot.outlet[2] += SHIFT.z
			lot.street = ROAD
			lot.grate[2] = ROAD - 3.28
			lot.block = "F1"      # served by Summit's north kerb
	# Keep the tire yard and its neighbour. The old spur between them
	# serves a pair of sheds on Walnut and a depot on Power Avenue.
	plan.lots.append(_shed("F4-n1", Rect2(146, 106, 26, 18), 7, true))
	plan.lots.append(_shed("F4-n2", Rect2(180, 106, 28, 20), 9, true))
	plan.lots.append(_shed("F4-s1", Rect2(163, 138, 28, 18), 8, false))


static func _move_box(box: Array) -> void:
	for corner: Array in box:
		corner[2] += SHIFT.z


static func _shed(id: String, r: Rect2, height: float, north: bool) -> Dictionary:
	var street := 95.0 if north else 173.0
	var z := r.position.y if north else r.end.y
	var pipe := r.position.x + .45
	var g := ENTRY.y
	return {"id":id, "kind":"warehouse", "block":"F4", "floor":g, "height":height,
			"rect":[r.position.x, r.position.y, r.size.x, r.size.y], "special":false, "label":"",
			"roof_area":r.get_area(), "front":"north" if north else "south", "street":street,
			"entry":[r.get_center().x,g,z], "outlet":[pipe,g,z + (-.25 if north else .25)],
			"grate":[pipe,g,street + (3.28 if north else -3.28)]}
