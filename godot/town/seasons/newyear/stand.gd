extends Node3D
## The desk the show is run from: a brass START button, a blue pull for the bucket over the banner, and
## a striped square with nothing in it, until a red handle pops out. All of it can be reached standing
## or seated, with either hand or the mouse, and all of it sleeps while nobody is near.

signal started
signal pulled      # the red handle
signal bucket      # the blue one

const Batch := preload("res://town/exteriors/batch.gd")
const Civic := preload("res://town/opening/civic.gd")
const Trim := preload("res://lib/car_trim.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const AT := Vector3(-57.70, -.34, 85.45)
const HIGH := .95                    # metres: the front of the desk. Its top slopes up from there
const SLOPE := .35                   # radians
const FACE := .22                    # its front is this far from its middle
const RAIL := FACE + .30               # and the foot rail this far
const OUT := FACE + .115             # a handle that is out...
const IN := OUT - .15                # ...and one that is hidden behind the front
const SIDE := .36                    # START is this far left of the middle, the blue handle this far right
# A handle comes down and a little towards you. Straight down is enough to pull it, but a mouse can hardly
# do that to a thing at your waist: the hand swings round your eye.
const DOWN := Vector3(0, -.8, .6)
const TUG := .08                     # metres
const BLUE := Color("2f74c9")
const RED := Color("d8332c")

var start: PushButton
var handle: PushButton
var pail: PushButton
var _controls := Node3D.new()
var _slide := Node3D.new()           # the red handle rides out on this
var _lamp := ShaderMaterial.new()    # START
var _alarm := ShaderMaterial.new()   # the plate and the red handle, which light up together


func setup(town: Node) -> void:
	position = AT
	_lamp.shader = preload("res://town/seasons/newyear/clock.gdshader")
	_alarm.shader = _lamp.shader
	_desk(town.shells.paint)
	_controls.name = "Controls"
	add_child(_controls)
	_start_button()
	_controls.add_child(_slide)
	handle = _pull(_slide, RED, _alarm, false)
	pail = _pull(_controls, BLUE, town.shells.paint, true)
	start.pressed.connect(func(_hand: XRController3D) -> void: started.emit())
	handle.pressed.connect(func(_hand: XRController3D) -> void:
		if handle.grip.enabled:    # a thing thrown at the desk knocks it too, while it is still inside
			_stay(handle, pulled))
	pail.pressed.connect(func(_hand: XRController3D) -> void: _stay(pail, bucket))
	_controls.process_mode = PROCESS_MODE_DISABLED
	var near := Area3D.new()
	near.collision_layer = 0
	near.collision_mask = EYE
	var room := BoxShape3D.new()
	room.size = Vector3(6, 4, 6)
	var shape := CollisionShape3D.new()
	shape.shape = room
	shape.position = Vector3(0, 1.5, 0)
	near.add_child(shape)
	near.area_entered.connect(func(_eye: Area3D) -> void: _controls.process_mode = PROCESS_MODE_INHERIT)
	near.area_exited.connect(func(_eye: Area3D) -> void: _controls.process_mode = PROCESS_MODE_DISABLED)
	add_child(near)
	rest()


func _desk_top() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, SLOPE - PI / 2), Vector3(0, HIGH + .085, 0))


