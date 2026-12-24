# Where the app finds your own media. On the Quest that is the app's folder on the headset's storage,
# which tools/media.py fills over USB. On a PC it is the app's user folder
# (on Windows the PC town uses %APPDATA%\SpringfieldTownPC\).
class_name Media
extends RefCounted

const QUEST_DIR := "/sdcard/Android/data/org.springfieldvr.app/files/"


static func quest_dir() -> String:
	if OS.get_name() == "Android":
		for part: String in OS.get_user_data_dir().split("/", false):
			if "." in part:
				return "/sdcard/Android/data/" + part + "/files/"
	return QUEST_DIR


# Detailed local logs help with headset reports. The player chooses when they include tracking or media details.
static var diagnostics := "--diagnostics" in OS.get_cmdline_user_args() or FileAccess.file_exists(quest_dir() + "diagnostics")


static func detail(message: String) -> void:
	if diagnostics:
		print(message)


# "episodes", "music", "vhs", "opening", or a clips folder like "clips/tv-room/phone". Starting with "-- --media <folder>" looks
# in that folder instead (tests do). On PC builds, a "./media/" folder beside the executable takes precedence over
# hidden %APPDATA% userdata so players can drag-and-drop files straight in.
static func folder(kind: String) -> String:
	var args := OS.get_cmdline_user_args()
	if "--media" in args:
		return args[args.find("--media") + 1] + "/" + kind
	var quest := quest_dir() + kind
	if DirAccess.dir_exists_absolute(quest):
		return quest
	if not OS.has_feature("editor"):
		var beside_exe := OS.get_executable_path().get_base_dir() + "/media/" + kind
		if DirAccess.dir_exists_absolute(beside_exe):
			return beside_exe
	return OS.get_user_data_dir() + "/" + kind


# Hot-mounts an optional user-built `house.pck` resource overlay (so an already-installed Quest APK or PC EXE can
# load local room assets without rebuilding/re-signing) and ensures drop-in media subfolders exist after first boot.
static func mount_optional_packs() -> void:
	var qdir := quest_dir()
	for pck: String in [
		qdir + "house.pck",
		OS.get_executable_path().get_base_dir() + "/house.pck",
		OS.get_user_data_dir() + "/house.pck",
	]:
		if FileAccess.file_exists(pck):
			ProjectSettings.load_resource_pack(pck, true)
			break
	var root := qdir if DirAccess.dir_exists_absolute(qdir) else (OS.get_user_data_dir() + "/")
	if DirAccess.dir_exists_absolute(root):
		for sub: String in ["episodes", "music", "vhs", "pictures", "models", "opening"]:
			if not DirAccess.dir_exists_absolute(root + sub):
				DirAccess.make_dir_recursive_absolute(root + sub)


# Finds an optional user-supplied picture override (<slot>.png/.jpg/.jpeg/.webp) in Media.folder("pictures"), or "".
static func find_picture_file(slot: String) -> String:
	var dir := folder("pictures")
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	for ext: String in ["png", "jpg", "jpeg", "webp"]:
		var candidate := dir + "/" + slot + "." + ext
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


# Finds an optional user-supplied 3D model override (<room>__<prop>.glb or <prop>.glb) in Media.folder("models"), or "".
static func find_model_file(room_name: String, prop_name: String) -> String:
	var dir := folder("models")
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var safe_prop := prop_name.to_lower().replace(" ", "_")
	var safe_room := room_name.to_lower().replace("-", "_")
	for stem: String in [safe_room + "__" + safe_prop, room_name + "__" + prop_name, safe_prop, prop_name]:
		var candidate := dir + "/" + stem + ".glb"
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


# Pixels along a picture's longer side, at most. A photo straight off a camera (4000 x 3000) would take
# 64 MB of the headset's memory; this is still finer than the headset can show an album cover or a
# picture on the wall from any distance you can stand at.
const PICTURE_MOST := 2048


# A picture from your own files, or null if it isn't there.
static func picture(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null:
		return null
	var longest := maxi(image.get_width(), image.get_height())
	if longest > PICTURE_MOST:
		var shrink := float(PICTURE_MOST) / longest
		image.resize(maxi(1, roundi(image.get_width() * shrink)), maxi(1, roundi(image.get_height() * shrink)), Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func audio(path: String) -> AudioStream:
	if path.begins_with("res://"):   # shipped with the app: an imported resource, not a loose file
		return load(path)
	match path.get_extension().to_lower():
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


const LISTENS := 64    # to how many moments of a recording `loudness` listens...
const MOMENT := 1024   # ...and for how many samples


# How loud a recording is: the mean of its louder moments, in decibels. It takes some milliseconds, so ask on a
# worker thread. A few moments tell it as well as the whole recording does.
static func loudness(recording: AudioStream) -> float:
	var playback := recording.instantiate_playback()
	var moments := PackedFloat32Array()
	var mean := 0.0
	for i in LISTENS:
		playback.start(recording.get_length() * i / LISTENS)
		var sum := 0.0
		for sample: Vector2 in playback.mix_audio(1.0, MOMENT):
			sum += sample.length_squared()
		moments.append(sum / (2.0 * MOMENT))
		mean += moments[i] / LISTENS
	playback.stop()
	var loud := 0.0
	var count := 0
	for power in moments:
		if power >= mean * 0.1:
			loud += power
			count += 1
	return linear_to_db(sqrt(maxf(loud / maxi(count, 1), 0.000001)))


# A recording of your own read on a worker thread, for one that will be wanted soon (the next track, the
# clip being dialled). Reading a whole file and parsing it takes from a few to tens of milliseconds, which
# would be a dropped frame or several wherever you are when the track changes.
#   var next := Media.Ahead.new(path)   ...later...   player.stream = next.take()
class Ahead extends RefCounted:
	var path: String
	var _task := -1
	var _got := []   # the worker puts the recording here, and how loud it is

	func _init(file: String, measured := false) -> void:
		path = file
		_task = Ahead._start(file, measured, _got)

	# The worker gets the file's name and somewhere to put it, not this object, which may be gone first.
	static func _start(file: String, measured: bool, got: Array) -> int:
		return WorkerThreadPool.add_task(func() -> void:
			var recording := Media.audio(file)
			got.append(recording)
			if measured and recording:
				got.append(Media.loudness(recording)))

	# Whether take() would give it at once, with no wait.
	func done() -> bool:
		return _task < 0 or WorkerThreadPool.is_task_completed(_task)

	# The recording, or null if it doesn't load. Waits for the worker if it is still reading. Call it once
	# for every Ahead, even one no longer wanted: a worker's task must be waited for, to be let go.
	func take() -> AudioStream:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		return _got[0] if not _got.is_empty() else null

	# How loud it is, if that was asked for (`measured`). After take().
	func loudness(unknown: float) -> float:
		return _got[1] if _got.size() > 1 else unknown


const AUDIO_EXTENSIONS := ["mp3", "ogg", "wav"]
