## North is up on foot. The vent mount follows the car's heading.
## Keep the postcard, buttons and labels out of this moving canvas.
extends Control

const Station := preload("res://town/exteriors/power_station.gd")
const Town := preload("res://town/valley/shape.gd")
const Art := preload("res://town/christmas/phone/phone_art.gd")
const ROOFS := [Color("99d1d8"), Color("d6bfeb"), Color("f4b8ac"), Color("bdd0ea"), Color("efd6a7")]
const INK := Menu.INK
const RED := Color("cd3048")
const BLUE := Color("1475d3")
const DARK := Color("16554c")
var weather_link := false
var _face := Menu.font()
var _art := Art.new(self)
var _occupied: Array[Rect2] = []
var _data := {}
var _target := {}
var _projection: Transform2D


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func show_route(box: Rect2, data: Dictionary, target: Dictionary) -> void:
	position = box.position
	size = box.size
	_data = data
	_target = target
	if data.driving:
		queue_redraw()
		return
	var bounds := Rect2(data.player, Vector2.ZERO)
	if not target.is_empty():
		bounds = bounds.expand(target.pos)
	if data.has("car"):
		bounds = bounds.expand(data.car)
	for point: Vector2 in data.get("path", PackedVector2Array()):
		bounds = bounds.expand(point)
	if target.is_empty():
		for stop: Dictionary in data.stops:
			bounds = bounds.expand(stop.pos)
	if target.get("id","") == "plant" and not data.near and data.has("works"):
		bounds = bounds.expand(data.works + Station.COURT.position)
		bounds = bounds.expand(data.works + Station.COURT.end)
	var available := (size - Vector2(82, 108)) / bounds.size.max(Vector2(1, 1))
	var zoom := minf(8.2, minf(available.x, available.y))
	_projection = Transform2D(0, Vector2.ONE * zoom, 0, size * .5 + Vector2.DOWN * 11 - bounds.get_center() * zoom)
	queue_redraw()


func _draw() -> void:
	if _data.driving:
		_drive()
		return
	var roads: Dictionary = _data.roads
	var zoom := _projection.x.x
	var area := Rect2(Vector2.ZERO, size)
	draw_rect(area, Color("d6edd9"))
	_occupied.clear()
	# The town streams only the local lots. Don't suggest that the
	# other side of town is vacant when showing the whole itinerary.
	if zoom > 1.75:
		for building: Dictionary in _data.get("buildings", []):
			var outline: PackedVector2Array = _projection * building.corners
			var plot := Rect2(outline[0], outline[2] - outline[0]).abs()
			if area.intersects(plot.grow(zoom * 7.)):
				_house(plot, building.id, zoom)
	if _data.has("works"):
		_station(_data.works,zoom)
	var network := _projection * Town.TOWN
	# Paint every kerb before filling the streets, leaving junctions open.
	var width := maxf(10., zoom * 9.56)
	for layer in 3:
		var colour: Color = [Color("eef5e9"), Color("98b8b9"), Art.WHITE][layer]
		var w := width + (maxf(6., zoom * 3.24) if layer == 0 else (3. if layer == 1 else 0.))
		for x: float in roads.xs:
			var column := (_projection * Vector2(x, 0)).x
			if column > -w and column < size.x + w:
				draw_line(Vector2(column, network.position.y), Vector2(column, network.end.y), colour, w)
		for z: float in roads.zs:
			var row := (_projection * Vector2(0, z)).y
			if row > -w and row < size.y + w:
				draw_line(Vector2(network.position.x, row), Vector2(network.end.x, row), colour, w)
	var line := _walk_path(_data.get("path", PackedVector2Array()))
	_places(area, line)
	_street_names(roads.zs, roads.get("avenues", []), width, false)
	_street_names(roads.xs, roads.get("streets", []), width, true)


