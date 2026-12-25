extends RefCounted
## One surface per gift, including its bow and the name on its tag.

const Solids := preload("res://town/exteriors/solids.gd")
const CHERRY := Color("df2340")
const CRIMSON := Color("a91b37")
const PLUM := Color("51233a")
const PINE := Color("05706a")
const DEEP := Color("163c44")
const GOLD := Color("ffc434")
const BRASS := Color("c87128")
const LIGHT := Color("ffe782")
const CREAM := Color("fff1ce")


static func _star(b: Solids, radius: float, tint: Color, highlight: Color) -> void:
	var last := Vector3.UP * radius
	for i in range(1, 11):
		var p := Vector3.UP.rotated(Vector3.BACK, TAU * i / 10.) * radius * (.48 if i % 2 else 1.)
		b.face(Vector3(0, 0, .001), last, p, tint if i % 2 else highlight)
		last = p


static func present(paper: Color, recipient: String, paint: Material) -> Mesh:
	var b := Solids.new()
	var ribbon := CHERRY if paper.g > .63 and paper.r > .69 else GOLD
	var light := Color("ff765e") if ribbon == CHERRY else LIGHT
	b.edge = .004
	b.box(Vector3(0,-.016,0), Vector3(.294,.172,.227), paper)
	b.box(Vector3(0,.064,0), Vector3(.298,.017,.231), paper.darkened(.32))
	b.box(Vector3(0,.084,0), Vector3(.302,.036,.235), paper.lightened(.1))
	b.edge = .001
	# Two straps run right round the box. Each is a touch higher than the last.
	b.box(Vector3.ZERO, Vector3(.302,.207,.039), ribbon)
	b.box(Vector3.ZERO, Vector3(.044,.208,.238), ribbon)
	for side: float in [-1,1]:
		b.frame = Transform3D(Basis(Vector3.UP, PI if side == -1 else 0.), Vector3(0,0,.115 * side))
		for p: Vector2 in [Vector2(-.106, .011), Vector2(-.064, -.057), Vector2(.085, -.029)]:
			b.frame.origin.x = p.x
			b.frame.origin.y = p.y
			_star(b, .016, CREAM, CREAM)
	_bow(b, ribbon, light)
	_tag(b, recipient)
	return b.mesh_with(paint)


# A pair of flat ribbon loops, with the tails just clear of the lid.
static func _bow(b: Solids, ribbon: Color, light: Color) -> void:
	b.frame = Transform3D(Basis(Vector3.UP, -.18), Vector3(0, .106, -.021))
	for s: float in [-1., 1.]:
		var path := Solids.flow([Vector3(0,.013,0), Vector3(.078*s, .06, 0), Vector3(.115*s, .054, 0),
				Vector3(.101*s, .014, 0), Vector3(0,.007,0)], 5)
		b.sweep(path, [ribbon, Vector2(.024, 0.), Vector2(.024, Solids.length(path))], 8, Vector2(1,.11), Vector3.BACK)
		var tail := PackedVector3Array([Vector3(0,.008,0), Vector3(.052*s, .0014,.045*s), Vector3(.084*s, .0,.076*s)])
		b.sweep(tail, [light, Vector2(.014, 0), Vector2(.014, Solids.length(tail))], 8, Vector2(1,.09), Vector3(-.76, 0, .84))
	b.ball(Vector3(0,.016,0), Vector3(.03,.023,.03), ribbon)


static func _tag(b: Solids, recipient: String) -> void:
	# Rest the tag on top, propped against the bow. A label hanging over
	# the front edge would disappear below the lip of the trunk.
	b.frame = Transform3D.IDENTITY
	b.pipe(PackedVector3Array([Vector3(0,.12,-.021),Vector3(-.026,.112,.003),Vector3(0,.141,.043)]),
			.002, .002, CREAM, 6)
	b.frame = Transform3D(Basis(Vector3.LEFT, 1.12), Vector3(0,.128,.072))
	b.raise(Solids.plate(Vector2(.244,.092),.013), Vector2.ZERO,
			[PLUM, Vector2(1,-.004), Vector2(0,-.004), Vector2(0,.001), BRASS, Vector2(.05,.002),
			CREAM, Vector2(.09,.002), Vector2(1,.002)])
	b.ball(Vector3(0,.032,.003), Vector3.ONE * .005, BRASS, 8, 4)
	b.lettering(recipient, Vector3(0,-.006,.003), .222, .041, PLUM)
