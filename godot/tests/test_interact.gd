# Checks the Grabber with fake hands, without a headset. Run by tools/test_godot.py, or by hand:
#   godot --headless --xr-mode off --path godot res://tests/test_interact.tscn
# A fake hand is a bare controller node that the test moves; `squeezing` says which hands are shut.
extends Node

var failed := 0
var grabber: HandGrabber
var squeezing := {}
var events := []


func _ready() -> void:
	grabber = HandGrabber.new()
	grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return squeezing.get(c, false)
	add_child(grabber)
	var left := _hand()
	var right := _hand()
	var near := _thing("near", Vector3(0, 1, 0))
	var far := _thing("far", Vector3(0.06, 1, 0))

	_squeeze(left, Vector3(2, 1, 0), true)
	check("a squeeze in mid-air takes nothing", near.holder == null and far.holder == null)
	_squeeze(left, Vector3(0, 1, 0.08), true, 1.0)   # the fingertip is 8 cm ahead of the palm, so it is on "near"
	check("a hand shut for a second doesn't grab what it moves into", near.holder == null)
	_squeeze(left, Vector3(2, 1, 0), false)
	_squeeze(left, Vector3(2, 1, 0), true)
	_squeeze(left, Vector3(0, 1, 0.08), true, 0.1)
	check("squeezing a moment early still takes, and the nearer of two things", near.holder == left and far.holder == null)
	check("taken is sent", events == ["near taken"])

	_squeeze(right, Vector3(0, 1, 0.08), true)
	check("a held thing can't be taken by the other hand, which takes the next nearest", near.holder == left and far.holder == right)
	_squeeze(right, Vector3(0, 1, 0.08), false)
	check("letting go frees it", far.holder == null and events.back() == "far released")

	_squeeze(left, Vector3(2, 1, 0), true)
	check("a held thing stays held however far the hand goes", near.holder == left)
	_squeeze(left, Vector3(2, 1, 0), false)
	near.enabled = false
	_squeeze(left, Vector3(0, 1, 0.08), true)
	check("a switched-off thing is passed over", near.holder == null and far.holder == left)

	far.free()   # removed while held: the hand is simply empty again
	_squeeze(left, Vector3(0, 1, 0.08), true)
	check("a removed thing leaves the hand empty", not grabber.holding.has(left))

	print("INTERACT %s" % ("ok" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(1 if failed else 0)


func check(what: String, ok: bool) -> void:
	if not ok:
		failed += 1
		print("FAILED: ", what)


func _hand() -> XRController3D:
	var c := XRController3D.new()
	add_child(c)
	grabber.hands.append(c)
	return c


# A 2 cm cube with a Holdable on it.
func _thing(thing_name: String, at: Vector3) -> Holdable:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3.ONE * 0.02
	add_child(mesh)
	mesh.global_position = at
	var thing := Holdable.new()
	mesh.add_child(thing)
	thing.taken.connect(func(_hand): events.append(thing_name + " taken"))
	thing.released.connect(func(_hand): events.append(thing_name + " released"))
	return thing


# One frame, `dt` seconds after the last: the hand is at `at`, shut or open.
func _squeeze(c: XRController3D, at: Vector3, on: bool, dt := 0.0) -> void:
	c.global_position = at
	squeezing[c] = on
	grabber._process(dt)