# Share dimensions with the 3D yard. The cooling towers sit beyond
# the last public street. Route the player to the staffed gate.
func _station(centre: Vector2, zoom: float) -> void:
	var yard := Rect2(centre + Station.COURT.position,Station.COURT.size)
	var pad := _projection * yard
	if not pad.intersects(Rect2(Vector2.ZERO,size)):
		return
	draw_rect(pad,Color("bac9ce"))
	for part: Rect2 in [Station.PUMP, Station.TANKS, Station.RETURN_WING]:
		draw_rect(_projection * Rect2(centre + part.position, part.size), Color("75a3b5"))
	for part: Rect2 in Station.BLOCKS:
		var box := _projection * Rect2(centre + part.position, part.size)
		draw_rect(box, Color("cdaed3"))
		draw_rect(box, Color("846184"), false, 1.4)
		var top := Rect2(centre + part.get_center() - Station.REACTOR * .5, Station.REACTOR)
		draw_rect(_projection * top, Color("c36352"))
	for p: Vector2 in Station.TOWERS:
		var at: Vector2 = _projection * (centre + p)
		draw_circle(at,Station.RADIUS*zoom,Color("7594a8"),true,-1,true)
		draw_circle(at,Station.RIM*zoom,Art.WHITE,true,-1,true)
		draw_circle(at,Station.RIM*.7*zoom,Color("5e7184"),true,-1,true)


func _house(plot: Rect2, id: String, zoom: float) -> void:
	var chosen: bool = id == _target.get("id", "")
	var tint: Color = ROOFS[hash(id) % ROOFS.size()]
	if id == "home":
		tint = Color("f2a69a")
	if chosen:
		tint = Color("ffcd5e")
	var centre := plot.get_center()
	# Front doors face the avenues. Connect each front yard to its walk.
	if zoom >= 5.:
		var avenue := INF
		for z: float in _data.roads.zs:
			var row := (_projection * Vector2(0, z)).y
			if absf(row - centre.y) < absf(avenue - centre.y):
				avenue = row
		if absf(avenue - centre.y) < plot.size.y * .5 + 16. * zoom:
			draw_line(centre, Vector2(centre.x, avenue), Color("fcf8e9"), 1.35 * zoom)
	var edge := Color("b66428") if chosen else Color("738598")
	var front := Rect2(plot.position + Vector2(3, 3), plot.size)
	draw_rect(front, Color("35595038"))
	draw_rect(plot, tint.darkened(.24))
	var roof := Rect2(plot.position - Vector2(0, minf(6., zoom * .72)), plot.size)
	draw_rect(roof, tint)
	if roof.size.x > 26. and roof.size.y > 26.:
		# Broad flat facets stay legible at phone size.
		var a := roof.position
		var b := roof.end
		var c := roof.get_center()
		var ridge := Vector2(roof.size.x * .29, 0.)
		draw_colored_polygon(PackedVector2Array([a, Vector2(b.x,a.y), c+ridge, c-ridge]), tint.lightened(.23))
		draw_colored_polygon(PackedVector2Array([Vector2(b.x,a.y), b, c+ridge]), tint.darkened(.14))
		draw_line(c-ridge, c+ridge, edge, 1.5, true)
	draw_rect(roof, edge, false, 2. if chosen else 1.3)
	if id in ["home", "flanders"] and roof.size.x > 44. and roof.size.y > 44.:
		var text := "742" if id == "home" else "744"
		var at := Vector2(centre.x, roof.position.y + roof.size.y * .26)
		var dest: Vector2 = _projection * _target.get("pos", Vector2.ZERO)
		if chosen and at.distance_to(dest - Vector2(0, 36)) <= 36.:
			at.y = roof.position.y - 13.
		if Rect2(Vector2.ZERO, size).grow(-16.).has_point(at):
			draw_string(_face, at + Vector2(-22, 6), text, HORIZONTAL_ALIGNMENT_CENTER, 44, 16, Art.INK)


