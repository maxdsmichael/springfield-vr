# Local metres in the cloth plane. Ball 0 is the cue ball. Only a live shot advances time.
extends RefCounted

signal impact(kind: String, where: Vector2, speed: float)
signal sunk(ball: int, pocket: int)

const R := 0.028575
const D := 2.0 * R
const X := 1.12
const Z := 0.56
const FOOT := Vector2(X / 2, 0)
const HEAD := -FOOT
const SIDE := 0.070
const CORNER := 0.090
const JAW := 0.010
const POCKETS := [Vector2(-X, -Z), Vector2(0, -Z), Vector2(X, -Z),
		Vector2(-X, Z), Vector2(0, Z), Vector2(X, Z)]
const NAMES := ["west • bar", "side • bar", "east • bar", "west • booths", "side • booths", "east • booths"]
const CLOTH := 0.19
const SLIDE := 1.95
const MAX_SPEED := 7.5

var pos := PackedVector2Array()
var vel := PackedVector2Array()
# Rim speed in the direction of travel for pure roll. It survives a collision,
# so a sliding cue ball can stop dead, follow through or draw back.
var roll := PackedVector2Array()
var side := PackedFloat32Array()
var live := PackedByteArray()
var moving := false
var first := -1
var rail_after := false
var pots: Array[int] = []
var holes: Array[int] = []


func _init() -> void:
	pos.resize(16)
	vel.resize(16)
	roll.resize(16)
	side.resize(16)
	live.resize(16)


func clear() -> void:
	live.fill(0)
	stop()
	first = -1
	rail_after = false
	pots.clear()
	holes.clear()


func stop() -> void:
	vel.fill(Vector2.ZERO)
	roll.fill(Vector2.ZERO)
	side.fill(0.0)
	moving = false


func place(ball: int, p: Vector2) -> void:
	pos[ball] = p
	live[ball] = 1
	vel[ball] = Vector2.ZERO
	roll[ball] = Vector2.ZERO
	side[ball] = 0


func free_at(ball: int, p: Vector2) -> bool:
	if absf(p.x) > X - R or absf(p.y) > Z - R:
		return false
	if absf(p.y) > Z - 0.055 and (absf(p.x) < SIDE or absf(p.x) > X - CORNER):
		return false
	for i in 16:
		if i != ball and live[i] and pos[i].distance_squared_to(p) < D * D:
			return false
	return true


func spot(ball: int, start := FOOT) -> void:
	# Try the long string first, then either side when a full rack is in the way.
	for row in 9:
		for col in 37:
			var p := start + Vector2((col + 1) / 2 * (1 if col % 2 else -1), row) * (D + 0.0005)
			if free_at(ball, p):
				place(ball, p)
				return


func strike(direction: Vector2, speed: float, offset: Vector2) -> void:
	if moving or not live[0] or direction.is_zero_approx():
		return
	pots.clear()
	holes.clear()
	first = -1
	rail_after = false
	vel[0] = direction.normalized() * clampf(speed, 0.08, MAX_SPEED)
	var contact := offset.limit_length(0.54)
	roll[0] = vel[0] * (2.5 * contact.y)
	side[0] = vel[0].length() * contact.x * 2.5
	moving = true
	impact.emit("cue", pos[0], vel[0].length())


func advance(seconds: float) -> void:
	# Re-evaluate after each substep. Even a break moves less than half a
	# radius before testing contacts, including the rounded cushion jaws.
	var left := seconds
	while moving and left > 0.000001:
		var fastest := 0.0
		for i in 16:
			if live[i]:
				fastest = maxf(fastest, vel[i].length_squared())
		var dt := minf(left, 0.012 / maxf(sqrt(fastest), 0.5))
		left -= dt
		moving = false
		for i in 16:
			if not live[i] or (vel[i] == Vector2.ZERO and roll[i] == Vector2.ZERO):
				continue
			_cloth(i, dt)
			pos[i] += vel[i] * dt
			if absf(pos[i].x) >= X - R or absf(pos[i].y) >= Z - R:
				_cushions(i)
			if live[i] and (vel[i] != Vector2.ZERO or roll[i] != Vector2.ZERO):
				moving = true
		if moving:
			_contacts(dt)


