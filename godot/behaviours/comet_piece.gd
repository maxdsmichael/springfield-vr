# Behaviour "comet_piece": the little piece of comet on the shelter's shelf. With your own episodes, pick it up down
# there and you hear how small it was going to be, and the next times the song. It comes from between the benches,
# where they all sat (clips/flanders-shelter/comet, docs/audio-and-clips.md). Pick it up again and they stop.
#
# Up on the lawn, or without the episodes, it is a stone.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const HEAD := 1.05      # metres above the floor: who sits on a bench talks from there
const AFTER := 0.6      # seconds from picking it up to the voice
const REST := 120.0     # seconds of quiet after the last of them
const LOUD := -3.0      # decibels: many people in a small concrete room

var app: Node
var piece: Carried
var voice: ShowVoice
var _held := false


func setup(prop: Node3D, main: Node) -> void:
	app = main
	piece = prop.get_meta("carried")
	var room: Node3D = get_meta("room")
	voice = ShowVoice.on(room, "flanders-shelter/comet")
	var west: Vector3 = room.get_node("west bench").global_position
	voice.player.global_position = west.lerp(room.get_node("east bench").global_position, 0.5) + Vector3.UP * HEAD
	voice.rest = REST
	voice.loud = LOUD
	voice.player.max_db = LOUD
	voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and they sing to the end
	piece.taken.connect(_taken)
	piece.released.connect(func(_hand): _held = false)


func _taken(_hand: XRController3D) -> void:
	if _held:   # from one hand to the other
		return
	_held = true
	if app.house.view.depth_in(String(get_meta("room").name), piece.body.global_position) > 0.0:   # not up on the lawn
		voice.toggle(AFTER)


func tidy() -> void:
	voice.tidy()
