# What hangs on the outside of the town's buildings, by its triangles: ice only under a gutter, no gutter inside the works,
# no two window rooms in one plane, no two painted ends in one plane, no daylight behind a gutter and no long bare wall.
extends Node

const Grammar := preload("res://town/exteriors/grammar.gd")
const Exterior := preload("res://town/exteriors/exteriors.gd")
const Winter := preload("res://town/weather/winter.gd")

var _app: Node
var _failed := 0


func run(app: Node) -> void:
	_app = app
	await get_tree().process_frame
	_ice()
	_works()
	_window_rooms()
	_painted_ends()
	_daylight()
	_bare_walls()
	print("WALLS failures=", _failed)
	get_tree().quit(1 if _failed else 0)


func _failure(message: String) -> void:
	_failed += 1
	push_error("WALLS " + message)


# Every triangle of a batch, three corners each, where it stands in the town.
func _faces(batch: String) -> PackedVector3Array:
	var part := _app.shells.get_node(batch) as MeshInstance3D
	return part.global_transform * part.mesh.get_faces()


func _lot(id: String) -> Dictionary:
	return _app.lots[_app.index[id]]


# Look straight up from the first, the middle and the last bunch of every row: the trough is right above.
func _ice() -> void:
	var rows := 0
	var ice := Winter.hangs(_app.lots)
	for block: String in ice:
		var lines := {}     # height and depth of a row of ice, and its building -> its ends
		for spot: Transform3D in ice[block][0]:
			var at := spot.origin
			var key := Vector3(snappedf(at.y, .001), snappedf(at.z, .001),
					_app.lots.find_custom(func(lot: Dictionary) -> bool: return lot.rect.grow(1.2).has_point(Vector2(at.x, at.z))))
			var ends: Vector2 = lines.get(key, Vector2(INF, -INF))
			lines[key] = Vector2(minf(ends.x, at.x), maxf(ends.y, at.x))
		var faces := _faces("Buildings " + block)
		for key: Vector3 in lines:
			rows += 1
			var near := PackedVector3Array()
			for i in range(0, faces.size(), 3):
				if minf(faces[i].y, minf(faces[i + 1].y, faces[i + 2].y)) < key.x + .2 \
						and maxf(faces[i].y, maxf(faces[i + 1].y, faces[i + 2].y)) > key.x - .05 \
						and absf(faces[i].z - key.y) < .4:
					near.append_array([faces[i], faces[i + 1], faces[i + 2]])
			for along: float in [.013, .487, .987]:     # beside the seams of the trough
				var held := false
				for side: float in [-.05, .05]:     # the wall may be before or behind
					var at := Vector3(lerpf(lines[key].x, lines[key].y, along), key.x, key.y + side)
					for i in range(0, near.size(), 3):
						held = held or Geometry3D.segment_intersects_triangle(at + Vector3.DOWN * .05, at + Vector3.UP * .2,
								near[i], near[i + 1], near[i + 2]) != null
				if not held:
					_failure("Ice hangs in the air at height %.2f, x %.2f, z %.2f" % [key.x, lerpf(lines[key].x, lines[key].y, along), key.y])
	if rows < 20:
		_failure("Only %d rows of ice in the town" % rows)


# The office of the works stands against their hall. Nothing of its roof may come through the wall.
func _works() -> void:
	var hall := _lot("plant")
	var room: Rect2 = hall.rect.grow(-.12)
	for batch: String in ["Buildings ", "Trim "]:
		var through := 0
		for p in _faces(batch + String(hall.block)):
			if room.has_point(Vector2(p.x, p.z)) and p.y > hall.floor + 3.0 and p.y < hall.floor + 5.0:
				through += 1
		if through:
			_failure("%d corners of %sare inside the hall of the works" % [through, batch])


# Every window room is five sheets of four corners, and the fifth is its back wall.
func _window_rooms() -> void:
	var rooms := 0
	for part: MeshInstance3D in _app.shells.get_node("Windows").find_children("Reveals *", "MeshInstance3D", false, false):
		var a := part.mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var planes := {}
		for i in range(16, corners.size(), 20):
			rooms += 1
			var out := normals[i]
			var side := Vector3.UP.cross(out)
			var low := Vector2(side.dot(corners[i]), corners[i].y)
			var sheet := Rect2(low, Vector2(side.dot(corners[i + 2]), corners[i + 2].y) - low).abs().grow(-.002)
			var key := [out.snappedf(.01), roundi(out.dot(corners[i]) * 500.0)]
			for other: Rect2 in planes.get(key, []):
				if sheet.intersects(other):
					_failure("Two window rooms in %s share a back wall at %s" % [part.name, corners[i]])
			planes.get_or_add(key, []).append(sheet)
	if rooms < 500:
		_failure("Only %d window rooms in the town" % rooms)


