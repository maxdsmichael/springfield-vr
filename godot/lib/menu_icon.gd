# Small ink drawings in a 96-pixel square. No textures or per-frame animation.
extends Control

const INK := Color("1a1010")
const GOLD := Color("fed90f")
const PINK := Color("ef96af")
const BLUE := Color("8edbfa")
const GREEN := Color("55ba87")
const RED := Color("ef6a43")
const PURPLE := Color("ae87d4")
const PAPER := Color("fffdf5")
var key: String


func _init(setting: String) -> void:
	key = setting
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _line(points: Array, colour := INK, width := 6.0) -> void:
	var path := PackedVector2Array()
	for i in range(0, points.size(), 2):
		path.append(Vector2(points[i], points[i + 1]))
	draw_polyline(path, colour, width, true)


func _shape(points: Array, colour: Color) -> void:
	var path := PackedVector2Array()
	for i in range(0, points.size(), 2):
		path.append(Vector2(points[i], points[i + 1]))
	draw_colored_polygon(path, colour)
	path.append(path[0])
	draw_polyline(path, INK, 5.0, true)


func _disc(x: float, y: float, r: float, colour: Color) -> void:
	draw_circle(Vector2(x, y), r, INK, true, -1, true)
	draw_circle(Vector2(x, y), r - 5, colour, true, -1, true)


func _draw() -> void:
	draw_set_transform((size - Vector2(96, 96)) / 2)
	_draw_icon(key)


func _draw_icon(icon: String) -> void:
	match icon:
		"time":
			for i in 12:
				var ray := Vector2.RIGHT.rotated(i * TAU / 12.0)
				draw_line(Vector2(48, 48) + ray * 31, Vector2(48, 48) + ray * 43, INK, 6, true)
			_disc(48, 48, 27, GOLD)
			draw_arc(Vector2(48, 48), 15, 3.4, 4.65, 12, PAPER, 5, true)
		"season":
			_shape([19, 66, 15, 47, 26, 51, 23, 23, 39, 34, 52, 10, 59, 28, 83, 20, 70, 50, 83, 52, 55, 71, 60, 80, 28, 74], GREEN)
			_line([11, 86, 60, 43])
			_line([36, 42, 39, 62, 57, 62], INK, 4)
		"weather":
			for x in [29, 48, 67]:
				_line([x, 66, x - 7, 82], INK, 9)
				_line([x, 66, x - 7, 82], BLUE, 4)
			for colour in [INK, PAPER]:
				var r := 0 if colour == INK else -5
				draw_circle(Vector2(29, 41), 21 + r, colour, true, -1, true)
				draw_circle(Vector2(49, 33), 26 + r, colour, true, -1, true)
				draw_circle(Vector2(69, 43), 19 + r, colour, true, -1, true)
				draw_rect(Rect2(29, 35, 40, 27 + r), colour)
		"doors":
			_shape([20, 82, 20, 12, 76, 12, 76, 82], PINK)
			_shape([30, 82, 30, 22, 66, 22, 66, 82], Color("b87446"))
			_disc(56, 53, 8, GOLD)
			_line([9, 83, 87, 83])
		"spills":
			_shape([10, 74, 24, 63, 60, 61, 84, 69, 87, 77, 65, 83, 31, 83], BLUE)
			_shape([46, 9, 64, 37, 63, 49, 56, 57, 45, 60, 34, 56, 28, 47, 29, 37], BLUE)
			_line([36, 39, 36, 46, 41, 50], PAPER, 5)
			_line([49, 74, 68, 72], PAPER, 4)
		"lights":
			_shape([36, 57, 60, 57, 58, 76, 53, 83, 43, 83, 38, 76], BLUE)
			_disc(48, 39, 29, GOLD)
			_line([39, 72, 58, 72], INK, 4)
			_line([44, 65, 39, 39, 48, 47, 57, 39, 52, 65], INK, 4)
			draw_arc(Vector2(48, 39), 17, 3.4, 4.65, 12, PAPER, 5, true)
		"turn":
			draw_arc(Vector2(46, 49), 30, -2.9, 2.35, 36, INK, 19, true)
			draw_arc(Vector2(46, 49), 30, -2.9, 2.35, 36, GREEN, 9, true)
			_shape([7, 64, 43, 63, 20, 38], GREEN)
		"turn_speed":
			_disc(48, 50, 38, BLUE)
			for i in 5:
				var ray := Vector2.RIGHT.rotated(PI + i * PI / 4.0)
				draw_line(Vector2(48, 50) + ray * 22, Vector2(48, 50) + ray * 30, INK, 5, true)
			_shape([39, 54, 67, 34, 49, 65], RED)
			_disc(45, 59, 9, GOLD)
		"speed":
			_shape([11, 55, 19, 23, 38, 32, 48, 24, 67, 46, 83, 52, 88, 67, 11, 67], RED)
			_shape([11, 60, 87, 60, 87, 72, 11, 72], PAPER)
			_line([54, 32, 43, 42], PAPER)
			_line([63, 41, 53, 50], PAPER)
		"holding":
			_shape([16, 31, 48, 14, 81, 31, 81, 68, 48, 85, 16, 68], GOLD)
			_shape([16, 31, 48, 14, 81, 31, 48, 48], PAPER)
			_shape([48, 48, 81, 31, 81, 68, 48, 85], RED)
			_line([24, 46, 40, 55], INK, 4)
		"floor", "floor_fine":
			_shape([13, 10, 43, 10, 43, 86, 13, 86], GOLD if icon == "floor" else PINK)
			for i in 7:
				_line([40, 18 + i * 10, 24 if i % 2 == 0 else 32, 18 + i * 10], INK, 4)
			var offset := 0 if icon == "floor" else 12
			_line([69, 14 + offset, 69, 82 - offset])
			_line([54, 30 + offset, 69, 14 + offset, 84, 30 + offset])
			_line([54, 66 - offset, 69, 82 - offset, 84, 66 - offset])
		"ink":
			_shape([12, 84, 18, 58, 66, 10, 86, 30, 38, 78], GOLD)
			_shape([12, 84, 18, 58, 38, 78], PAPER)
			_shape([55, 21, 66, 10, 86, 30, 75, 41], PINK)
			_line([13, 82, 20, 75], INK, 8)
		"detail":
			_shape([9, 16, 87, 16, 87, 80, 9, 80], BLUE)
			_shape([12, 77, 12, 66, 33, 42, 49, 60, 62, 49, 84, 68, 84, 77], GREEN)
			_disc(66, 34, 10, GOLD)
		"readouts":
			_line([26, 9, 44, 27, 64, 8])
			_shape([10, 27, 86, 27, 86, 81, 10, 81], PURPLE)
			_shape([19, 36, 62, 36, 62, 72, 19, 72], BLUE)
			_disc(74, 45, 8, GOLD)
			_line([68, 62, 80, 62], INK, 4)
		"tv_sound":
			_shape([10, 37, 26, 37, 50, 17, 50, 79, 26, 59, 10, 59], PURPLE)
			_line([26, 37, 26, 59], INK, 4)
			for radius in [16, 30]:
				draw_arc(Vector2(53, 48), radius, -1, 1, 16, INK, 6, true)
		"intro":
			_disc(48, 48, 39, GREEN)
			_shape([38, 29, 67, 48, 38, 67], PAPER)
		"perf_hud":
			_shape([10, 17, 86, 17, 86, 78, 10, 78], BLUE)
			_line([22, 65, 22, 48], INK, 8)
			_line([39, 65, 39, 36], INK, 8)
			_line([56, 65, 56, 44], INK, 8)
			_line([73, 65, 73, 28], INK, 8)