func _cloth(i: int, dt: float) -> void:
	var slip := vel[i] - roll[i]
	if slip.length_squared() > 0.000001:
		var friction := (slip / 3.5).limit_length(SLIDE * dt)
		vel[i] -= friction
		roll[i] += 2.5 * friction
	else:
		vel[i] = vel[i].move_toward(Vector2.ZERO, CLOTH * dt)
		roll[i] = vel[i]
		if vel[i] == Vector2.ZERO:
			side[i] = 0
	side[i] = move_toward(side[i], 0.0, 0.40 * dt)


func _contacts(dt: float) -> void:
	for i in 15:
		if not live[i]:
			continue
		for j in range(i + 1, 16):
			if not live[j]:
				continue
			var sep := pos[j] - pos[i]
			if sep.length_squared() >= D * D:
				continue
			# Rewind to the instant of contact. Using the end-of-step normal
			# makes thin cuts depend on frame rate, especially on long shots.
			var relative := vel[i] - vel[j]
			var along := sep.dot(relative)
			var rate := relative.length_squared()
			var back := 0.0
			if rate > 0.000001:
				back = minf(dt, (sqrt(along * along + rate * (D * D - sep.length_squared())) - along) / rate)
				sep += relative * back
			var length := sep.length()
			var normal := sep / length if length > 0.00001 else Vector2.RIGHT
			var correction := normal * ((D - length) * 0.5)
			pos[i] -= correction
			pos[j] += correction
			var closing := (vel[i] - vel[j]).dot(normal)
			if closing <= 0:
				continue
			if i == 0 and first < 0:
				first = j
			# Equal masses. Cap the tangential impulse (cut and spin throw).
			var tangent := Vector2(-normal.y, normal.x)
			var slip := (vel[i] - vel[j]).dot(tangent) + side[i] + side[j]
			var drag := clampf(slip / 7.0, -0.035 * closing, 0.035 * closing)
			var impulse := 0.978 * closing * normal + drag * tangent
			vel[i] -= impulse
			vel[j] += impulse
			pos[i] -= impulse * back
			pos[j] += impulse * back
			side[i] -= 2.5 * drag
			side[j] -= 2.5 * drag
			if closing > 0.055:
				impact.emit("ball", (pos[i] + pos[j]) * 0.5, closing)


func _cushions(i: int) -> void:
	var p := pos[i]
	var x := absf(p.x)
	var z := absf(p.y)
	var sx := -1.0 if p.x < 0 else 1.0
	var sz := -1.0 if p.y < 0 else 1.0
	if z > Z - R:
		if x >= SIDE and x <= X - CORNER:
			_rebound(i, Vector2(0, -sz), z - Z + R)
		else:
			_jaw(i, Vector2(sx * (SIDE if x < SIDE else X - CORNER), sz * (Z + JAW)))
	if x > X - R:
		if z <= Z - CORNER:
			_rebound(i, Vector2(-sx, 0), x - X + R)
		else:
			_jaw(i, Vector2(sx * (X + JAW), sz * (Z - CORNER)))
	# Once the centre crosses the lip it falls. A shallow approach can
	# clip the opposite jaw and come back out onto the cloth.
	p = pos[i]
	x = absf(p.x)
	z = absf(p.y)
	var centre := x < SIDE and z > Z + 0.002
	var corner := x + z > X + Z - 0.044 and x > X - CORNER and z > Z - CORNER
	if centre or corner or x > X + R or z > Z + R:
		var hole := (3 if p.y > 0 else 0) + (1 if x < SIDE else (0 if p.x < 0 else 2))
		live[i] = 0
		pots.append(i)
		holes.append(hole)
		impact.emit("pocket", POCKETS[hole], vel[i].length())
		sunk.emit(i, hole)


func _jaw(i: int, jaw: Vector2) -> void:
	var diff := pos[i] - jaw
	var distance := diff.length()
	if distance < R + JAW:
		_rebound(i, diff.normalized(), R + JAW - distance)


func _rebound(i: int, normal: Vector2, overlap: float) -> void:
	pos[i] += normal * overlap
	var speed := -vel[i].dot(normal)
	if speed <= 0:
		return
	rail_after = rail_after or first >= 0
	var tangent := Vector2(-normal.y, normal.x)
	var slip := vel[i].dot(tangent) - side[i]
	var kick := clampf(slip / 3.5, -0.18 * speed, 0.18 * speed)
	vel[i] += normal * (1.78 * speed) - tangent * kick
	side[i] += 2.5 * kick
	roll[i] *= 0.6
	if speed > 0.065:
		impact.emit("rail", pos[i], speed)
