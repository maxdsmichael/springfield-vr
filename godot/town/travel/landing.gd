# Shared by the aiming preview and the final check at blackout.
extends RefCounted

const BLOCKERS := Layers.WORLD | Layers.DOORS | Layers.FURNITURE | Layers.STEPS
const EDGES := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
const RADIUS := 0.16
const LEVEL := 0.92    # a street, a kerb ramp or a lawn you can stand on, up to about 23 degrees

var _ray := PhysicsRayQueryParameters3D.new()
var _clearance := PhysicsShapeQueryParameters3D.new()
var _column := CylinderShape3D.new()


func _init() -> void:
	_column.radius = RADIUS
	_clearance.shape = _column
	_clearance.collision_mask = BLOCKERS
	_ray.hit_from_inside = true


func cast(space: PhysicsDirectSpaceState3D, start: Vector3, finish: Vector3, mask := BLOCKERS) -> Dictionary:
	_ray.from = start
	_ray.to = finish
	_ray.collision_mask = mask
	return space.intersect_ray(_ray)


# Named jumps omit the eye. Short hops require an unobstructed path from
# the headset even if the aiming controller is poking through a closed door.
func check(space: PhysicsDirectSpaceState3D, target: Vector3, height: float, eye := Vector3.INF) -> Vector3:
	var support := cast(space, target + Vector3.UP * 0.1, target + Vector3.DOWN * 0.13)
	if not _floor(support):
		return Vector3.INF
	var feet: Vector3 = support.position
	# On a slope one side of your feet is this much higher than the middle.
	var rise := RADIUS * sqrt(maxf(0.0, 1.0 / (support.normal.y * support.normal.y) - 1.0))
	for direction: Vector3 in EDGES:
		var p := feet + direction * RADIUS
		if not _floor(cast(space, p + Vector3.UP * (0.045 + rise), p + Vector3.DOWN * (0.045 + rise))):
			return Vector3.INF
	_column.height = maxf(1.8, height + 0.15)
	_clearance.transform.origin = feet + Vector3.UP * (_column.height * 0.5 + 0.025 + rise)
	if not space.intersect_shape(_clearance, 1).is_empty():
		return Vector3.INF
	if eye.is_finite():
		if not cast(space, eye, feet + Vector3.UP * 0.08).is_empty():
			return Vector3.INF
		if not cast(space, eye, feet + Vector3.UP * height).is_empty():
			return Vector3.INF
	return feet


func _floor(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.normal.y > LEVEL and \
			((hit.collider.collision_layer & Layers.WORLD) != 0 or hit.collider.has_meta(&"safety_ground"))    # or the slope at a kerb
