# Reject an unavailable runtime before allocating the player rig, joints,
# sounds or GPU buffers. No house callbacks can run with half a player.
extends Node


func _ready() -> void:
	if OS.get_name() == "Android":
		push_error("The town requires a PC.")
		get_tree().quit(1)
		return
	if "--require-xr" in OS.get_cmdline_user_args():
		var xr := XRServer.find_interface("OpenXR")
		if not xr or not xr.is_initialized():
			printerr("No active OpenXR headset. Connect the headset or use the desktop launcher.")
			get_tree().quit(2)
			return
	_start.call_deferred()


func _start() -> void:
	if get_tree().change_scene_to_file("res://town/city.tscn") != OK:
		push_error("The PC town scene could not be loaded.")
		get_tree().quit(1)