func _walk_path(path: PackedVector2Array) -> PackedVector2Array:
	var line := _projection * path
	if path.size() < 2:
		return line
	if line.size() == 2:
		# Follow the frontage, then turn at the door. Never cut diagonally
		# across lots on the final walk from the car.
		var corner := Vector2(line[1].x, line[0].y)
		if corner.distance_to(line[0]) > .5 and corner.distance_to(line[1]) > .5:
			line.insert(1, corner)
	for layer in 3:
		var colour: Color = [Color.WHITE, EDGE, RIBBON][layer]
		var width := 13. - layer * 3.
		draw_polyline(line, colour, width, true)
		for point: Vector2 in line:
			draw_circle(point, width * .5, colour, true, -1, true)
	return line


func _free(rect: Rect2) -> bool:
	if not Rect2(Vector2.ZERO, size).grow(-4.).encloses(rect):
		return false
	for other: Rect2 in _occupied:
		if rect.intersects(other):
			return false
	return true


# Separate the badges, not their map positions. The player can be right
# beside the trunk or at the same spot as a recipient.
func _badge(at: Vector2, radius: float, pin := false) -> Vector2:
	var half := Vector2.ONE * (radius + 2.)
	var best := at
	for offset: Vector2 in [Vector2(0,-36) if pin else Vector2.ZERO,
			Vector2(0,-53), Vector2(53,0), Vector2(-53,0), Vector2(0,53),
			Vector2(51,-51), Vector2(-51,-51), Vector2(51,51), Vector2(-51,51)]:
		var candidate := at + offset
		if _free(Rect2(candidate-half, half*2.)):
			best = candidate
			break
	_occupied.append(Rect2(best-half, half*2.))
	return best


func _places(area: Rect2, line: PackedVector2Array) -> void:
	var player: Vector2 = _projection * _data.player
	_occupied.append(Rect2(player - Vector2(24,24), Vector2(48,48)))
	var mark: int = _data.stops.find(_target)
	var pin := Vector2.ZERO
	var tip := Vector2.ZERO
	if mark >= 0:
		tip = _projection * _target.pos
		pin = _badge(tip, 23., true)
	if _data.has("car"):
		var car: Vector2 = _projection * _data.car
		var badge := _badge(car, 21.)
		if badge != car:
			draw_line(car, badge, Art.INK, 3., true)
			draw_circle(car, 5, Art.INK, true, -1, true)
			draw_circle(car, 3, Art.PINK, true, -1, true)
		_art.app(badge, "Car", .52, Color("b8a3ff"))
	for i in _data.stops.size():
		var stop: Dictionary = _data.stops[i]
		var at: Vector2 = _projection * stop.pos
		if i == mark or not area.grow(-17.).has_point(at):
			continue
		var centre := _badge(at, 15.)
		if centre != at:
			draw_line(at, centre, Art.INK, 3., true)
		_marker(centre, i, stop.done, false)
	if mark >= 0:
		var side := pin.direction_to(tip).orthogonal() * 18.
		var stem := PackedVector2Array([pin-side, tip, pin+side])
		draw_colored_polygon(stem, Art.RED)
		draw_polyline(stem, Art.INK, 3., true)
		_marker(pin, mark, false, true)
	draw_circle(player, 30., Color("2478ff32"), true, -1, true)
	draw_circle(player, 22., Art.INK, true, -1, true)
	draw_circle(player, 19., Art.WHITE, true, -1, true)
	draw_set_transform(player, _data.heading)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-16),Vector2(13,11),Vector2(0,6),Vector2(-13,11)]), BLUE)
	draw_set_transform(Vector2.ZERO)
	# Labels and the compass must clear the path. Badges can sit on it.
	for i in range(1, line.size()):
		_occupied.append(Rect2(line[i-1], Vector2.ZERO).expand(line[i]).grow(7.))
	for at: Vector2 in [Vector2(size.x-30,30), Vector2(30,30), size-Vector2(30,30), Vector2(30,size.y-30)]:
		var bounds := Rect2(at - Vector2(23,23), Vector2(46,46))
		if _free(bounds):
			_occupied.append(bounds)
			draw_circle(at, 21, Art.INK, true, -1, true)
			draw_circle(at, 19, Art.WHITE, true, -1, true)
			draw_colored_polygon(PackedVector2Array([at+Vector2(-6,-6), at+Vector2(0,-16), at+Vector2(6,-6)]), Art.RED)
			draw_string(_face, at + Vector2(-17,12), "N", HORIZONTAL_ALIGNMENT_CENTER, 34, 17, Art.INK)
			break


