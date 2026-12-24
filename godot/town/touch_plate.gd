# A flat thing that answers to a hand laid on it: an open page, a carved tablet. A point of TouchPoints is as
# small as a fingertip. This is a whole face, so a hand that slides across it is still one touch. A squeeze on
# it counts as well: that is how the desktop hand takes hold of things.
#
# It belongs to a voice (lib/show_voice.gd). While that has no clips no hand feels it, so nothing invites a
# touch and then does nothing. One that `sounds` by itself, as stone does, answers without clips too. It looks
# for hands only while your head is near.
extends Node3D

signal touched

const ShowVoice := preload("res://lib/show_voice.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const NEAR := 2.2   # metres: with your head further away than this it sleeps
const ON := .03     # metres from its front: a fingertip this near is on it...
const OFF := .12    # ...and has left it only here, so one that trembles at the edge does not touch it twice

class Face extends Holdable:
	var box: AABB

	func _reach_box() -> AABB:
		return box

	func reach(point: Vector3) -> float:
		var p := part.to_local(point)
		return p.distance_to(p.clamp(box.position, box.end))

var face := Face.new()
var sounds := false   # whoever placed it plays a sound when it is touched
var _voice: ShowVoice
var _on := {}   # the hands and fingertips that lie on it now


# Its own z points out of the front. `size` is its width, its height, and how far behind the front a finger may go:
# your real hand goes on where the hand you see is stopped.
func setup(size: Vector3, voice: ShowVoice) -> void:
	_voice = voice
	face.box = AABB(Vector3(-size.x * .5, -size.y * .5, -size.z), size)
	face.within = .05
	face.locks_hand = false
	face.allowed = func(_hand: XRController3D) -> bool: return _answers()
	face.taken.connect(_land)
	add_child(face)
	var near := Area3D.new()
	near.process_mode = PROCESS_MODE_PAUSABLE   # awake while the rest of it sleeps
	near.collision_layer = 0
	near.collision_mask = EYE
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = NEAR
	near.add_child(shape)
	near.area_entered.connect(func(_eye: Area3D): process_mode = PROCESS_MODE_INHERIT)
	near.area_exited.connect(func(_eye: Area3D): process_mode = PROCESS_MODE_DISABLED)
	add_child(near)
	process_mode = PROCESS_MODE_DISABLED


func _process(_dt: float) -> void:
	var tips := PushButton.tips()
	if not _on.is_empty():
		for who in _on.keys():
			if who != face.holder and not tips.any(func(tip: Array) -> bool: return tip[2] == who and face.reach(tip[0]) < OFF):
				_on.erase(who)
	for tip: Array in tips:
		if not _on.has(tip[2]) and face.reach(tip[0]) < ON:
			_land(tip[2])


# `who` is a hand, or the name PushButton.tips gives a finger without one. A hand that lies here already and then
# shuts has not touched it again.
func _land(who: Variant) -> void:
	if _on.has(who) or not _answers():
		return
	_on[who] = true
	if who is XRController3D and who != face.holder:   # a squeeze has had its buzz from the Grabber
		Haptics.clack(who, .3)
	touched.emit()


func _answers() -> bool:
	return sounds or _voice.has_clips()
