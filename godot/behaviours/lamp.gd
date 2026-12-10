# Behaviour "lamp": a lamp switched on and off by a push button or a pull chain.
#
# How it feels: press its button, or take the little ball on its chain in your hand and pull it down,
# and it clicks. The chain is only ever pulled by a hand that has taken it: a hand passing by, or its
# fingers brushing the ball, move nothing. One pull is one click. The lamp lights up: its shade and bulb glow, a warm, flat colour that the room's own
# lights don't touch, so with the room dark it stands out like the TV picture. Press again and it goes
# out. Anything thrown at the button or the chain works it too.
#
# What the spec gives the prop (docs/room-spec.md, "Lamps"):
#   - one or more parts with a "button": each press switches the lamp. A pull chain is a button that is
#     pushed down, [0, 0, -1], with a long travel (about 0.045), so it pulls down and springs back.
#   - a part named like the button with " cord" after it ("moving pull chain cord") goes where the
#     button goes: the chain above its ball.
#   - the parts that glow: every part with "shade" or "bulb" in its name. With none, the whole prop glows.
# A lamp with "ceiling" in its name is the room's light: it starts on, and switches the whole room's
# lights (House.light) as a light switch does, and the room's light switch switches it. Any other lamp starts off.
extends Node3D

const QUIET := 0.4    # seconds after a thrown thing works it, before another can: one throw is one pull
const PULLED := 0.3   # seconds a chain stays down when a thrown thing pulls it

var app: Node
var prop: Node3D
var room: Node3D
var on := false
var lights_room := false   # a ceiling lamp: it is the room's light
var switches: Array[PushButton] = []
var glows: Array[MeshInstance3D] = []
var _glow: Array[ShaderMaterial] = []   # one for each of `glows`
var _starts_on := false
var _quiet_until := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	room = get_meta("room")
	lights_room = "ceiling" in String(prop.name)
	for mi: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(mi.name)
		if not part_name.begins_with("Ink") and ("shade" in part_name or "bulb" in part_name):
			glows.append(mi)
	if glows.is_empty() and prop is MeshInstance3D:
		glows.append(prop as MeshInstance3D)
	for mi in glows:
		_glow.append(_glow_for(mi))
	for button: PushButton in prop.find_children("*", "PushButton", true, false):
		switches.append(button)
		button.by_grab = button.grip != null   # a long-travel button is the chain: taken and pulled, never pushed
		button.pressed.connect(func(_hand): switch())
		var cord := button.part.get_parent().find_child(String(button.part.name) + " cord", false, false)
		if cord:   # the chain rides on its ball
			cord.reparent(button.part)
	_starts_on = lights_room
	_show(_starts_on)
	if lights_room:   # the room's light switch switches it too: off with the room, on with it
		app.house.lit.connect(func(where: Node3D, lights_on: bool):
			if where == room and lights_on != on:
				_show(lights_on))
	print("LAMP %s: %d switches, %d parts glow%s" % [prop.name, switches.size(), glows.size(), ", lights the room" if lights_room else ""])


# A glowing paint for a part, from its own colours: its palette texture and its colour.
func _glow_for(mi: MeshInstance3D) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/glow.gdshader")
	var own := mi.get_surface_override_material(0) as BaseMaterial3D if mi.get_surface_override_material_count() > 0 else null
	if own == null and mi.mesh and mi.mesh.get_surface_count() > 0:
		own = mi.mesh.surface_get_material(0) as BaseMaterial3D
	if own:
		paint.set_shader_parameter("colour", own.get_meta("lit", own.albedo_color))   # its colour with the room's lights on
		if own.albedo_texture:
			paint.set_shader_parameter("picture", own.albedo_texture)
	return paint


# On, or off. Its parts' own paints stay underneath, so the room's lights still darken them while it is off.
func _show(lit: bool) -> void:
	on = lit
	for i in glows.size():
		glows[i].material_override = _glow[i] if lit else null


func switch() -> void:
	_show(not on)
	Sounds.play("lamp_click", switches[0].part.global_position if not switches.is_empty() else prop.global_position)
	if lights_room:
		app.house.light(room, on)
	print("LAMP %s %s" % [prop.name, "on" if on else "off"])


# Something thrown struck the lamp. On a button or its chain, it works it; on the shade, nothing.
func hit(_by: Node3D, at: Vector3, _speed: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _quiet_until:
		return
	for button in switches:
		if button.down or not _near(button.part, at):   # down: pulled already
			continue
		_quiet_until = now + QUIET
		button.stays = true   # the chain is seen to go down, and comes back up
		button.press()
		await get_tree().create_timer(PULLED).timeout
		button.stays = false
		return


# Whether a point is on a part or anything riding on it (a chain's cord), give or take 3 cm.
func _near(part: Node3D, at: Vector3) -> bool:
	for mi: MeshInstance3D in [part] + part.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and (mi.global_transform * mi.mesh.get_aabb()).grow(0.03).has_point(at):
			return true
	return false


# "Tidy the room": back as it started, and the chain or button out.
func tidy() -> void:
	for button in switches:
		button.stays = false
	if on != _starts_on:
		_show(_starts_on)
		if lights_room:
			app.house.light(room, on)