func _marker(at: Vector2, index: int, done: bool, target: bool) -> void:
	var r := 23 if target else 15
	draw_circle(at, r, Art.INK, true, -1, true)
	draw_circle(at, r-3, Art.RED if target else (DARK if done else Art.WHITE), true, -1, true)
	if done:
		draw_polyline(PackedVector2Array([at+Vector2(-7,0),at+Vector2(-1,6),at+Vector2(7,-5)]), Art.WHITE, 3, true)
	else:
		draw_string(_face, at + Vector2(-r, 8 if target else 6), str(index+1), HORIZONTAL_ALIGNMENT_CENTER,
				r*2, 24 if target else 17, Art.WHITE if target else Art.INK)


# North is up, so street names read bottom-to-top and avenues left-to-right.
func _street_names(axis: Array, names: Array, width: float, vertical: bool) -> void:
	var font_size := 17 if width >= 45. else 14
	var across := Vector2.AXIS_X if vertical else Vector2.AXIS_Y
	for i in mini(axis.size(), names.size()):
		var coord: float = _projection.origin[across] + axis[i] * _projection.x.x
		if coord < 12. or coord > size[across] - 12.:
			continue
		var text: String = names[i]
		var length := _face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 8.
		var half := Vector2(length, font_size+5) * .5
		if vertical:
			half = Vector2(half.y, half.x)
		for fraction: float in [.5, .28, .72]:
			var along := fraction * (size.y if vertical else size.x)
			var limit := _projection * Town.TOWN
			var other := 1-across
			if along-length*.5 < limit.position[other] or along+length*.5 > limit.end[other]:
				continue
			var centre := Vector2(coord, along) if vertical else Vector2(along, coord)
			var shift := Vector2.RIGHT if vertical else Vector2.DOWN
			if _name_at(centre, half, text, length, font_size, vertical):
				break
			if width > 40. and (_name_at(centre + shift * width * .29, half, text, length, font_size, vertical)
					or _name_at(centre - shift * width * .29, half, text, length, font_size, vertical)):
				break


func _name_at(at: Vector2, half: Vector2, text: String, length: float, font_size: int, vertical: bool) -> bool:
	var rect := Rect2(at-half, half*2.)
	if not _free(rect):
		return false
	_occupied.append(rect.grow(4.))
	draw_set_transform(at.round(), -PI * .5 if vertical else 0.)
	var start := Vector2(-length * .5, font_size * .33)
	draw_string_outline(_face, start, text, HORIZONTAL_ALIGNMENT_CENTER, length, font_size, 4, Art.WHITE)
	draw_string(_face, start, text, HORIZONTAL_ALIGNMENT_CENTER, length, font_size, Color("40546c"))
	draw_set_transform(Vector2.ZERO)
	return true


# The vent mount needs to show the immediate approach, even if the trip
# crosses town. Keep the bonnet pointing up. Project the same street grid
# and lots as the walking map into a shallow overhead view.
const RIBBON := Color("3385ff")
const EDGE := Color("163fbd")
const COOL := Color("edf0f5")
const WARM := Color("f7f0df")
var _eye := Vector2.ZERO
var _course := 0.
var _front := Vector2.UP
var _right := Vector2.RIGHT
var _origin := Vector2.ZERO
var _scale := 1.
var _visible: Array[Dictionary] = []
var _route := PackedVector2Array()
var _bottom := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _roof := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _sign := Menu._box(Color("244663"), 0, 20, 0, Vector2.ZERO)


