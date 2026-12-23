# A drawing for the PC of something that a script builds (docs/pc-props.md). The Quest keeps the plain shape, so load the
# files of this folder only where Settings.pc_detail is on: load("res://lib/pc_shapes/cords.gd").plug(part, colour)
extends "res://town/exteriors/solids.gd"

static var _paint: StandardMaterial3D


# Every colour is in the corners, so all drawings share one paint.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = .8
	return _paint


# The part wears this drawing from now on. With `own` it keeps the paint that a script gave it, one stuff all over.
func dress(part: MeshInstance3D, own := "") -> void:
	part.mesh = mesh_with(paint())
	if own:
		part.mesh.surface_set_material(0, null)
		Stuff.whole(part, own)
	else:
		part.material_override = null
		Stuff.show(part, 0)


# A body with round corners that changes its size on its way: each layer is (distance along the axis, size, radius of the
# corners), and a Color changes the paint from there on.
func body(at: Vector3, axis: Vector3, up: Vector3, layers: Array, steps := 4) -> void:
	var out := axis.normalized()
	var side := up.cross(out).normalized()
	var high := out.cross(side)
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	var tint := Color.WHITE
	for layer: Variant in layers:
		if layer is Color:
			tint = layer
			continue
		var ring := PackedVector3Array()
		for p in plate(layer[1], layer[2], steps):
			ring.push_back(at + out * layer[0] + side * p.x + high * p.y)
		rings.push_back(ring)
		tints.push_back(tint)
	for end in 2:                # shut both ends
		var ring := rings[-end]
		var middle := Vector3.ZERO
		for p in ring:
			middle += p / ring.size()
		var point := PackedVector3Array()
		point.resize(ring.size())
		point.fill(middle)
		rings.insert(rings.size() if end else 0, point)
		tints.insert(tints.size() if end else 0, tints[-end])
	skin(rings, tints, out)
