# The same local paper can sit on a folding desk or behind the organ lamps.
# Read at setup. A page turn only swaps two textures. The pointer moves once per cue.
extends RefCounted

const Score := preload("res://lib/midi_score.gd")
const MAX_PAGES := 64
const MAX_BOOKS := 128

class Tune:
	var score := Score.new()
	var recording: AudioStream
	var singers: Array[AudioStream] = []
	var episode_duet := false
	var pages: Array[Texture2D] = []
	var marks: Array[Vector4] = []  # milliseconds, zero-based leaf, position across and down
	var name := ""

var tunes: Array[Tune] = []
var current: Tune
var index := 0
var spread := 0
var leaves: Array[MeshInstance3D] = []
var _dots: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _size := Vector2.ZERO
var _mark := -1
var _organ := false
var _pages_left := MAX_PAGES


func load_library(organ := false) -> bool:
	_organ = organ
	if organ:
		var folder := Media.folder("organ")
		var first := folder.path_join("recital.mid")
		if FileAccess.file_exists(first):
			_add(first, {})
		_loose_files(folder, first)
	var base := Media.folder("songbooks")
	if DirAccess.dir_exists_absolute(base):
		for sub in DirAccess.get_directories_at(base):
			var path := base.path_join(sub)
			var paper := path.path_join("book.json")
			var data: Variant = {}
			if FileAccess.file_exists(paper):
				var file := FileAccess.open(paper, FileAccess.READ)
				if not file or file.get_length() > 1048576:
					continue
				data = JSON.parse_string(file.get_as_text())
			if data is Dictionary and (not organ or data.get("organ") == true):
				var console := path.path_join("organ.mid")
				_add(console if organ and FileAccess.file_exists(console) else path.path_join("roll.mid"), data, true)
	if not organ:
		_episode()
		_loose_files(base, "")
	if tunes.is_empty():
		return false
	current = tunes[0]
	return true


func _loose_files(folder: String, skip: String) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			var path := folder.path_join(file)
			if path != skip and file.get_extension().to_lower() in ["mid", "midi"]:
				_add(path, {})


func _add(path: String, data: Dictionary, illustrated := false) -> void:
	if tunes.size() >= MAX_BOOKS or not FileAccess.file_exists(path):
		return
	var tune := Tune.new()
	tune.score.piano = not _organ
	if not tune.score.open(path):
		push_warning("Skipping an unreadable roll. The keyboard still plays by hand.")
		return
	tune.name = tune.score.title
	if tune.name == "Organ recital":
		tune.name = path.get_file().get_basename().left(32)
	if illustrated:
		var folder := path.get_base_dir()
		tune.episode_duet = (data.get("episode") == "S09E04"
				or (folder.get_file() == "01-days" and tune.name == "Those Were the Days"))
		var take := folder.path_join("duet.ogg")
		if not _organ and FileAccess.file_exists(take):
			tune.recording = Media.audio(take)
		_read_paper(tune, folder, data.get("marks"))
	tunes.append(tune)


# Owner-supplied paper and hand-edited rolls take priority over automatic key estimates.
# Only use stems from the same completed installation. A missing part keeps the whole mix audible.
func _episode() -> void:
	var folder := Media.folder("clips/living-room/piano")
	var mix := folder.path_join("1.ogg")
	if not FileAccess.file_exists(mix):
		return
	var bench := folder.path_join("bench")
	var marker := FileAccess.open(bench.path_join("take.json"), FileAccess.READ)
	var data := {}
	if marker and marker.get_length() <= 4096:
		var parsed: Variant = JSON.parse_string(marker.get_as_text())
		if parsed is Dictionary and parsed.get("version") == 1 and parsed.get("mix") == FileAccess.get_sha256(mix):
			data = parsed
	var tune: Tune
	for other in tunes:
		if other.episode_duet:
			tune = other
			break
	if not tune:
		if tunes.size() >= MAX_BOOKS:
			return
		tune = Tune.new()
		tune.episode_duet = true
		tune.score.piano = true
		var roll := bench.path_join("roll.mid")
		if _matches(roll, data):
			tune.score.open(roll)
		tune.name = "Those Were the Days"
		tune.score.artist = "Family sing-along"
	if data.is_empty() and tune.recording:
		return
	var parts: Array[AudioStream] = []
	for file: String in ["case.ogg", "homer.ogg", "marge.ogg"]:
		var path := bench.path_join(file)
		if not _matches(path, data):
			break
		var part := Media.audio(path)
		if not part or absf(part.get_length() - 43.0) > 0.04:
			break
		parts.append(part)
	if parts.size() == 3:
		tune.recording = parts[0]
		tune.singers.assign([parts[1], parts[2]])
	else:
		tune.recording = Media.audio(mix)
	if not tunes.has(tune) and tune.recording:
		tunes.push_front(tune)
	# The other existing piano clip remains reachable even when the book takes over the cover.
	var extra := folder.path_join("2.ogg")
	if FileAccess.file_exists(extra) and tunes.size() < MAX_BOOKS:
		var encore := Tune.new()
		encore.recording = Media.audio(extra)
		encore.name = "At the piano"
		encore.score.artist = "Encore"
		if encore.recording:
			tunes.append(encore)


