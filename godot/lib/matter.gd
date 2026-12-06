# What a loose thing is made of: how heavy it is, how it bounces and how it slides.
#
# A room spec names one with "material" on a grabbable prop or a loose part (docs/room-spec.md).
# "mass" there, in kilograms, overrides the weight worked out here. Nothing named: wood.
#
# Each line: kilograms for a cubic metre of its bounding box (most things are part air), bounce
# (0 lands dead, 1 keeps all its speed), and friction (0 ice, 1 rubber on a table).
class_name Matter
extends RefCounted

const KINDS := {
	"wood": [40.0, 0.2, 0.6],
	"metal": [150.0, 0.15, 0.4],
	"glass": [400.0, 0.1, 0.4],
	"ceramic": [500.0, 0.1, 0.5],
	"plastic": [80.0, 0.35, 0.5],
	"rubber": [300.0, 0.8, 0.9],
	"paper": [100.0, 0.05, 0.6],
	"cloth": [30.0, 0.0, 0.9],
}


# Give a body the weight and feel of what the part's extras say it is made of.
static func apply(body: RigidBody3D, size: AABB, info: Dictionary) -> void:
	var kind: Array = KINDS[info.get("material", "wood")]
	body.mass = info.get("mass", clampf(size.get_volume() * kind[0], 0.05, 12.0))
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.bounce = kind[1]
	body.physics_material_override.friction = kind[2]
