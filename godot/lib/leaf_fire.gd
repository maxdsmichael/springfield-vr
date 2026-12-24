# What burning leaves have of their own: the ash they leave, and how they crackle. The rest is as for
# anything else (lib/blaze.gd): each square of the lawn with leaves in it, and what lies in the trash can,
# is a patch (burn_leaves.gd) that a flame, an ember or a burning fence can light.
extends Node3D

const Piles := preload("res://lib/burn_leaves.gd")
const VOICES := 4
const ASH := 96
const TOP := 0.55          # no pile stands higher than this in the world
const NEAR := 1.2          # metres: what burns this near a voice is heard in it


class Voice:
	var player := AudioStreamPlayer3D.new()
	var power := 0.0       # kilowatts burning round it, when they were last counted


var field: Node
var burnt := 0
var _house: House
var _voices: Array[Voice] = []
var _due := 0.0
var _ash: MultiMesh
var _ash_count := 0
var _can_ash: MeshInstance3D
var _has_can_ash := false


func setup(leaves: Node, house: House) -> void:
	set_process(false)
	field = leaves
	_house = house
	for i in VOICES:
		var voice := Voice.new()
		voice.player.stream = Sounds.looping("leaf_burn")
		voice.player.unit_size = 2.1
		voice.player.max_distance = 20
		add_child(voice.player)
		_voices.append(voice)
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	var draw := MultiMeshInstance3D.new()
	_ash = MultiMesh.new()
	_ash.transform_format = MultiMesh.TRANSFORM_3D
	_ash.use_colors = true
	_ash.mesh = ball
	_ash.instance_count = ASH
	_ash.visible_instance_count = 0
	draw.multimesh = _ash
	draw.material_override = paint
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)
	if field.can:
		_can_ash = MeshInstance3D.new()
		_can_ash.set_meta("no_ink", true)
		_can_ash.mesh = ball
		var grey := StandardMaterial3D.new()
		grey.albedo_color = Color("#645960")
		grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_can_ash.material_override = grey
		_can_ash.position = Vector3.UP * .043
		_can_ash.scale = Vector3(.326,.046,.326)
		_can_ash.hide()
		field.can.add_child(_can_ash)


# There are leaves to burn only in autumn.
func season(autumn: bool) -> void:
	Fire.blaze.litter = self if autumn else null
	Fire.waits(self, autumn)
	if _can_ash:
		_can_ash.visible = autumn and _has_can_ash
	if not autumn:
		stop()


func stop() -> void:
	for skin in _alight():
		Fire.blaze.drop(skin)
	for voice in _voices:
		voice.player.stop()
	_rest()


func tidy() -> void:
	stop()
	burnt = 0
	_ash_count = 0
	_has_can_ash = false
	if _ash:
		_ash.visible_instance_count = 0
	if _can_ash:
		_can_ash.hide()


# --- the piles ---

func _piles(in_can: bool) -> Piles:
	var key := _can_ash.get_instance_id() if in_can else get_instance_id()
	var known: Piles = Fire.blaze.skins.get(key)
	if known == null:
		known = Piles.new()
		known.lay(field, in_can)
		Fire.blaze.skins[key] = known
	return known


# The two there are, or fewer: neither is made before fire or water comes near.
func _alight() -> Array[Piles]:
	var all: Array[Piles] = []
	for key: Node in [self, _can_ash]:
		var known: Piles = Fire.blaze.skins.get(key.get_instance_id()) if key else null
		if known:
			all.append(known)
	return all


func _pile_of(leaf) -> Piles.Pile:
	if leaf.stored:
		return _piles(true).pile_at(Vector3i.ZERO)
	var key: Vector2i = field._key(leaf.point)
	return _piles(false).pile_at(Vector3i(key.x, 0, key.y))


# The leaves that heat gets at where it strikes `body`, or null. What strikes the inside of the can goes
# through the leaves in it. Its outside keeps them safe, and so does a board laid over its mouth.
func struck(body: Object, at: Vector3, out: Vector3) -> Piles.Pile:
	if body == field.can:
		at += out * 0.03
		return _piles(true).pile_at(Vector3i.ZERO) if field.at_can(at) else null
	return lies_at(at, body) if out.y > 0.5 else null


# The leaves that something comes down on at a place, on top of `on`, or null. A lid or a tray that lies on
# them keeps them safe.
func lies_at(at: Vector3, on: Object = null) -> Piles.Pile:
	if field.at_can(at):
		return _piles(true).pile_at(Vector3i.ZERO) if on == null or on == field.can else null
	if on is RigidBody3D:
		return null
	var leaf = field.nearest(at, .105) if at.y < TOP else null
	return _pile_of(leaf) if leaf else null