func _matches(path: String, data: Dictionary) -> bool:
	return data.has(path.get_file()) and FileAccess.file_exists(path) and FileAccess.get_sha256(path) == data[path.get_file()]


func _read_paper(tune: Tune, folder: String, marks: Variant) -> void:
	if not marks is Array or marks.is_empty() or marks.size() > 16384:
		return
	var page := 0
	var time := -1
	for m: Variant in marks:
		if not m is Array or m.size() != 4:
			return
		for field: Variant in m:
			if typeof(field) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(field):
				return
		if m[0] < time or m[0] < 0 or m[1] < page or m[1] >= _pages_left or m[1] != floorf(m[1]):
			return
		if m[2] < 0 or m[2] > 1 or m[3] < 0 or m[3] > 1:
			return
		page = int(m[1])
		time = int(m[0])
		tune.marks.append(Vector4(time, page, m[2], m[3]))
	# An incomplete book still plays as a named roll, never half a spread.
	var prefix := "organ-" if _organ and FileAccess.file_exists(folder.path_join("organ-1.png")) else ""
	for i in (page | 1) + 1:
		var path := folder.path_join(prefix + str(i + 1) + ".png")
		var pic := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if pic == null or pic.is_empty():
			tune.pages.clear()
			return
		var height := 448 if OS.get_name() == "Android" else 672
		if pic.get_height() > height or pic.get_width() > height:
			pic.resize(roundi(height * _size_ratio()), height, Image.INTERPOLATE_BILINEAR)
		pic.generate_mipmaps()
		tune.pages.append(ImageTexture.create_from_image(pic))
	_pages_left -= tune.pages.size()


func _size_ratio() -> float:
	return 1.0 if _organ else 0.855


# The face normal is +Z. The sheet on a moving cover follows that cover in its own coordinates.
func leaf(parent: Node3D, frame: Transform3D, size: Vector2) -> void:
	_size = size
	var quad := QuadMesh.new()
	quad.size = size
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var face := _attach(parent, quad, paper)
	face.transform = frame
	var bead := SphereMesh.new()
	bead.radius = 0.0025
	bead.height = 0.005
	bead.radial_segments = 10
	bead.rings = 5
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("e43a18")
	var dot := _attach(face, bead, paint)
	dot.visible = false
	_dots.append(dot)
	var label := Label3D.new()
	label.font_size = 40
	label.outline_size = 0
	label.modulate = Color("532338")
	label.pixel_size = size.x / 690.0
	label.position.z = 0.00045
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = 640.0
	face.add_child(label)
	_labels.append(label)
	leaves.append(face)
	if leaves.size() == 2:
		show_spread(0)


func _attach(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.set_meta("no_ink", true)
	part.set_meta("no_batch", true)
	part.mesh = mesh
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func choose(delta: int) -> void:
	index = posmod(index + delta, tunes.size())
	current = tunes[index]
	show_spread(0)


func show_spread(number: int) -> void:
	spread = clampi(number, 0, maxi(0, current.pages.size() / 2 - 1))
	_mark = -1
	for side in leaves.size():
		_dots[side].visible = false
		var paper := leaves[side].material_override as StandardMaterial3D
		var plain := current.pages.is_empty()
		# The console already has ink and the first score's title built into its desk.
		leaves[side].visible = not (_organ and index == 0 and plain)
		paper.albedo_texture = null if plain else current.pages[spread * 2 + side]
		paper.albedo_color = Color("fff4d5") if plain else Color.WHITE
		_labels[side].visible = plain
		if plain:
			var caption := current.name if side == 0 else current.score.artist
			var controls := "< TUNE      PLAY / II      STOP" if side == 0 else "TUNE >"
			if _organ:
				controls = "< TUNE      PLAY / II" if side == 0 else "STOP      TUNE >"
			elif side == 1 and current.recording and not current.score.events.is_empty():
				controls = "DUET    KEYS    TUNE >"
			_labels[side].text = "%s\n\n♪   ♫   ♪\n\n%s" % [caption, controls]


func start_ms() -> int:
	if spread:
		for m in current.marks:
			if int(m.y) == spread * 2:
				return int(m.x)
	return 0


func follow(ms: int) -> void:
	var marks := current.marks
	if current.pages.is_empty() or _mark + 1 >= marks.size() or marks[_mark + 1].x > ms:
		return
	var next := _mark + 1
	while next + 1 < marks.size() and marks[next + 1].x <= ms:
		next += 1
	var cue := marks[next]
	var side := int(cue.y) % 2
	if int(cue.y) / 2 != spread:
		show_spread(int(cue.y) / 2)
	_mark = next
	_dots[1 - side].visible = false
	_dots[side].position = Vector3((cue.z - 0.5) * _size.x, (0.5 - cue.w) * _size.y, 0.001)
	_dots[side].visible = true
