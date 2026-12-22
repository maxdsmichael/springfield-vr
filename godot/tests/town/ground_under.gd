# You can never fall out of the town. Stand a body the size of the player all round 742 and its
# neighbours, and drop rays on a fine grid: something solid must be underneath, everywhere outdoors.
# Then push a ball the width of the player's feet across every join between 742 and the street, the
# drives, the gardens and next door. It may climb a kerb. It may not fall, and nothing may stop it.
extends Node

const Layers := preload("res://lib/layers.gd")
const KERB := .045     # the highest thing it may ride over in one go
const STRIDE := .05
# Clear lines from a point to a point, x and z.
const WALKS := {
	"along the walk": [Vector2(-9, 11.9), Vector2(30, 11.9)],
	"along the kerb": [Vector2(-12, 13.3), Vector2(30, 13.3)],
	"along the gutter": [Vector2(-12, 13.75), Vector2(30, 13.75)],
	"lawn, hedge, drive, next door": [Vector2(-1.5, 9.9), Vector2(26, 9.9)],
	"up the front walk": [Vector2(5.6, 13.7), Vector2(5.6, 8)],
	"up the drive": [Vector2(12.1, 21), Vector2(12.1, 4.3)],
	"up the side path": [Vector2(-1.5, 21), Vector2(-1.5, -7.4)],
	"up the west lawn": [Vector2(.4, 21), Vector2(.4, 6.8)],
	"between the houses": [Vector2(18.2, 21), Vector2(18.2, -30)],
	"slantwise over the east bank": [Vector2(22, 14), Vector2(12.2, 8)],
	"west to next door": [Vector2(4, 12.9), Vector2(-14, 12.9)],
	"across the back garden": [Vector2(-1.5, -7.2), Vector2(9.8, -7.8)],
	"behind the fence": [Vector2(-9, -18.6), Vector2(30, -18.6)],
	"back lawn to next door": [Vector2(16.6, -9), Vector2(21, -12)],
	"past the cellar hatch": [Vector2(-1.2, -7.2), Vector2(4.5, -7.2)],
}


func run(app: Node) -> void:
	for n in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var mask: int = Layers.WORLD | Layers.STEPS
	var holes := {}
	var count := 0
	var x := -15.963    # never exactly on the seam between two slabs, where a ray can slip and a body cannot
	while x < 52.0:
		var z := -39.963
		while z < 30.0:
			var land: float = app.terrain.height(x, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.2 + land, z), Vector3(x, -0.6 + land, z), mask))
			count += 1
			# The basement stairs are the one way down.
			if hit.is_empty() and not app.house._wells.any(func(w: Rect2) -> bool: return w.grow(0.1).has_point(Vector2(x, z))):
				var key := Vector2i(floori(x), floori(z))
				holes[key] = holes.get(key, 0) + 1
			z += 0.1
		x += 0.1
	print("GROUND rays ", count, " player mask ", mask, " holes in ", holes.size(), " square metres")
	for key: Vector2i in holes:
		print("  hole ", key, " x", holes[key])
	print("WELLS ", app.house._wells)
	var bad := 0
	for walk: String in WALKS:
		var trouble := _push(app, WALKS[walk][0], WALKS[walk][1])
		print("WALK ", walk, ": ", trouble if trouble else "clear")
		bad += 1 if trouble else 0
	# And if a body gets under the ground all the same, it does not fall for ever.
	app.player.spawn(Vector3(18, -4, 9), 0.0)
	for n in Engine.physics_ticks_per_second * 4:
		await get_tree().physics_frame
	var at: Vector3 = app.player.body.global_position
	print("NET ", "caught" if at.y > -1.0 else "MISSED", " at ", at)
	bad += 1 if at.y <= -1.0 else 0
	print("GROUND UNDER ", "ok" if holes.is_empty() and bad == 0 else "FAILED")
	get_tree().quit(1 if holes.size() or bad else 0)


func _push(app: Node, from: Vector2, to: Vector2) -> String:
	var ball := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = .2
	ball.add_child(shape)
	ball.collision_layer = 0
	ball.collision_mask = Layers.WORLD | Layers.STEPS
	app.add_child(ball)
	ball.global_position = Vector3(from.x, app.terrain.height(from.x, from.y) + .6, from.y)
	ball.move_and_collide(Vector3.DOWN * 1.5)
	var along := (to - from).normalized()
	var trouble := ""
	for i in int(from.distance_to(to) / STRIDE):
		var before := ball.global_position
		ball.move_and_collide(Vector3.UP * KERB)
		var stop := ball.move_and_collide(Vector3(along.x, 0, along.y) * STRIDE)
		var ahead := Vector2(ball.global_position.x - before.x, ball.global_position.z - before.z).length()
		if stop and ahead < STRIDE * .5:
			var node := stop.get_collider() as Node
			trouble = "stopped at (%.2f, %.2f, %.2f) by %s %s" % [before.x, before.y, before.z, node.get_path(),
					node.get_meta("prop").name if node.has_meta("prop") else ""]
			break
		var floor_hit := ball.move_and_collide(Vector3.DOWN * (KERB + .25))
		if floor_hit == null:
			trouble = "fell at (%.2f, %.2f, %.2f)" % [before.x, before.y, before.z]
			break
	ball.free()
	return trouble