func _desk(paint: Material) -> void:
	var b := Batch.new()
	var wood := Color("6d3b2c")
	const WIDE := 1.16
	b.box(Vector3(0, .05, 0), Vector3(WIDE + .08, .10, FACE * 2 + .08), wood.darkened(.25))
	b.box(Vector3(0, HIGH * .5, 0), Vector3(WIDE, HIGH, FACE * 2), Civic.IVORY)
	for side: int in [-1, 1]:
		b.box(Vector3(side * (WIDE * .5 - .03), HIGH * .5, 0), Vector3(.08, HIGH, FACE * 2 + .03), wood)
		b.box(Vector3(side * .20, HIGH * .5, FACE), Vector3(.022, HIGH - .06, .012), Civic.GOLD)
	b.box(Vector3(0, HIGH - .02, .0), Vector3(WIDE + .05, .045, FACE * 2 + .05), wood)
	# A foot rail, as at a bar. It keeps you far enough back to pull something down.
	b.box(Vector3(0, .22, RAIL), Vector3(WIDE, .045, .045), Civic.GOLD)
	for x: float in [-.46, .46]:
		b.box(Vector3(x, .22, (FACE + RAIL) * .5), Vector3(.035, .035, RAIL - FACE), Civic.GOLD)
	# The sloping top is a wedge.
	var low := HIGH
	var high := HIGH + (FACE * 2 + .03) * tan(SLOPE)
	var x := WIDE * .5 + .02
	var z := FACE + .015
	var corners: Array[Vector3] = [Vector3(-x, low, z), Vector3(x, low, z), Vector3(x, high, -z), Vector3(-x, high, -z)]
	b.face(corners[0], corners[1], corners[2], Civic.CREAM, corners[3])
	b.face(Vector3(x, low, -z), Vector3(-x, low, -z), corners[3], wood, corners[2])
	b.face(corners[0], corners[3], Vector3(-x, low, -z), wood)
	b.face(corners[1], Vector3(x, low, -z), corners[2], wood)
	# What it says, on the top and on the front.
	b.frame = _desk_top()
	b.box(Vector3(-SIDE, .035, .002), Vector3(.20, .20, .008), Civic.BRONZE)
	for i in 24:
		var p := Vector3.UP.rotated(Vector3.BACK, TAU * i / 24)
		var q := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 24)
		var at := Vector3(-SIDE, .035, .006)
		var up := Vector3.BACK * .014
		b.face(at + p * .084, at + q * .084, at + q * .078 + up, Civic.GOLD, at + p * .078 + up)
		b.face(at + p * .078 + up, at + q * .078 + up, at + q * .066 + up, Civic.GOLD.lightened(.2), at + p * .066 + up)
	b.lettering("START", Vector3(-SIDE, -.135, .004), .21, .055, Civic.EDGE)
	b.box(Vector3(SIDE, .035, .002), Vector3(.20, .20, .008), BLUE)
	b.lettering("BUCKET", Vector3(SIDE, -.135, .004), .23, .055, Civic.EDGE)
	_little_bucket(b, Vector3(SIDE, -.025, .008), 1.15)
	b.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, FACE + .001))
	b.lettering("BALL DROP", Vector3(-SIDE, .77, .001), .26, .06, Civic.EDGE)
	# A square with warning stripes, and two slots in it.
	for i in 14:
		var stripe: Color = Color("f6c02c") if i % 2 else Color("29222b")
		b.panel(-.165 + (i + .5) * .0236, .905, .003, .0236, .026, stripe)
		b.panel(-.165 + (i + .5) * .0236, .625, .003, .0236, .026, stripe)
	for i in 11:
		var stripe: Color = Color("f6c02c") if i % 2 else Color("29222b")
		for side: int in [-1, 1]:
			b.panel(side * .152, .638 + (i + .5) * .0232, .003, .026, .0232, stripe)
	b.panel(0, .765, .002, .278, .254, Color("a82a25"))
	b.panel(SIDE, .765, .002, .278, .254, BLUE.darkened(.35))
	for middle: float in [0.0, SIDE]:
		for side: int in [-1, 1]:
			b.panel(middle + side * .07, .785, .004, .034, .19, Color("17131a"))
	b.frame = Transform3D.IDENTITY
	b.bake(self, "Desk", paint, 60, false)
	var drawn: MeshInstance3D = get_child(-1)
	var body := StaticBody3D.new()
	body.name = "Desk solid"
	body.collision_layer = Layers.FURNITURE | Layers.HAND_WORLD
	body.collision_mask = 0
	body.set_meta("surface", "wood")
	body.set_meta("prop", drawn)
	var faces := ConcavePolygonShape3D.new()
	faces.set_faces(drawn.mesh.get_faces())
	var collider := CollisionShape3D.new()
	collider.shape = faces
	body.add_child(collider)
	add_child(body)
	b = Batch.new()
	b.frame = _desk_top()
	b.box(Vector3(0, .0, .003), Vector3(.37, .33, .012), Civic.GOLD)
	b.panel(0, .0, .0095, .35, .31, Color("ffd773"))
	b.lettering("IN CASE OF", Vector3(0, .105, .011), .29, .058, Civic.EDGE)
	b.lettering("2026,", Vector3(0, .028, .011), .20, .064, Civic.EDGE)
	b.lettering("PULL", Vector3(0, -.075, .011), .27, .105, RED)
	b.bake(self, "Plate", _alarm, 60, false)


