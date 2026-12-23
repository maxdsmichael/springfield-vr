# Either hand can take either mitten. Each grip is a single action, leaving
# the hand free to pick up a snowball or turn the knob straight away.
extends Node3D

const WinterMitten := preload("res://lib/winter_mitten.gd")
var hooks: Array[Holdable] = []
var _bare := {}
var _grabber: HandGrabber


func setup(prop: Node3D, main: Node) -> void:
	_grabber = main.grabber
	var wool := WinterMitten.wool(main.player.hand_ink)
	for c: XRController3D in main.hands:
		var wrap := Hands.fingers(c)
		if not wrap:
			continue
		var bare := Hands.model(c).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_bare[c] = bare
		var pattern := WinterMitten.new()
		wrap.mitten = pattern.sew(wrap, wool)
		wrap.mitten.hide()
		bare.get_parent().add_child(wrap.mitten)
		wrap.mitten.skeleton = bare.skeleton
		var right := Hands.side(c) == "right"
		var peg := prop.find_child("mitten peg 1" if right else "mitten peg 2", false, false) as MeshInstance3D
		var hanging := MeshInstance3D.new()
		hanging.mesh = wrap.mitten.mesh
		if Settings.pc_detail:             # the lamp of the hall darkens a copy, not the pair on your hands
			hanging.set_surface_override_material(0, wool.duplicate())
		hanging.set_meta("no_ink", true)
		peg.add_child(hanging)
		# Hang by the cuff, with both embroidered backs facing into the hall.
		var back := Vector3.FORWARD if right else Vector3.BACK
		hanging.global_basis = Basis(back, Vector3.UP.cross(back), Vector3.UP)
		hanging.global_position = peg.to_global(peg.mesh.get_aabb().get_center()) - Vector3.UP * .08
		var hook := Holdable.new()
		# The grip belongs to the fixed peg, even when the mitten is away.
		# Use the full hanging mitten for reach, including the cuff.
		hook.part = hanging
		hook.locks_hand = false
		hook.within = .057
		hook.allowed = _available.bind(hook)
		hook.taken.connect(_change.bind(hook))
		peg.add_child(hook)
		hooks.append(hook)


func _available(c: XRController3D, hook: Holdable) -> bool:
	# A bare hand needs a full peg, a mittened hand needs an empty one.
	return _bare.has(c) and _bare[c].visible == hook.part.visible


func _change(c: XRController3D, hook: Holdable) -> void:
	_grabber.finish_action(c)
	_dress(c, hook, hook.part.visible)
	Sounds.play("lisa_book_slide", hook.part.global_position, -5, randf_range(.93, 1.05))


func _dress(c: XRController3D, hook: Holdable, putting_on: bool) -> void:
	hook.part.visible = not putting_on
	_bare[c].visible = not putting_on
	Hands.fingers(c).mitten.visible = putting_on


func tidy() -> void:
	for hook in hooks:
		hook.part.show()
	for c: XRController3D in _bare:
		_bare[c].show()
		Hands.fingers(c).mitten.hide()