func within(at: Vector3, radius: float, on: Object) -> Array[Piles.Cell]:
	if field.at_can(at):
		var only: Array[Piles.Cell] = []
		if on == field.can:
			only.append(_piles(true).pile_at(Vector3i.ZERO))
		return only
	if on is RigidBody3D:
		return []
	return _piles(false).cells_within(at, Vector3.UP, radius)


# A flame has come near (lib/blaze.gd). It warms what it licks at of them, and fluid on them catches.
func kindle(by: Fire.Flame) -> bool:
	if by.along != Vector3.ZERO or by.cell and by.cell.skin is Piles:   # these are told what they reach
		return false
	var in_can: bool = field.at_can(by.spot)
	if not in_can and by.spot.y > TOP:
		return false
	var leaf = field.contents.back() if in_can else field.nearest(by.spot, .14)
	if leaf == null:
		return false
	var pile := _pile_of(leaf)
	if pile.flame:
		return true
	var top: Vector3 = field.can_surface() if in_can else leaf.point + Vector3.UP * field._depth(leaf.layer)
	if leaf.fuel > 0.0 and Fire.licks(by, top, .14):
		Fire.blaze.start(pile)
		return true
	if not Fire.blaze.open_way(by, top):   # not through a tray
		return false
	var area := by.tall * by.strength * by.wide
	var off := maxf(by.spot.distance_to(top) - by.wide * .5, 0.0)
	Fire.blaze.warm(pile, Fire.blaze.GLOWS * by.fierce * area / (PI * off * off + area), by.lasts, maxf(by.wide, .03))
	return true


# Burning fluid has come down on them.
func ignite(point: Vector3) -> bool:
	var pile := lies_at(point) if field.visible else null
	return pile != null and Fire.blaze.start(pile)


# Whether a leaf lies in a fire: raked or blown away, it carries it along.
func burns(leaf) -> bool:
	var known: Piles = Fire.blaze.skins.get(_can_ash.get_instance_id() if leaf.stored else get_instance_id())
	return known != null and known.burning > 0 and _pile_of(leaf).flame != null


# And lights what it comes down on.
func brings(leaf) -> void:
	leaf.alight = false
	var pile := _pile_of(leaf)
	if pile and pile.flame == null:
		Fire.blaze.warm(pile, 45.0, 1.0, .05, true)


func ash(leaf) -> void:
	if leaf.stored:
		_has_can_ash = true
		_can_ash.show()
	else:
		var slot := _ash_count % ASH
		_ash_count += 1
		var pose := Basis(Vector3.UP, leaf.yaw).scaled(Vector3(.16, .023, .12))
		_ash.set_instance_transform(slot, Transform3D(pose, leaf.point + Vector3.UP * .008))
		_ash.set_instance_color(slot, Color("#443940") if burnt % 2 else Color("#867A77"))
		_ash.visible_instance_count = mini(ASH, _ash.visible_instance_count + 1)
	burnt += 1


# --- how they crackle ---

# Each fire has a voice, as long as there are some. It stays where that fire began.
func _process(dt: float) -> void:
	_due -= dt
	if _due <= 0.0:
		_due = .12
		_listen()
	var heard := false
	for voice in _voices:
		var player := voice.player
		if not player.playing:
			continue
		var loud := -10.0 + 7.0 * minf(1.0, voice.power / 25.0) if voice.power > 0.0 else -60.0
		player.volume_db = move_toward(player.volume_db, loud, dt * 45.0)
		player.pitch_scale = .93 + .13 * minf(1.0, voice.power / 60.0)
		if voice.power == 0.0 and player.volume_db < -50.0:
			player.stop()
		else:
			heard = true
	if not heard:
		_rest()


# The next fire is heard at once.
func _rest() -> void:
	_due = 0.0
	set_process(false)


func _listen() -> void:
	for voice in _voices:
		voice.power = 0.0
	for skin in _alight():
		if skin.burning > 0:
			for pile: Piles.Pile in skin.cells.values():
				if pile.flame:
					_hear(pile, skin.in_can)


func _hear(pile: Piles.Pile, in_can: bool) -> void:
	var at := pile.where()
	var idle: Voice = null
	for voice in _voices:
		if not voice.player.playing:
			idle = voice
		elif voice.player.global_position.distance_to(at) < NEAR:
			if in_can:
				voice.player.global_position = at
			voice.power += pile.flame.power * pile.flame.strength
			return
	if idle:
		idle.power = pile.flame.power * pile.flame.strength
		idle.player.global_position = at
		idle.player.volume_db = -11
		_house.walls.place(idle.player)
		if idle.player.stream:
			# Starting at the beginning avoids a seek in a long Ogg at ignition.
			idle.player.play()
