# Integrated town only. Call await probe.run(app) after the street collision
# is live. Leave the original front-porch house test and its boundary intact.
extends RefCounted

class Stick extends XRToolsMovementProvider:
	var push := Vector2.ZERO

	func physics_movement(_dt: float, body: XRToolsPlayerBody, _exclusive: bool) -> bool:
		body.ground_control_velocity = push
		return false


func run(app: Node) -> bool:
	var player: Player = app.get("player")
	var travel: Node = app.get_meta("town_travel")
	var jumps: bool = travel.jumps_enabled
	travel.jumps_enabled = false
	var previous := player.stick
	var stick := Stick.new()
	player.body._movement_providers.append(stick)
	player.stick = func() -> Vector2: return stick.push.normalized()
	player.spawn(Vector3(4.0, -0.33, 9.5), 0)   # west of the parked sedan
	for frame in 30:
		await app.get_tree().physics_frame
	var ok := true
	for sign_z: int in [1, -1]:
		var goal := 15.0 if sign_z == 1 else 10.0
		stick.push = Vector2(0, -sign_z * 1.8)
		var reached := false
		for frame in Engine.physics_ticks_per_second * 6:
			await app.get_tree().physics_frame
			var feet := player.body.global_position
			if absf(feet.y + 0.33) > 0.45:
				break
			if (feet.z - goal) * sign_z >= 0:
				reached = true
				break
		print("742 curb toward z=", goal, " reached ", player.body.global_position)
		if not reached:
			ok = false
			push_error("742 curb blocked toward z=%s at %s" % [goal, player.body.global_position])
			break
	stick.push = Vector2.ZERO
	player.body._movement_providers.erase(stick)
	player.stick = previous
	stick.free()
	travel.jumps_enabled = jumps
	app.call("_spawn")
	return ok
