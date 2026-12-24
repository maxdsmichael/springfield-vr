# The light of the lamps on a PC: what a program can see of it. Run it with `--room lamps --pc-detail`.
extends RefCounted

const LAMP := preload("res://behaviours/lamp.gd")


func run(t: Node) -> void:
	if not Settings.pc_detail:
		t.check("without PC detail no lamp casts a light", t.app.house.find_children("BulbLight", "", true, false).is_empty())
		return
	_below(t)
	var screen: Viewport = t.get_viewport()
	var sizes := range(4).map(screen.get_positional_shadow_atlas_quadrant_subdiv)
	t.check("a lamp keeps the size of its shadow map when you look away %s" % [sizes], sizes.min() == sizes.max())


# A shade, a glass or a candle that hangs lower than the light stands in it, and the table stays dark.
func _below(t: Node) -> void:
	var dark: Array[String] = []
	var seen := 0
	for lamp: Node in t.app.house.behaviours:
		if not lamp is LAMP or not lamp.lights_room or t.app.house._yards.has(String(lamp.room.name)):
			continue
		seen += 1
		var light := lamp.prop.find_child("BulbLight", true, false) as SpotLight3D
		if light == null:
			dark.append("%s has no light" % lamp.name)
			continue
		for part: Node in [lamp.prop] + lamp.prop.find_children("*", "MeshInstance3D", true, false):
			if part is MeshInstance3D and part.mesh and not part.has_meta("no_ink") and not String(part.name).begins_with("moving") \
					and (part.global_transform * part.get_aabb()).position.y < light.global_position.y:
				dark.append("%s: %s" % [lamp.name, part.name])
	t.check("each of %d ceiling lamps shines from below all of itself %s" % [seen, dark], seen > 0 and dark.is_empty())
	var chandelier := t.app.house.find_child("ceiling chandelier", true, false) as Node3D
	var body := chandelier.find_child("chandelier body", true, false) as Node3D if chandelier else null
	var light := chandelier.find_child("BulbLight", true, false) as Node3D if chandelier else null
	t.check("the chandelier's light hangs under the middle of its candles", body and light
			and Vector2(light.global_position.x - body.global_position.x, light.global_position.z - body.global_position.z).length() < 0.02)