func _drive() -> void:
	# Centre the map on the route's matched road position. Otherwise a
	# right-lane offset makes the first leg slope across the street.
	var path: PackedVector2Array = _data.get("path", PackedVector2Array())
	_origin = path[0] if not path.is_empty() else _data.player
	_eye = size * Vector2(.5, .708)
	# Disregard small steering corrections. Ease into the driver's actual
	# bearing through a junction and back onto the next cardinal axis.
	var axis := snappedf(_data.heading, PI * .5)
	var offset: float = _data.heading - axis
	var turn := smoothstep(.18, .64, absf(offset))
	_course = axis + turn * offset
	_front = Vector2.UP.rotated(_course)
	if turn == 0.:
		_front = _front.round()
	_right = Vector2(-_front.y, _front.x)
	_scale = size.y / 54.
	draw_rect(Rect2(Vector2.ZERO, size), Color("d7ebdf"))
	# All kerbs first so roads meet without seams in the middle of a junction.
	for pass_index in 3:
		var width := 6.4 if pass_index == 0 else (5.05 if pass_index == 1 else 4.78)
		var tint := Color("e9f1ea") if pass_index == 0 else (Color("9fb7be") if pass_index == 1 else Color.WHITE)
		for x: float in _data.roads.xs:
			if absf(x - _origin.x) < 136.:
				_road(Vector2(x, _origin.y), Vector2.DOWN, width, tint)
		for z: float in _data.roads.zs:
			if absf(z - _origin.y) < 136.:
				_road(Vector2(_origin.x, z), Vector2.RIGHT, width, tint)
	_blocks()
	_line(path)
	_car()
	_compass()
	if weather_link:
		_art.app(Vector2(43,44),"Weather",.65,Color("64dcf5"),true)
	var text: String = _data.get("road", "")
	if text:
		var w := minf(size.x - 30., _face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 38.)
		var box := Rect2((size.x - w) * .5, size.y - 51., w, 40.)
		draw_style_box(_sign, box)
		draw_string(_face, box.position + Vector2(8, 28), text, HORIZONTAL_ALIGNMENT_CENTER, w - 16, 22, Color.WHITE)


func _point(at: Vector2, height := 0.) -> Vector2:
	var p := at - _origin
	var depth := p.dot(_front)
	var k := _scale / maxf(.45, 1. + depth * .011 - height * .006)
	return _eye + Vector2(p.dot(_right), -.79 * depth - .68 * height) * k


func _road(at: Vector2, along: Vector2, width: float, tint: Color) -> void:
	# Clip before projection so a road behind us cannot fold across the
	# screen when we face it nearly end-on.
	var slope := _front.dot(along)
	var depth := _front.dot(at - _origin)
	if slope < 0.:
		along = -along
		slope = -slope
	var start := at - along * 155.
	var end := at + along * 155.
	if slope > .001:
		start = at + along * maxf(-155., (-40. - depth) / slope)
		end = at + along * minf(155., (150. - depth) / slope)
		if (end - start).dot(along) < .01:
			return
	elif depth < -40. or depth > 150.:
		return
	# Stop both kerbs at the verge even while the bearing is rotating.
	var axis := Vector2.AXIS_X if along.x else Vector2.AXIS_Y
	start[axis] = clampf(start[axis],Town.TOWN.position[axis],Town.TOWN.end[axis])
	end[axis] = clampf(end[axis],Town.TOWN.position[axis],Town.TOWN.end[axis])
	if absf(start[axis]-end[axis]) < .01:
		return
	var edge := along.orthogonal() * width
	draw_colored_polygon(PackedVector2Array([_point(start - edge), _point(end - edge),
			_point(end + edge), _point(start + edge)]), tint)