# A picture of a bucket, flat on the desk.
func _little_bucket(b: Batch, at: Vector3, size: float) -> void:
	var tint := Color("eaf4ff")
	b.face(at + Vector3(-.035, 0, 0) * size, at + Vector3(.035, 0, 0) * size, at + Vector3(.05, .09, 0) * size,
			tint, at + Vector3(-.05, .09, 0) * size)
	b.box(at + Vector3(0, .095, 0) * size, Vector3(.115 * size, .012, .003), tint)


# A brass cap in a collar. Its sides are darker than its top, so it still looks round when it is lit.
func _start_button() -> void:
	var desk := Node3D.new()
	desk.transform = _desk_top()
	_controls.add_child(desk)
	var b := Batch.new()
	for i in 24:
		var p := Vector3.UP.rotated(Vector3.BACK, TAU * i / 24)
		var q := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 24)
		var low := Vector3.FORWARD * .022
		var top := Vector3.BACK * .022
		b.face(p * .060 + low, q * .060 + low, q * .054 + top * .6, Color("8f5a1a"), p * .054 + top * .6)
		b.face(p * .054 + top * .6, q * .054 + top * .6, q * .044 + top, Color("fff0b0"), p * .044 + top)
		b.face(top, p * .044 + top, q * .044 + top, Color("f2b23a"))
	b.bake(desk, "START button", _lamp, 60, false)
	var part: MeshInstance3D = desk.get_child(-1)
	part.position = Vector3(-SIDE, .035, .024)
	Trim.solid(part)
	start = PushButton.new()
	part.add_child(start)
	start.build(Vector3.FORWARD, .014)


# A bar on two arms that slides down its slots. Only a hand that takes it moves it.
func _pull(parent: Node3D, tint: Color, paint: Material, with_bucket: bool) -> PushButton:
	var b := Batch.new()
	b.box(Vector3.ZERO, Vector3(.22, .036, .036), tint)
	for side: int in [-1, 1]:
		b.box(Vector3(side * .07, 0, -.105), Vector3(.022, .022, .21), Civic.STONE)
		b.box(Vector3(side * .104, 0, 0), Vector3(.02, .044, .044), tint.lightened(.25))
	if with_bucket:
		const SIDES := 12
		for i in SIDES:
			var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / SIDES)
			var c := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
			var low := Vector3.UP * .018
			var top := Vector3.UP * .098
			b.face(a * .031 + low, c * .031 + low, c * .043 + top, tint.lightened(.12), a * .043 + top)
			b.face(Vector3.UP * .088, a * .043 + top, c * .043 + top, Color("9fd6f2"))
	b.bake(parent, "Bucket pull" if with_bucket else "Red handle", paint, 60, false)
	var bar: MeshInstance3D = parent.get_child(-1)
	bar.position = Vector3(SIDE if with_bucket else 0.0, .86, OUT)
	Trim.solid(bar)
	var pull := PushButton.new()
	bar.add_child(pull)
	pull.build(DOWN, TUG)
	pull.by_grab = true
	pull.grip.within = .07
	return pull


func _stay(pull: PushButton, what: Signal) -> void:
	if not pull.stays:
		pull.stays = true    # it stays down until the show starts over
		what.emit()


func rest() -> void:
	for pull: PushButton in [handle, pail]:
		if pull.grip.holder:
			PushButton.grabber.finish_action(pull.grip.holder)    # it goes out of the hand that still has it
		pull.stays = false
		pull.down = false
		pull.depth = 0.0
		pull.part.position = Vector3(pull.part.position.x, .86, OUT)
	pop(-1.0)


# The red handle, so many seconds after it was let out. It springs, and cannot be taken before it is there.
func pop(since: float) -> void:
	var far := 1.0 - exp(-13.0 * since) * cos(24.0 * since) if since > 0.0 else 0.0
	_slide.position.z = lerpf(IN - OUT, 0.0, far)
	_slide.visible = since > 0.0
	handle.grip.enabled = since > .1
	_alarm.set_shader_parameter("power", 1.7 if since > 0.0 else .2)


# START: 0 without power, a glow while it waits, and bright during a show.
func lit(much: float) -> void:
	if _lamp.get_shader_parameter("power") != much:    # asked in every tick of the fall
		_lamp.set_shader_parameter("power", much)