# The two ends of the grocery's side walls, under the roof: the nearest face is alone in its plane.
func _painted_ends() -> void:
	var lot := _lot("E3-s2")
	var faces := _faces("Buildings E3")
	for side: float in [-1.0, 1.0]:
		for up: float in [-.42, -.24]:
			var at := Vector3(lot.rect.get_center().x + side * (lot.rect.size.x / 2 - .05), lot.floor + lot.height + up, lot.rect.end.y)
			var hits := []
			for i in range(0, faces.size(), 3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(at + Vector3.BACK * .15, at + Vector3.FORWARD * .05,
						faces[i], faces[i + 1], faces[i + 2])
				if hit != null:
					hits.append(hit.z)
			hits.sort()
			if hits.size() < 2 or hits[-1] - hits[-2] < .003:
				_failure("Two faces in one plane at a front corner of the grocery: %s" % [hits])


# Look straight down between the wall and the gutter: a roof, a coping or a board has to be in the way.
func _daylight() -> void:
	var blocks := {}
	for lot: Dictionary in _app.lots:
		if lot.id == "home" or lot.kind in Grammar.HOMES:
			continue
		if not blocks.has(lot.block):
			blocks[lot.block] = _faces("Buildings " + String(lot.block))
		var faces: PackedVector3Array = blocks[lot.block]
		var top: float = lot.floor + {"moes": 4.18, "king-toots": 4.48}.get(lot.kind, lot.height)
		for side: float in [-1.0, 1.0]:
			if side > 0 and (lot.kind in Grammar.BARE_FRONTS or lot.kind == "plant-office"):
				continue
			var wall: float = lot.rect.end.y if side > 0 else lot.rect.position.y
			var near := PackedVector3Array()
			for i in range(0, faces.size(), 3):
				var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
				if absf(middle.y - top) < .9 and absf(middle.z - wall) < lot.rect.size.y:
					near.append_array([faces[i], faces[i + 1], faces[i + 2]])
			for out: float in [.02, .06, .10, .14]:
				var at := Vector3(lot.rect.position.x + lot.rect.size.x * .31, top, wall + side * out)
				var shut := false
				for i in range(0, near.size(), 3):
					shut = shut or Geometry3D.segment_intersects_triangle(at + Vector3.UP * .8, at + Vector3.DOWN * .5,
							near[i], near[i + 1], near[i + 2]) != null
				if not shut:
					_failure("The sun shines down behind the gutter of %s, %.2f m from the wall" % [lot.id, out])


# Nobody finds a door, a window or a vent for more than seven metres on none of these walls.
func _bare_walls() -> void:
	for id: String in Exterior.BACKS:
		var lot := _lot(id)
		var faces := _faces("Trim " + String(lot.block))
		for normal: Vector3 in Exterior.BACKS[id]:
			var along := Vector3.UP.cross(normal)
			var middle := Vector3(lot.rect.get_center().x, lot.floor, lot.rect.get_center().y)
			var size := Vector3(lot.rect.size.x, 0, lot.rect.size.y)
			var half := absf(along.dot(size)) / 2
			var reach := absf(normal.dot(size)) / 2
			var found: Array[float] = [-half, half]
			for p in faces:
				var to := p - middle
				var off := normal.dot(to) - reach
				if off > .035 and off < .3 and absf(along.dot(to)) < half - .4 and to.y > .6 and to.y < lot.height - .6:
					found.append(along.dot(to))
			# Where the building next door stands against the wall, there is nothing to see.
			for i in floori(half * 2):
				var spot := middle + along * (i + .5 - half) + normal * (reach + .3)
				for other: Dictionary in _app.lots:
					if other.id != id and other.rect.has_point(Vector2(spot.x, spot.z)):
						found.append(i + .5 - half)
			found.sort()
			for i in range(1, found.size()):
				if found[i] - found[i - 1] > 7.0:
					_failure("%.1f m of bare wall on %s, side %s" % [found[i] - found[i - 1], id, normal])