func _far_first(a: Dictionary, b: Dictionary) -> bool:
	return _front.dot(a.corners[0] + a.corners[2]) > _front.dot(b.corners[0] + b.corners[2])


func _blocks() -> void:
	_visible.clear()
	for building: Dictionary in _data.get("buildings", []):
		var corners: PackedVector2Array = building.corners
		var p := (corners[0] + corners[2]) * .5 - _origin
		var radius := corners[0].distance_to(corners[2]) * .5
		var ahead := p.dot(_front)
		if ahead < -21. - radius or ahead > 106. + radius or absf(p.dot(_right)) > 28. + ahead * .34 + radius:
			continue
		_visible.append(building)
	_visible.sort_custom(_far_first)
	for building in _visible:
		var accent: bool = building.id == _target.get("id", "")
		var h := clampf(building.height, 1., 10.) * .83
		var warm: bool = hash(building.id) % 3 == 0
		for i in 4:
			_bottom[i] = _point(building.corners[i])
			_roof[i] = _point(building.corners[i], h)
		draw_set_transform(Vector2(4., 5.))
		draw_colored_polygon(_bottom, Color("467b812c"))
		draw_set_transform(Vector2.ZERO)
		# Only draw walls facing the viewer. Winding may differ for lots on
		# opposite sides of the street.
		var winding := (_bottom[1] - _bottom[0]).cross(_bottom[2] - _bottom[1])
		for i in 4:
			var j := (i + 1) % 4
			var edge := _bottom[j] - _bottom[i]
			var face := edge.cross(_roof[i] - _bottom[i])
			# An edge-on wall can be less than a pixel wide and even flip
			# winding at its second corner after projection and rounding.
			var other := edge.cross(_roof[j] - _bottom[j])
			if face * winding <= 0. or other * winding <= 0. or minf(absf(face), absf(other)) < .15 * edge.length():
				continue
			var lit := absf(edge.x) > absf(edge.y)
			var wall := Color("cdd7e3") if lit else Color("a8bacd")
			if warm:
				wall = Color("e2d7c5") if lit else Color("c5b9ab")
			if accent:
				wall = Color("e6a569")
			draw_colored_polygon(PackedVector2Array([_bottom[i], _bottom[j], _roof[j], _roof[i]]), wall)
		var rim := Color("c9bfae") if warm else Color("a4b4c7")
		var tint := WARM if warm else COOL
		draw_colored_polygon(_roof, Color("ffd98c") if accent else tint)
		draw_polyline(_roof, rim, 1.25, true)
		draw_line(_roof[3], _roof[0], rim, 1.25, true)


