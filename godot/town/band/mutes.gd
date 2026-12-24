# Straight and cup mutes belong to the player, not to individual notes.
# Their local +Z is out of the bell. At rest they stand on their bases.
extends RefCounted
const Shop := preload("res://town/band/workshop.gd")
const Parts := preload("res://town/band/parts.gd")
const S := Shop.S
const BASE := .112
const PULL := .115

class Change:
	var fetch: float
	var seated: float
	var release: float
	var clear: float

var prop: MeshInstance3D
var cues: Array[Change] = []
var current := 0
var bell: Vector3
var floor_pose: Transform3D
var size: float


# Only supply the hardware actually called for in this part.
static func prepare(parent: Node3D, shop: Shop, line: Array, rim: Vector3, large: bool) -> Array:
	var rack := []
	for style in [1, 2]:
		var player := new()
		player._plan(line, style)
		if player.cues.is_empty():
			continue
		player.size = 1.14 if large else .825
		player.bell = rim
		player.prop = shop.part(parent, "Cup mute" if style == 2 else "Straight mute",
				_shape.bind(style == 2))
		var pos := Vector3(.284 if large else .193, BASE * player.size, .316 if style == 1 else .505)
		player.floor_pose = Transform3D(Basis(Vector3.RIGHT, PI * .5).scaled_local(
				Vector3.ONE * player.size), pos)
		player.prop.transform = player.floor_pose
		rack.append(player)
	return rack


func _plan(line: Array, style: int) -> void:
	var last := 0.
	var cue: Change
	for n: Parts.Note in line:
		if n.style == style:
			if not cue:
				cue = Change.new()
				cue.seated = n.start - minf(.12, maxf(0., n.start - last) * .12)
				cue.fetch = maxf(last, cue.seated - .83)
				cues.append(cue)
		elif cue:
			# The quick cup-to-open change has barely a breath. Pull
			# straight out first, then take time to put the mute down.
			var gap := maxf(0., n.start - last)
			cue.release = last + minf(.26, gap * .2)
			cue.clear = minf(n.start, cue.release + .155)
			cue = null
		last = minf(n.end, n.gate) if n.gate > n.start else n.end
	if cue:
		cue.release = last + .22
		cue.clear = cue.release + .155


func move(time: float, body: Transform3D) -> void:
	if time < 0.:
		current = 0
		prop.transform = floor_pose
		return
	while current < cues.size() and time > cues[current].clear + .73:
		current += 1
		prop.transform = floor_pose
	if current >= cues.size():
		return
	var cue := cues[current]
	if time < cue.fetch:
		return
	var at := Transform3D(body.basis.scaled_local(Vector3.ONE * size), body * bell)
	if time >= cue.seated and time <= cue.release:
		prop.transform = at
		return
	var lift: float
	var pull: float
	if time < cue.seated:
		var f := inverse_lerp(cue.fetch, cue.seated, time)
		lift = smoothstep(0., .81, f)
		pull = 1. - smoothstep(.81, 1., f)
	else:
		lift = 1. - smoothstep(cue.clear, cue.clear + .73, time)
		pull = smoothstep(cue.release, cue.clear, time) if cue.clear > cue.release else 1.
	at.origin += body.basis.z * (PULL * size * pull)
	# Carry round the outer edge of the music desk, away from the slide.
	var pose := floor_pose.interpolate_with(at, lift)
	pose.origin.x += .174 * sin(PI * lift)
	pose.origin.z -= .296 * sin(PI * lift)
	pose.origin.y += .088 * sin(PI * lift)
	prop.transform = pose


static func _shape(cup: bool) -> S:
	var b := S.new()
	var nickel := Color("c3c7d2")
	var alloy := Color("9198ac")
	b.turn(Vector3.ZERO, Vector3.BACK, [Shop.I, Vector2(0, -.057), Vector2(.012, -.066),
			nickel, Vector2(.015, -.066), Vector2(.018, -.040), Vector2(.026, .004),
			alloy, Vector2(.040, .048), nickel, Vector2(.054, .096), Vector2(.054, .105),
			Shop.T, Vector2(.056, .106), Vector2(.056, BASE), Vector2(.046, BASE),
			alloy, Vector2(.045, .109), Vector2(0, .109)], 28)
	for j in 3:
		var up := Vector3.UP.rotated(Vector3.BACK, j * TAU / 3.)
		b.rod(up * .018 - Vector3.BACK * .048, up * .029 + Vector3.BACK * .006,
				.0048, Color("c38a51"), 8)
	if cup:
		b.turn(Vector3.ZERO, Vector3.BACK, [Shop.T, Vector2(.035, .033), Vector2(.065, .026),
				Vector2(.081, .016), Shop.I, Vector2(.082, .010), Vector2(.087, .010),
				Shop.V, Vector2(.087, .020), Vector2(.079, .041), Vector2(.055, .066),
				nickel, Vector2(.044, .070)], 32)
	else:
		for z: float in [.067, .074]:
			b.hoop(Vector3.BACK * z, Vector3.BACK, .040 + (z - .048) * .29, .0018, Shop.V, 24, 5)
	return b
