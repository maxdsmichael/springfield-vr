# A tracked knuckle can cross the surface even after the visible hand has stopped.
# Keep the previous point in tracking space so stick movement and snap turns cannot make a rap.
class_name SurfaceKnocks
extends RefCounted

var previous := Vector3.INF
var _contact := Vector3.INF
var _normal := Vector3.ZERO
var _quiet := 0.0


func step(space: PhysicsDirectSpaceState3D, tracking: Transform3D, knuckle: Vector3, dt: float) -> void:
	var start := tracking * previous if previous.is_finite() else tracking * knuckle
	previous = knuckle
	var finish := tracking * knuckle
	var travel := finish - start
	_quiet = maxf(0, _quiet - dt)
	if _contact.is_finite():
		# A hand must pull back from the surface before another hit. Sliding along it is quiet.
		var away := start - _contact
		if away.dot(_normal) < 0.045 and away.slide(_normal).length() < 0.20:
			return
		_contact = Vector3.INF
	if _quiet > 0 or travel.length() < Door.KNOCK_SPEED * dt or travel.length() > 0.18:
		return
	var query := PhysicsRayQueryParameters3D.create(start, finish + travel.normalized() * 0.018,
			Layers.HAND_WORLD | Layers.MOVING | Layers.HINGED | Layers.ITEMS)
	query.hit_back_faces = false
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var normal: Vector3 = hit.normal
	var speed := -travel.dot(normal) / dt
	if speed < Door.KNOCK_SPEED:
		return
	_contact = hit.position
	_normal = normal
	_quiet = Door.KNOCK_GAP
	var cue := Matter.knock_on(hit.collider)
	if not cue.is_empty():
		var hard := clampf((speed - Door.KNOCK_SPEED) / (Door.KNOCK_HARD - Door.KNOCK_SPEED), 0, 1)
		Sounds.play(cue, hit.position, lerpf(-14, 0, hard), randf_range(0.97, 1.03))


func reset() -> void:
	previous = Vector3.INF
	_contact = Vector3.INF
	_quiet = 0.0
