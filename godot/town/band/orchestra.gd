# A fourth seat on each riser, with the large rhythm instruments on
# the floor and a percussion gallery along the wall opposite the door.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const Band := Shop.Band
const Chair := preload("res://town/band/chair.gd")
const Parts := preload("res://town/band/parts.gd")
const Battery := preload("res://town/band/battery.gd")
const Wind := preload("res://town/band/wind_player.gd")
const Fixtures := preload("res://town/opening/bounds.gd")
const ROWS := [[1, 0, 5, 6], [4, 9, 11, 14], [2, 22, 23, 24],
		[25, 26, 27, 28], [13, 10, 12, 3], [17, 16, 15, 29]]
var winds: Array[Wind] = []
var rhythm := preload("res://town/band/rhythm.gd").new()
var floor_height := PackedFloat32Array()
var solid := StaticBody3D.new()
var layout := Band.new()
var furniture := Shop.S.new()
var seats: Array[Vector3] = []


func _music(i: int, at: Transform3D, offset: float, reach: float, height: float) -> void:
	floor_height[i] = at.origin.y
	layout.music_stand(furniture, i, at, offset, reach, height)


func build(concert: Variant, shop: Shop) -> bool:
	var live: Node3D = concert._live
	var score: Parts = concert.score
	var app: Node = concert._app
	var full := score.lines.size()
	seats.resize(full)
	floor_height.resize(full + 1)
	solid.name = "Concert furniture"
	solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	solid.collision_mask = 0
	concert.add_child(solid)
	var chair := Band.chair()
	for block in ROWS.size():
		var side := -1 if block % 2 == 0 else 1
		var row := block / 2
		var middle := Vector3(side * 2.105, .098 + row * .218, -6.40 - row * 1.67)
		Fixtures.fit(solid, Transform3D(Basis.IDENTITY, middle), Vector3(2.96, .038, 1.659))
		for col in 4:
			var i: int = ROWS[block][col]
			var pos := Vector3(side * (.976 + .74 * col), .117 + row * .218, -6.63 - row * 1.67)
			var at := Band._turned(-side * (.051 + .048 * col), pos)
			var bone := i in Parts.SLIDES
			var setback := -.353 if bone else 0.
			# Keep the boots of the two bassoons clear of the front edge
			# of the seat as the reeds come away from the mouth.
			if i == 6 or i == 24 or i == 25:
				setback = -.172
			var chair_at := at.translated_local(Vector3(0, 0, setback))
			chair.stamp(furniture, chair_at)
			Fixtures.fit(solid, chair_at.translated_local(Vector3(0, .24, 0)), Vector3(.46, .48, .41))
			Fixtures.fit(solid, chair_at.translated_local(Vector3(0, .70, -.222)), Vector3(.45, .44, .054))
			var x := .166 if block == 4 or block == 5 else -.107
			if block == 1:
				x = .242
			if block == 4:
				x = .274
			_music(i, at, x, .736, 1.01 if bone else .852)
			if i in [4, 9, 11, 14] or i >= 22:
				var wind := Wind.new()
				seats[i] = wind.build(live, shop, score, i, at)
				winds.append(wind)
			else:
				_player(concert, shop, i, at)
	var harp_at := Band._turned(.26, Vector3(-2.992, .012, -4.888))
	var piano := Band._turned(.135, Vector3(-1.611, .012, -4.88))
	var bass := Band._turned(-.19, Vector3(1.21, .012, -5.014))
	var guitar := Band._turned(-.18, Vector3(2.121, .012, -4.948))
	var bars := Band._turned(-.174, Vector3(3.271, .012, -4.99))
	_music(20, harp_at, .178, .452, 1.01)
	_music(21, piano, .0, .581, 1.208)
	_music(8, bass, -.197, .653, 1.118)
	_music(32, guitar, .016, .515, 1.137)
	_music(19, bars, -.286, .476, 1.273)
	_player(concert, shop, 8, bass)
	seats[19] = concert._drum(shop, 19, bars)
	seats[20] = concert.harp.build(live, shop, score, 20, harp_at)
	rhythm.build(live, shop, score, piano, guitar)
	seats[21] = piano * Vector3(0, .842, 0)
	seats[32] = guitar * Vector3(0, 1.024, 0)
	Fixtures.fit(solid, harp_at.translated_local(Vector3(-.078, .7, 0)), Vector3(.88, 1.4, .139))
	Fixtures.fit(solid, piano.translated_local(Vector3(0, .514, .039)), Vector3(1.33, 1.028, .388))
	Fixtures.fit(solid, bass.translated_local(Vector3(0, .41, .13)), Vector3(.47, .82, .25))
	Fixtures.fit(solid, bars.translated_local(Vector3.UP * .46), Vector3(1.27, .92, .491))
	var gallery := [
		Band._turned(-PI / 2, Vector3(3.53, .012, -3.55)),
		Band._turned(-PI / 2, Vector3(3.35, .012, -2.17)),
		Band._turned(-1.89, Vector3(3.53, .012, -.835)),
		Band._turned(-2.88, Vector3(1.74, .012, -.784))]
	for k in 4:
		var i: int = [7, 18, 30, 31][k]
		var at: Transform3D = gallery[k]
		var unit := Battery.new()
		concert.percussion.append(unit)
		seats[i] = unit.build(live, shop, score, i, at)
		var offset: float = [-.461, .06, -.31, .26][k]
		_music(i, at, offset, .811 if k == 1 else .715, 1.115)
		if unit.timpani:
			concert.players.timpani = unit.timpani
			for j in 3:
				var centre: Vector3 = Battery.Timpani.CENTRES[j]
				centre.y = .21
				Fixtures.fit(solid, at.translated_local(centre), Vector3(.43, .42, .43))
			continue
		# Reserve only the stand bases. The real drum shells above them stop hands.
		var high := .42 if i != 7 else .12
		Fixtures.fit(solid, at.translated_local(Vector3(0, high * .5, .085)), Vector3(1.061, high, .616))
		if i == 7:
			# Leave the space between the two forward feet for the kick pedal.
			Band.stool().stamp(furniture, at * Band._turned(.55, Vector3(0, 0, -.459)))
	Band.podium(true).stamp(furniture, Band._turned(0, Vector3(0, .012, -4.33)))
	layout.desks[full] = concert.DESK
	floor_height[full] = .012
	for i in full + 1:
		var panel: Transform3D = layout.desks[i]
		var size := Vector3(1.024, .563, .014) if i == full else Vector3(.505, .345, .014)
		Fixtures.fit(solid, panel.translated_local(Vector3(0, 0, -.007)), size)
		var h := panel.origin.y - floor_height[i]
		Fixtures.fit(solid, Transform3D(Basis.IDENTITY, panel.origin - Vector3.UP * (.5 * h)),
				Vector3(.048, h, .048))
	furniture.bake(live, "Chairs and desks", app.shells.paint, 0)
	concert.folios.build(live, score, layout.desks)
	concert.sections.seat_orchestra()
	if not concert.players.build(concert, score, seats):
		return false
	app.get_node("Roads/Rehearsal furniture").collision_layer = 0
	return true


func _player(concert: Variant, shop: Shop, i: int, at: Transform3D) -> void:
	var c := Chair.new()
	c.build(concert._live, shop, concert.score, i, at)
	concert.chairs.append(c)
	seats[i] = c.point


func reset() -> void:
	for wind in winds:
		wind.reset()
	rhythm.reset()


func move(time: float, dt: float, lift: float, style: PackedFloat32Array) -> void:
	for wind in winds:
		wind.move(time, dt, lift, style[wind.seat])
	rhythm.move(time, lift, style[32])
