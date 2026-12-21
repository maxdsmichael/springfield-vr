# Local details for the PC town's Classic tavern. All scenery is static.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const GLASS := [Color("268968"), Color("384779"), Color("86a544"), Color("206885"), Color("a35237")]
const PAPER := [Color("ffde95"), Color("98d8cd"), Color("aad4ed"), Color("e79b76")]
const TRIM := Color("74332d")
const LIP := Color("af5736")


func setup(_app: Node, lots: Array) -> void:
	for lot: Dictionary in lots:
		if lot.id != "moes":
			continue
		# The west annex is part of the lot. Measure from the street door.
		position = lot.entry - Vector3(4.8, 0, 0)
		var b := Batch.new()
		_cabinet(b, 2.787, 0)
		_cabinet(b, 6.813, 2)
		_window_trim(b, 2.70)
		_window_trim(b, 6.90)
		b.frame = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(9.6, 0, 0))
		_window_trim(b, 1.85)
		_window_trim(b, 5.75)
		b.frame = Transform3D.IDENTITY
		_booths(b)
		_tile(b)
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = .86
		b.bake(self, "Bar joinery and tile", paint, 24.0)
		return


# Leave the glass to the street mesh. A single sheet is visible both ways.
# These returns stop below the signs and above the upholstered booth caps.
func _window_trim(b: Batch, x: float) -> void:
	for side: float in [-1, 1]:
		var edge := x + side * 0.982
		b.box(Vector3(edge, 1.73, -0.044), Vector3(0.092, 1.032, 0.096), TRIM)
		b.box(Vector3(edge - side * 0.016, 1.73, -0.103), Vector3(0.028, 1.032, 0.022), LIP)
	b.box(Vector3(x, 2.284, -0.058), Vector3(2.09, 0.076, 0.124), TRIM)
	b.box(Vector3(x, 1.172, -0.076), Vector3(2.10, 0.084, 0.16), TRIM)
	b.box(Vector3(x, 1.19, -0.168), Vector3(2.08, 0.028, 0.024), LIP)


# Each display sits against a frosted panel inside its existing frame.
# The bottom shelf stops short of the worktop edge.
func _cabinet(b: Batch, x: float, offset: int) -> void:
	b.panel(x, 1.695, -7.135, .504, 1.362, Color("271b2d"))
	for side: int in [-1, 1]:
		b.box(Vector3(x+side*.246, 1.695, -7.077), Vector3(.012, 1.362, .12), TRIM)
	for row in 3:
		var y := 1.056 + row*.448
		b.box(Vector3(x, y-.021, -7.077), Vector3(.48, .042, .12), TRIM)
		b.box(Vector3(x, y-.009, -7.015), Vector3(.482, .012, .008), LIP)
		for slot in 4:
			var k := offset + row*4 + slot
			var height := .285 + .021*((k*3)%5)
			var radius := .042 if k%3 else .049
			var foot := Vector3(x+(slot-1.5)*.113, y, -7.076)
			_bottle(b, foot, radius, height, GLASS[k%5], PAPER[(k+row)%4])


func _bottle(b: Batch, foot: Vector3, r: float, h: float, glass: Color, label: Color) -> void:
	var levels := [0.0, .14, .5, .59, .72, .91, .93, 1.0]
	var widths := [1.0, 1.0, 1.0, 1.0, .39, .39, .48, .48]
	var bands := [glass, label, glass, glass, glass, label, Color("cc6842")]
	for side in 8:
		var u := Vector3.RIGHT.rotated(Vector3.UP, (side+.5)*TAU/8)*r
		var v := Vector3.RIGHT.rotated(Vector3.UP, (side+1.5)*TAU/8)*r
		var a := foot+u
		var d := foot+v
		for i in range(1, levels.size()):
			var center := foot + Vector3.UP*h*float(levels[i])
			var next_a := center + u*float(widths[i])
			var next_d := center + v*float(widths[i])
			b.face(a, d, next_d, bands[i-1], next_a)
			a = next_a
			d = next_d
		b.face(foot+Vector3.UP*h, a, d, Color("e8ad73"))
	b.panel(foot.x, foot.y+.32*h, foot.z+r*.93+.001, r*.58, h*.09, glass)
	b.panel(foot.x, foot.y+.21*h, foot.z+r*.93+.001, r*1.1, h*.019, glass)


# Raised piping and cloth-covered buttons on the four channelled backrests.
func _booths(b: Batch) -> void:
	for x: float in [1.931, 3.55, 6.051, 7.67]:
		var facing := 1.0 if x == 1.931 or x == 6.051 else -1.0
		b.box(Vector3(x, 1.024, -.582), Vector3(.012, .012, .974), Color("e49a89"))
		for channel in 5:
			var at := Vector3(x+facing*.002, .805, -.182-.2*channel)
			var center := at + Vector3.RIGHT*facing*.01
			for k in 8:
				var a := Vector3.UP.rotated(Vector3.RIGHT, facing*k*TAU/8)*.016
				var c := Vector3.UP.rotated(Vector3.RIGHT, facing*(k+1)*TAU/8)*.016
				b.face(center, at+a, at+c, Color("ee7783") if k < 2 or k > 5 else Color("952549"))


# Dark blue ceramic with a narrow grout reveal. Leave the threshold bare.
func _tile(b: Batch) -> void:
	b.frame = Transform3D(Basis(Vector3.RIGHT, -PI*.5), Vector3(0, .002, 0))
	b.panel(4.8, 3.8, 0, 9.54, 7.54, Color("142440"))
	for column in 16:
		for row in 13:
			var tint := Color("304779") if (column*3+row)%7 == 0 else Color("2b4172")
			b.panel(.3+column*.6, .32+row*.58, .002, .589, .569, tint)
