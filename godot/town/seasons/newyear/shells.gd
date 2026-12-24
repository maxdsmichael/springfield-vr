extends "res://town/seasons/festivals/fireworks.gd"
## The sky at midnight. July's sparks and shader, with a clock that runs once. The show at
## Town Hall says how many seconds have gone by since the first rocket left.
##
## Every shell opens beside the hall and above the roofs. The sky behind the ball, the clock
## and the burning roof stays free, from the stand and from where you arrive.

const Ornaments := preload("res://town/seasons/festivals/ornaments.gd")
const RISE := 1.35    # from launch to burst, as in the shader
const STAND := Vector3(-57.7, 1.3, 86.2)
const HOME := Vector3(6, 1.3, 11)
# Where they open, and how far the sparks reach. Seen from the stand: left of the hall, right
# of it, high on the left, far left. From home they stand on both sides of the hall's tower.
const PLACES := [
	Vector4(-92, 53, 13, 27), Vector4(-25, 46, 45, 15), Vector4(-86, 75, 1, 24), Vector4(-111, 60, 41, 23),
]

var length := 0.0    # when the last spark is out
var _rng := RandomNumberGenerator.new()
var _sparks := SurfaceTool.new()


func build() -> void:
	name = "New Year fireworks"
	top_level = true    # the shader needs the sparks in world space
	_rng.seed = 2027
	_sparks.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The first one opens alone, while the ball goes into the roof.
	_gold(0.0, 0)
	# Every wait is drawn anew, so no beat shows. No second ever holds more than three
	# bursts (decision T10).
	var launch := 2.0
	for lap in 9:
		# Three mint rings, then gold trailing down over the roofs.
		for i in 3:
			_ring(launch, lap + i)
			launch += _rng.randf_range(.36, .64)
		launch += _rng.randf_range(.7, 1.5)
		_gold(launch, lap + 3, .6)
		launch += _rng.randf_range(1.2, 2.4)
	# The finish, and after a breath the last three together.
	for i in 15:
		if _rng.randf() < .35:
			_ring(launch, i)
		else:
			_gold(launch, i, .6)
		launch += _rng.randf_range(.35, .5)
	for place in 3:
		_gold(launch + .8, place, .5)
	_finish(_sparks)
	_sparks.clear()    # it would keep a second copy of every spark
	hide()


func show_at(seconds: float) -> void:
	visible = seconds >= 0.0 and seconds < length
	if visible:
		material_override.set_shader_parameter("show_clock", seconds)


func stop() -> void:
	show_at(-1.0)


# At a slower pace the sparks hang in the sky and trail gold behind them.
func _gold(launch: float, place: int, pace := 1.0) -> void:
	var shell := _shell(launch, place)
	var at := Vector3(shell.x, shell.y, shell.z)
	for i in SPARKS:
		var life := pace * _rng.randf_range(.85, 1.0)
		length = maxf(length, launch + RISE + 2.32 / life)
		_spark(_sparks, at, -launch, _anywhere(), shell.w * _rng.randf_range(.71, 1.0),
				Color(Ornaments.AMBER if _rng.randf() > .2 else COLOURS[3], life),
				[0, .09, .38, 1] if pace == 1.0 else [0, .05, .14, .3, .5, .75, 1])


# A hoop around a small gold heart. It faces halfway between the stand and home.
func _ring(launch: float, place: int) -> void:
	var shell := _shell(launch, place)
	var at := Vector3(shell.x, shell.y, shell.z)
	var stand := at.direction_to(STAND)
	var home := at.direction_to(HOME)
	var hoop := Basis.looking_at(stand + home * signf(stand.dot(home)))
	for i in 36:
		_spark(_sparks, at, -launch, hoop * Vector3.UP.rotated(Vector3.BACK, TAU * i / 36), shell.w * .8, Ornaments.LIT_MINT)
	for i in 18:
		_spark(_sparks, at, -launch, _anywhere(), shell.w * _rng.randf_range(.24, .34), Ornaments.AMBER)


# Each spark draws its own way out. Even steps round a ball would show as lines.
func _anywhere() -> Vector3:
	return Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()


# The rocket. Only the first shell stands exactly in its place.
func _shell(launch: float, place: int) -> Vector4:
	var shell: Vector4 = PLACES[place % PLACES.size()]
	if launch > 0.0:
		shell += Vector4(_rng.randf_range(-.35, .35), _rng.randf_range(-.1, .35), _rng.randf_range(-.35, .35),
				_rng.randf_range(-.15, 0)) * shell.w
	_spark(_sparks, Vector3(shell.x, shell.y, shell.z), -launch, Vector3.UP, -1, COLOURS[1])
	return shell
