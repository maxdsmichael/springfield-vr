extends "res://lib/menu_icon.gd"
## Small ink drawings for the town presets. Keep the same line weight as the House page.


func _init(id: String) -> void:
	super(id)


func _draw() -> void:
	draw_set_transform((size - Vector2.ONE * 70.0) * .5, 0, Vector2.ONE * 70.0 / 96.0)
	match key:
		"spring":
			_draw_icon("weather")
		"fall":
			_shape([21,66,14,45,26,50,23,23,39,33,52,9,60,28,85,21,70,49,84,53,57,70,61,81,28,74], RED)
			_line([11,86,60,43])
			_line([35,42,39,62,58,62], INK, 4)
		"summer":
			_disc(48, 45, 28, GOLD)
			for i in 5:
				var ray := Vector2.LEFT.rotated(i * PI / 4)
				draw_line(Vector2(48,45) + ray * 33, Vector2(48,45) + ray * 42, INK, 5, true)
			_line([6,54,90,54], INK, 7)
			_line([18,67,78,67], RED, 7)
			_line([33,80,63,80], RED, 7)
		"night":
			_shape([55,9,43,20,38,35,42,51,55,61,69,64,83,60,74,74,60,82,43,84,26,76,15,64,10,48,12,32,23,18,39,10], GOLD)
			_shape([70,16,74,28,86,32,74,36,70,48,66,36,54,32,66,28], PAPER)
		"winter":
			_flake(Vector2(48,48), 40)
		"blizzard":
			_flake(Vector2(60,34), 27)
			_line([6,34,26,26], INK, 5)
			_line([6,57,34,47], INK, 5)
			_line([9,81,47,66,66,67,87,57], INK, 6)
			_line([36,86,83,72], BLUE, 6)
		"hurricane":
			for width in [18, 9]:
				for i in 2:
					var path := PackedVector2Array()
					for k in 25:
						var u := k / 24.0
						path.append(Vector2(48,48) + Vector2.from_angle(PI*i + .53 - u*2.97) * (17 + u*u*29))
					draw_polyline(path, INK if width == 18 else BLUE, width, true)
		"halloween":
			_shape([39,36,43,10,58,7,54,34], GREEN)
			_disc(34,53,30, RED)
			_disc(62,53,30, RED)
			_disc(48,55,32, Color("ff992d"))
			_shape([26,49,34,38,41,49], GOLD)
			_shape([55,49,63,38,70,49], GOLD)
			_line([24,60,37,70,45,63,56,70,72,60])
		"christmas":
			_shape([40,68,56,68,56,88,40,88], Color("b58060"))
			_shape([48,8,73,38,63,38,80,55,68,55,88,76,8,76,28,55,16,55,33,38,23,38], GREEN)
			_disc(48,15,11,GOLD)
			_disc(41,44,8,RED)
			_disc(57,63,8,PINK)
		"hanukkah":
			for n in range(1, 5):
				var x := 10 * n
				_line([48-x,36,48-x,38+x*.38,48,40+x*.82,48+x,38+x*.38,48+x,36], INK, 4)
			_line([48,22,48,86,27,86,69,86], INK, 7)
			for n in range(-4,5):
				var p := Vector2(48+n*10, 12 if n==0 else 26)
				draw_line(p + Vector2.UP * 7, p + Vector2.DOWN * 5, INK, 9)
				draw_line(p + Vector2.UP * 4, p + Vector2.DOWN * 2, GOLD, 5)
		"holidays":
			_shape([16,38,80,38,80,83,16,83], GREEN)
			_shape([45,34,22,30,18,17,30,10,46,19,51,30,59,12,75,13,79,25,62,34], RED)
			_shape([10,32,86,32,86,49,10,49], GOLD)
			_shape([40,32,56,32,56,83,40,83], RED)
		"july4":
			for i in 12:
				var ray := Vector2.from_angle(i * TAU / 12.0)
				var a := Vector2(48,48) + ray * 15
				var b := Vector2(48,48) + ray * (42 if i%2 else 32)
				draw_line(a, b, INK, 10, true)
				draw_line(a, b, RED if i%2 else BLUE, 5, true)
			_disc(48,48,11,GOLD)
		"newyear":
			# Both hands straight up, with sparks flying off the case.
			for a: float in [-2.62, -2.1, -.52, 0, .52, 2.1, 2.62, PI]:
				var ray := Vector2.UP.rotated(a)
				draw_line(Vector2(48,50) + ray * 36, Vector2(48,50) + ray * 46, INK, 10, true)
				draw_line(Vector2(48,50) + ray * 37, Vector2(48,50) + ray * 45, GREEN, 5, true)
			_disc(48,50,34,GOLD)
			_disc(48,50,26,PAPER)
			for i in range(1, 12):
				var ray := Vector2.UP.rotated(i * TAU / 12.0)
				draw_line(Vector2(48,50) + ray * 16, Vector2(48,50) + ray * 19, INK, 3, true)
			_line([48,53,48,30], INK, 7)


func _flake(at: Vector2, reach: float) -> void:
	for width in [11, 5]:
		var tint := INK if width == 11 else BLUE
		for i in 6:
			var ray := Vector2.UP.rotated(i * TAU / 6)
			draw_line(at, at + ray * reach, tint, width, true)
			for side in [-1,1]:
				draw_line(at + ray * reach * .53, at + ray.rotated(.34 * side) * reach * .85, tint, width, true)
