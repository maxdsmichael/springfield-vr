# A tracked knuckle can cross the surface even after the visible hand has stopped.
# Keep the previous point in tracking space so stick movement and snap turns cannot make a rap.
# A struck part with a "knocked" meta (a Callable taking the point and the speed) is told of the rap.
class_name SurfaceKnocks
extends RefCounted

var finger: CollisionShape3D   # follows the index finger as the hand opens or closes
var _previous := PackedVector3Array()
var _contact := Vector3.INF
var _normal := Vector3.ZERO
var _quiet := 0.0


func step(space: PhysicsDirectSpaceState3D, tracking: Transform3D, knuckle: Vector3, dt: float, palm := Vector3.INF, fingers := Vector3.INF, hand: XRController3D = null) -> void:
	var points := PackedVector3Array([knuckle])
	if palm.is_finite():
		points.append(palm)
	if fingers.is_finite():
		points.append(fingers)
	var last := _previous
	_previous = points
	if last.size() != points.size():
		return
	_quiet = maxf(0, _quiet - dt)
	if _contact.is_finite():
		var away := tracking * last[0] - _contact
		if away.dot(_normal) < 0.065 and away.slide(_normal).length() < 0.20:
			return
		_contact = Vector3.INF
	if _quiet > 0:
		return
	for i in points.size():
		var start := tracking * last[i]
		var finish := tracking * points[i]
		var travel := finish - start
		if travel.length() < Door.KNOCK_SPEED * dt or travel.length() > 0.18:
			continue
		var query := PhysicsRayQueryParameters3D.create(start, finish + travel.normalized() * 0.018,
				Layers.HAND_WORLD | Layers.MOVING | Layers.HINGED | Layers.ITEMS | Layers.CLOTH_SOUND)
		query.hit_back_faces = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit.normal
		var speed := -travel.dot(normal) / dt
		if speed < Door.KNOCK_SPEED:
			continue
		_contact = hit.position
		_normal = normal
		_quiet = Door.KNOCK_GAP
		# Loose props carry their mesh on the Holdable, without a "prop" entry.
		var part: Node = hit.collider.get_meta("prop") if hit.collider.has_meta("prop") else null
		if part and part.has_meta("knocked"):   # a part that sounds for itself (a door chime's tube) is told how hard
			part.get_meta("knocked").call(hit.position, speed)
		var cue := Matter.knock_on(hit.collider, hit.shape, "", hit.position)
		if not cue.is_empty():
			var hard := clampf((speed - Door.KNOCK_SPEED) / (Door.KNOCK_HARD - Door.KNOCK_SPEED), 0, 1)
			Matter.play_contact(cue, hit.collider, hand, hit.position, hit.position + hit.normal * 0.015, lerpf(-20.0, -6.0, hard))
		return


func reset() -> void:
	_previous.clear()
	_contact = Vector3.INF
	_quiet = 0.0
