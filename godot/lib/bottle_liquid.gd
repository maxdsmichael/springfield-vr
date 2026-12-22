# A closed volume just inside the glass. The same cross-sections give us
# both the mesh and the height of the liquid at any angle.
extends MeshInstance3D

const PROFILE := [
	Vector2(0, -0.098), Vector2(0.030, -0.098), Vector2(0.030, 0.005),
	Vector2(0.026, 0.025), Vector2(0.014, 0.050), Vector2(0.011, 0.100),
	Vector2(0, 0.100),
]
const FULL := 0.94   # leave an air pocket even in a fresh bottle
const ANGLES := 30   # every three degrees from upright to horizontal
const LEVELS := 128
const BINS := 128
const EXTENT := 0.105

static var _heights: Array[PackedFloat32Array] = []
static var _paint: ShaderMaterial
var _plane := Vector4.ZERO
var _colour := Color.TRANSPARENT
var _foam := -1.0


func _init() -> void:
	name = "Drink"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/bottle_liquid.gdshader")
		_heights = measure(PROFILE, EXTENT)
	material_override = _paint


func fill(up: Vector3, share: float, colour: Color, foam: float) -> void:
	visible = share > 0.0
	if not visible:
		return
	var plane := Vector4(up.x, up.y, up.z, height(up.y, share * FULL, _heights))
	if not plane.is_equal_approx(_plane):
		_plane = plane
		set_instance_shader_parameter(&"surface", plane)
	if colour != _colour:
		_colour = colour
		set_instance_shader_parameter(&"drink", colour)
	if foam != _foam:
		_foam = foam
		set_instance_shader_parameter(&"agitation", foam)


# A tipped bottle holds a different volume at the same height. Invert the
# air pocket past horizontal, so a half-turn swaps the neck and the foot.
static func height(cosine: float, fraction: float, table: Array[PackedFloat32Array]) -> float:
	var angle := acos(minf(absf(cosine), 1.0)) * (ANGLES / (PI * 0.5))
	var level := (1.0 - fraction if cosine < 0.0 else fraction) * LEVELS
	var a := mini(floori(angle), ANGLES - 1)
	var i := mini(floori(level), LEVELS - 1)
	var lo := lerpf(table[a][i], table[a][i + 1], level - i)
	var hi := lerpf(table[a + 1][i], table[a + 1][i + 1], level - i)
	return lerpf(lo, hi, angle - a) * (-1.0 if cosine < 0.0 else 1.0)


# Once at boot, project vertical slices of the inside onto each gravity
# direction. A sample represents a chord through the round cross-section.
# At play time only the four neighbouring table entries are needed.
static func measure(profile: Array, extent: float) -> Array[PackedFloat32Array]:
	var table: Array[PackedFloat32Array] = []
	var samples := PackedVector3Array()
	var total := 0.0
	for i in range(1, profile.size() - 2):
		var start: Vector2 = profile[i]
		var end: Vector2 = profile[i + 1]
		var rows := ceili((end.y - start.y) / (0.002 * extent / EXTENT))
		var dy := (end.y - start.y) / rows
		for row in rows:
			var ring := start.lerp(end, (row + 0.5) / rows)
			var dx := ring.x / 16.0
			for column in 32:
				var x := (column - 15.5) * dx
				var volume := dx * dy * 2.0 * sqrt(ring.x * ring.x - x * x)
				samples.append(Vector3(x, ring.y, volume))
				total += volume
	for a in ANGLES + 1:
		var up := Vector2.from_angle((1.0 - float(a) / ANGLES) * PI * 0.5)
		var bins := PackedFloat32Array()
		bins.resize(BINS + 1)
		for point in samples:
			var h := (point.x * up.x + point.y * up.y + extent) * BINS / (2.0 * extent)
			var bin := floori(h)
			bins[bin] += point.z * (1.0 - (h - bin))
			bins[bin + 1] += point.z * (h - bin)
		var heights := PackedFloat32Array()
		# Use the actual walls at both ends. Rounding the sum of the
		# bins mustn't send the last drop past the neck when inverted.
		var low := extent
		var high := -extent
		for ring: Vector2 in profile:
			low = minf(low, up.y * ring.y - up.x * ring.x)
			high = maxf(high, up.dot(ring))
		heights.append(low)
		var below := 0.0
		var k := 0
		for i in range(1, LEVELS):
			var target := total * i / LEVELS
			while k < BINS and (bins[k] == 0.0 or below + bins[k] < target):
				below += bins[k]
				k += 1
			var offset := clampf((target - below) / maxf(bins[k], 1e-12), 0.0, 1.0)
			heights.append((k + offset - 0.5) * (2.0 * extent / BINS) - extent)
		heights.append(high)
		table.append(heights)
	return table