func _line(path: PackedVector2Array) -> void:
	if path.size() < 2:
		return
	# The last segment leads from the curb to an open palm. Leave it
	# dotted so we never instruct the driver to leave the road.
	var last := path.size() - 2
	_route.clear()
	_route.append(_eye)
	for i in range(1, last):
		var corner := _point(path[i])
		if _route[-1].distance_squared_to(corner) > .01:
			_route.append(corner)
	var curb := _point(path[last])
	if _route[-1].distance_squared_to(curb) > .01:
		_route.append(curb)
	if _route.size() > 1:
		draw_polyline(_route, Color.WHITE, 28., true)
		draw_polyline(_route, EDGE, 23., true)
		draw_polyline(_route, RIBBON, 16., true)
		draw_circle(curb, 14., Color.WHITE, true, -1, true)
		draw_circle(curb, 11.5, EDGE, true, -1, true)
		draw_circle(curb, 8., RIBBON, true, -1, true)
	for i in range(1, last + 1):
		var point := _point(path[i])
		var prior := _eye if i == 1 else _point(path[i-1])
		var length := point.distance_to(prior)
		if length < 76.:
			continue
		var direction := prior.direction_to(point)
		var start := 79. if i == 1 else 46.
		for step in 6:
			var travel := start + 91. * step
			if travel > length - 34.:
				break
			var at := prior + direction * travel
			if at.distance_squared_to(_eye) < 3000.:
				continue
			var cross := direction.orthogonal() * 6.
			draw_polyline(PackedVector2Array([at - direction * 4. + cross, at + direction * 4.,
					at - direction * 4. - cross]), Color.WHITE, 4., true)
	var door := _point(path[-1])
	if not Rect2(Vector2.ZERO, size).has_point(door):
		return
	var steps := clampi(roundi(door.distance_to(curb) / 14.), 1, 15)
	for i in steps:
		var dot := curb.lerp(door, float(i) / steps)
		draw_circle(dot, 6, Color.WHITE, true, -1, true)
		draw_circle(dot, 4, Color("164bc2"), true, -1, true)
	var pin := door.clamp(Vector2(26, 56), size - Vector2(26, 59))
	if pin.distance_to(_eye) < 57.:
		pin.x = _eye.x + (61. if pin.x > _eye.x else -61.)
	if pin.distance_squared_to(door) > 1.:
		var bend := Vector2(pin.x, door.y)
		draw_line(door, bend, RED, 4., true)
		draw_line(bend, pin, RED, 4., true)
	draw_set_transform(pin)
	draw_circle(Vector2(0,-34), 24., Color.WHITE, true, -1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-19,-25), Vector2(0,0), Vector2(19,-25)]), RED)
	draw_circle(Vector2(0,-34), 21., RED, true, -1, true)
	draw_circle(Vector2(0,-34), 9., Color.WHITE, true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _compass() -> void:
	draw_set_transform(Vector2(size.x-38., 39.), -_course)
	draw_circle(Vector2(0, 1), 27, Color("7393a4"), true, -1, true)
	draw_circle(Vector2.ZERO, 25, Color.WHITE, true, -1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-20),Vector2(8,0),Vector2(-8,0)]), RED)
	draw_colored_polygon(PackedVector2Array([Vector2(0,20),Vector2(8,0),Vector2(-8,0)]), DARK)
	draw_set_transform(Vector2.ZERO)


func _car() -> void:
	draw_set_transform(_eye)
	draw_circle(Vector2.ZERO, 49., Color("235ee026"), true, -1, true)
	draw_circle(Vector2.ZERO, 42., Color("3484ff58"), true, -1, true)
	draw_circle(Vector2.ZERO, 41., Color.WHITE, false, 3, true)
	for side in [-1, 1]:
		for axle in [-17, 17]:
			draw_rect(Rect2(side * 16 - 4, axle - 8, 8, 16), INK)
		draw_rect(Rect2(side * 18 - 5, -10, 10, 7), INK)
	var shell := PackedVector2Array([Vector2(-13,-32),Vector2(13,-32),Vector2(17,-26),
			Vector2(17,26),Vector2(13,31),Vector2(-13,31),Vector2(-17,26),Vector2(-17,-26),Vector2(-13,-32)])
	draw_colored_polygon(shell, Color("cd5794"))
	draw_polyline(shell, INK, 3., true)
	draw_rect(Rect2(-13,-26,26,46), Color("f699bc"))
	draw_line(Vector2(-11,-23),Vector2(10,-23),Color("ffced8"),1.7,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-14,-15),Vector2(14,-15),Vector2(11,-4),Vector2(-11,-4)]), INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-11,-13),Vector2(9,-13),Vector2(4,-7),Vector2(-9,-7)]), Color("91d2f1"))
	draw_colored_polygon(PackedVector2Array([Vector2(-11,13),Vector2(11,13),Vector2(14,22),Vector2(-14,22)]), INK)
	for side in [-1, 1]:
		draw_rect(Rect2(side * 10 - 4, -30, 8, 4), Color("fff8a5"))
		draw_rect(Rect2(side * 10 - 4, 25, 8, 4), Color("ffbd5d"))
		draw_rect(Rect2(side * 13 - 1, -2, 2, 13), INK)
	draw_set_transform(Vector2.ZERO)
