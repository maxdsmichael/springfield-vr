# A small glowing text display, like the front of a 1990s stereo receiver: blue-green letters on a
# dark strip. Text too long for it rolls past, a letter at a time.
#
# Add it as a child of the thing it is on. It faces its own +z, and `size` is the strip in metres.
# Set `text` to what it should say ("" is dark). `lines` of text share the strip's height.
class_name Readout
extends Node3D

const ROLL := 0.28   # seconds a letter
const GAP := "   "   # between the end of a long text and its start coming round again

var text := "":
	set(value):
		if value != text:
			text = value
			_time = 0.0
			_step = 0
			_show()
			if is_node_ready():
				set_process(_rolls())
var shown := true:   # the menu can switch displays off
	set(value):
		if value != shown:
			shown = value
			_show()
			set_process(_rolls())
var _phosphor: Color
var _letters := 16
var _label := Label3D.new()
var _time := 0.0
var _step := 0       # which letter a long text has rolled to
# One font for every readout: one glyph cache, so a letter drawn on one is ready on all.
static var _font: SystemFont


func _init(size: Vector2, letters := 16, colour := Color(0.45, 1.0, 0.9)) -> void:
	_letters = letters
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.mesh.size = size
	var dark := StandardMaterial3D.new()
	dark.roughness = .48
	dark.metallic_specular = .12
	dark.albedo_color = Color(0.03, 0.06, 0.07)
	glass.material_override = dark
	Stuff.whole(glass, "wax")   # matt and without grain: glass would mirror a bright room and hide the letters
	add_child(glass)
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["monospace"])
	_label.font = _font
	_label.font_size = 64
	_label.outline_size = 0
	_phosphor = colour
	_label.modulate = colour.darkened(.25)
	_label.shaded = false
	_label.double_sided = false
	# Monospace letters are about 0.6 of their height wide: fit `letters` of them across the strip, and one line in its height.
	_label.pixel_size = minf(size.x * 0.94 / (letters * 0.6), size.y * 1.1) / 64.0
	_label.position.z = 0.0003   # on the glass, not in front of it
	add_child(_label)


# Only a text too long for the strip rolls, so only then is there work each frame.
func _ready() -> void:
	var parent := get_parent()
	while parent and not parent is House:
		parent = parent.get_parent()
	if parent is House:
		parent.daylight_changed.connect(_brightness)
		_brightness(parent.solar_hour)
	_show()
	set_process(_rolls())


func _brightness(hour: float) -> void:
	# Only the characters emit light. The smoked glass reflects the room.
	_label.modulate = _phosphor.darkened(.18 + .42 * House.time_weights(hour).w)


func _rolls() -> bool:
	return shown and text.length() > _letters


func _show() -> void:
	var say := text.to_upper() if shown else ""
	if say.length() > _letters:
		var round := say + GAP
		var from := int(_time / ROLL) % round.length()
		say = (round + round).substr(from, _letters)
	_label.text = say


func _process(dt: float) -> void:
	if shown and _rolls():
		_time += dt
		if int(_time / ROLL) != _step:   # a letter on: only then is there anything new to show
			_step = int(_time / ROLL)
			_show()
