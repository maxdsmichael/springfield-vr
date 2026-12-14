# Heights above the lawn. The builder uses these same sections for the
# visible grass and its collision. Across is a fraction of the drive's rise.
extends RefCounted

var across: Array = []
var along: Array = []


func setup(layout: Dictionary) -> void:
	var verges: Dictionary = layout.get("leaf_yards", {}).get("front-porch", {}).get("verges", {})
	across = verges.get("x", [])
	along = verges.get("z", [])


func sample(section: Array, at: float) -> float:
	if section.is_empty() or at < section[0][0] or at > section[-1][0]:
		return 0.0
	for i in range(1, section.size()):
		var b: Array = section[i]
		if at <= b[0]:
			var a: Array = section[i - 1]
			return lerpf(a[1], b[1], inverse_lerp(a[0], b[0], at))
	return 0.0


func rise(x: float, z: float) -> float:
	var weight := sample(across, x)
	return weight * sample(along, z) if weight > 0 else 0.0
