# The dial, ticking and time setting are shared with the living room clock.
extends "res://behaviours/mantel_clock.gd"

var pendulum := Node3D.new()
var _elapsed := 0.0


func setup(prop: Node3D, main: Node) -> void:
	super.setup(prop, main)
	var rod := prop.find_child("moving pendulum rod", false, false) as MeshInstance3D
	var bob := prop.find_child("moving pendulum bob", false, false) as MeshInstance3D
	prop.add_child(pendulum)
	var box := rod.mesh.get_aabb()
	pendulum.global_position = rod.global_transform * (box.get_center() + Vector3.UP * box.size.y / 2)
	rod.reparent(pendulum)
	bob.reparent(pendulum)
	_tick.pitch_scale = 0.78


# One second from one side to the other, in step with the tick. Use the room's
# physics clock so the motion sleeps with the room even while the minute hand is idle.
func _physics_process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, 2.0)
	# The case can face any wall. Swing in the plane of the dial.
	pendulum.global_basis = Basis(_axis, 0.088 * cos(PI * _elapsed))
