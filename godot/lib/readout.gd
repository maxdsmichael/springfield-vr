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
			_show()
var shown := true:   # the menu can switch displays off
	set(value):
		shown = value
		_show()
var _letters := 16
var _label := Label3D.new()
var _time := 0.0


func _init(size: Vector2, letters := 16, colour := Color(0.45, 1.0, 0.9)) -> void:
	_letters = letters
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.mesh.size = size
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.03, 0.06, 0.07)
	glass.material_override = dark
	add_child(glass)
	_label.font = SystemFont.new()
	_label.font.font_names = PackedStringArray(["monospace"])
	_label.font_size = 64
	_label.outline_size = 0
	_label.modulate = colour
	_label.shaded = false
	_label.double_sided = false
	# Monospace letters are about 0.6 of their height wide: fit `letters` of them across the strip, and one line in its height.
	_label.pixel_size = minf(size.x * 0.94 / (letters * 0.6), size.y * 1.1) / 64.0
	_label.position.z = 0.0003   # on the glass, not in front of it
	add_child(_label)


func _show() -> void:
	var say := text.to_upper() if shown else ""
	if say.length() > _letters:
		var round := say + GAP
		var from := int(_time / ROLL) % round.length()
		say = (round + round).substr(from, _letters)
	_label.text = say


func _process(dt: float) -> void:
	if shown and text.length() > _letters:
		_time += dt
		_show()
