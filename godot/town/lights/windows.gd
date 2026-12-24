# Night faces for the PC town. The exterior builder supplies its actual
# frame at each opening, including mirrored walls and offset entrances.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const WARM := [Color("ffd283"), Color("ffe2a8"), Color("ffb978"), Color("ffd79d")]
const COOL := [Color("b2dee5"), Color("ffeabf"), Color("8bc6d8"), Color("c8e8dc")]
const GLASS := 0.057    # between the glass at .055 and the diagonal glint at .059
const REACH := 112.0    # let the trim outlast the light

var _paint := StandardMaterial3D.new()
var _batches := {}
var _parts := {}
var _power := {}
var _batch: Batch
var _kind := ""
var _seed := 0
var _night := false


func setup() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visible = _night


func lot(site: Dictionary) -> void:
	_batch = null
	if site.id == "home":
		return
	var block: String = site.block
	if not _batches.has(block):
		_batches[block] = Batch.new()
	_batch = _batches[block]
	_kind = site.kind
	_seed = hash(site.id)


func finish() -> void:
	for block: String in _batches:
		var batch: Batch = _batches[block]
		var count := get_child_count()
		batch.bake(self, "Night " + block, _paint, REACH)
		if count == get_child_count():
			continue
		var part := get_child(count) as MeshInstance3D
		_parts[block] = part
		part.visible = _power.get(block, true)
	_batch = null
	_batches.clear()


func set_night(on: bool) -> void:
	_night = on
	visible = on


func set_power(block: String, on: bool) -> void:
	_power[block] = on
	if _parts.has(block):
		_parts[block].visible = on


func glass(frame: Transform3D, x: float, y: float, w: float, h: float) -> void:
	if not _batch or w <= 0.24 or h <= 0.24:
		return
	# Stable occupancy without drawing from the facade's random sequence.
	var pattern := hash(frame * Vector3(x, y, 0)) ^ _seed
	var shop := _kind in ["kwik", "shop", "moes"]
	var home := _kind in ["flanders", "milhouse", "house", "apartment", "mansion"]
	var occupied := 70 if home else 44
	if _kind == "school":
		occupied = 24
	if not (shop and y < 2.0) and pattern % 100 >= occupied:
		return
	_batch.frame = frame
	var palette := WARM if home or _kind == "moes" else COOL
	var tint: Color = palette[(pattern >> 9) & 3]
	if _kind == "moes":
		tint = Color("fc9460")
	var width := w - 0.232
	var height := h - 0.232
	if home and (pattern & 4) and width > 0.6:
		_curtains(x, y, width, height, tint)
	elif not shop and (pattern & 8) and width > 0.65:
		_blind(x, y, width, height, tint, 0.14 + 0.08 * ((pattern >> 5) & 3))
	else:
		_batch.panel(x, y, GLASS, width, height, tint)


# Adjacent shapes share an edge on one plane. No stacked transparent cards.
func _curtains(x: float, y: float, w: float, h: float, tint: Color) -> void:
	var cloth := tint.darkened(0.61)
	var fold := cloth.darkened(0.3)
	for sign_x: float in [-1.0, 1.0]:
		var bottom := Vector3(x, y - h * 0.5, GLASS)
		var top := Vector3(x, y + h * 0.5, GLASS)
		var waist := bottom.lerp(top, 0.32)
		var side := Vector3.RIGHT * w * 0.5 * sign_x
		var a := bottom + side * 0.63
		var b := waist + side * 0.79
		var c := top + side * 0.54
		_strip(bottom, waist, a, b, tint, sign_x)
		_strip(waist, top, b, c, tint, sign_x)
		_strip(a, b, bottom + side, waist + side, fold, sign_x)
		_strip(b, c, waist + side, top + side, cloth, sign_x)


func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, side: float) -> void:
	if side > 0:
		_batch.face(a, c, d, tint, b)
	else:
		_batch.face(c, a, b, tint, d)


func _blind(x: float, y: float, w: float, h: float, tint: Color, ratio: float) -> void:
	var top := y + h * 0.5
	var slat := h * ratio / 3
	for i in 3:
		_batch.panel(x, top - (i + 0.5) * slat, GLASS, w, slat, tint.darkened(0.49 + i * 0.075))
	_batch.panel(x, y - h * ratio * 0.5, GLASS, w, h * (1.0 - ratio), tint)


func entry(frame: Transform3D, x: float, opening: bool) -> void:
	if not _batch:
		return
	_batch.frame = frame
	var half := 1.0 if opening else 0.57
	# The sconce's front face is at .125 + .085. Leave its rim showing.
	_batch.panel(x - half - 0.32, 1.98, 0.212, 0.164, 0.195, Color("fff2b4"))
	if not opening:
		_batch.panel(x, 1.69, 0.082, 0.63, 0.55, Color("ffd696"))


func signboard(frame: Transform3D, words: String, x: float, y: float, width: float,
		height: float, background: Color, letters: Color, z: float) -> void:
	if not _batch:
		return
	_batch.frame = frame
	# Light signs with dark type from behind. On dark signs only the
	# original lettering lights up, including the pink tavern name.
	if background.get_luminance() > letters.get_luminance():
		_batch.panel(x, y, z + 0.018, width - 0.1, height - 0.1, background)
	else:
		_batch.lettering(words, Vector3(x, y, z + 0.03), width * 0.89, height * 0.69, letters)
