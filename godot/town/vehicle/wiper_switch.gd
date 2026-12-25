# A four-position switch below WASH. The motor changes gear at the foot
# of the screen, so turning the dial never jumps a blade across the glass.
extends Node3D

const Trim := preload("res://lib/car_trim.gd")
const CarPanel := preload("res://lib/car_panel.gd")
const Weather := preload("res://town/weather/ground_state.gd")

enum {OFF, AUTO, LOW, HIGH}
const PITCH := .45 * Knob.FOLLOW   # one mouse-wheel notch per position
const SLOW := 1.45                # seconds out and back
const FAST := .90

var mode := OFF
var running := OFF
var _one: Node
var _key: Knob
var _fall := 0.0
var _manual := false
var _wash_next := false


func install(one: Node) -> Knob:
	_one = one
	name = "Wiper switch"
	one.frame.add_child(self)
	# The lower edge of the dash projects toward the driver's knee.
	# Tuck the mounting sleeve under it so the wheel clears the scale.
	position = Vector3(-.674, .592, -.438)
	basis = Basis(Vector3.UP, .12) * Basis(Vector3.RIGHT, -.28)
	var dash: RefCounted = one.dashboard if one.dashboard else CarPanel.new()
	var trim: Color = one.dashboard.trim if one.dashboard else CarPanel.STEEL
	_socket(dash, trim)

	# The same ribbed cap and two-finger grip as the heater.
	if one.dashboard:
		dash.take(load("res://lib/pc_shapes/cabins.gd").knob(dash.made, trim, 19))
	else:
		dash.disc(Vector3.BACK * 11, 19, 24, CarPanel.SLATE)
		dash.ring(Vector3.BACK * 11, 18, 14, trim, 1)
	dash.disc(Vector3.BACK * 12, 14.5, .3, CarPanel.BLACK)
	dash.line(Vector3.BACK * 13.3, Vector2(0,-3), Vector2(0,17), 6, CarPanel.BLACK)
	dash.line(Vector3.BACK * 13.7, Vector2(0,-2), Vector2(0,16.5), 3.9, CarPanel.CREAM, .98)
	var cap: MeshInstance3D = dash.finish(self, "moving wiper switch", Vector3.BACK * 5)
	cap.mesh.generate_triangle_mesh()  # installed after the dashboard's other controls
	Trim.solid(cap)
	_key = Knob.new()
	_key.axis = Vector3.FORWARD
	_key.low = -1.5 * PITCH
	_key.high = 1.5 * PITCH
	_key.ticks = HIGH
	cap.add_child(_key)
	_key.within = .052
	_key.turn_to(_key.low)
	_key.turned.connect(_select)
	_key.released.connect(_snap)
	if one.car.wheel:
		one.car.wheel.others.append(cap)
	return _key


# Backlit strokes share the socket's surface and instrument paint.
func _socket(dash: RefCounted, trim: Color) -> void:
	dash.panel(Vector3.ZERO, 122, 85, 12, 89, CarPanel.INK, 4)
	dash.panel(Vector3.BACK * 3, 118, 81, 10, 6, trim, 2)
	dash.panel(Vector3.BACK * 5, 113, 76, 8, 5, CarPanel.BLACK, 1)
	dash.ring(Vector3.BACK * 5, 24, 23, trim, 3)
	dash.ring(Vector3.BACK * 8, 23, 20.9, CarPanel.SLATE)
	dash.ring(Vector3.BACK * 8, 20.9, 20.9, CarPanel.INK, -3)
	for i in 4:
		var spoke := Vector2(0,1).rotated(-(i - 1.5) * PITCH)
		dash.line(Vector3.BACK * 8.3, spoke * 21, spoke * 27, 2.4, CarPanel.CREAM, .9)
	_word(dash, "OFF", -38, 18)
	_word(dash, "AUTO", -13, 31)
	_word(dash, "LOW", 12, 31)
	_word(dash, "HIGH", 37, 17)
	_word(dash, "WIPERS", 0, -30)
	for side in [-1, 1]:
		dash.screw(Vector3(49 * side,-28,5.4), side * .8)
	var p := Vector3(-38, -4, 5.4)
	dash.stroke(p, [Vector2(-8,-5), Vector2(-11,3), Vector2(0,6), Vector2(11,3),
			Vector2(8,-5), Vector2(0,-3), Vector2(-8,-5)], 1.5, CarPanel.CREAM, .8)
	dash.line(p, Vector2(0,-3), Vector2(6,3), 2, CarPanel.CREAM, .8)
	for i in 3:
		dash.line(Vector3(38,-4,5.4), Vector2(5*i-5,-6), Vector2(5*i-5,i*4-1), 2.4, CarPanel.CREAM, .8)
	Trim.solid(dash.finish(self, "Wiper socket"))


# Small block capitals, 4 x 6 mm. Each pair gives x then y on the printing plate.
const LETTERS := {
	"A": ["002640","1232"], "E": ["46060040","0323"], "F": ["000646","0323"],
	"G": ["460600404323"], "H": ["0006","0343","4046"], "I": ["062646","2026","0040"],
	"L": ["060040"], "O": ["0006464000"], "P": ["0006464303"], "R": ["0006464303","2340"],
	"S": ["460603434000"], "T": ["0646","2026"], "U": ["06004046"], "W": ["0600234046"]
}


func _word(dash: RefCounted, word: String, x: float, y: float) -> void:
	var at := Vector3(x - 3.1 * (word.length() - 1) - 2, y - 3, 5.5)
	for letter in word:
		for line: String in LETTERS[letter]:
			var points := PackedVector2Array()
			for i in range(0, line.length(), 2):
				points.append(Vector2(int(line[i]), int(line[i+1])))
			dash.stroke(at, points, 1.24, CarPanel.CREAM, .96)
		at.x += 6.2


func _select(_direction: int) -> void:
	var choice := roundi(_key.share() * HIGH)
	if mode != choice:
		mode = choice
		_update()


func _snap(_hand: XRController3D) -> void:
	_key.turn_to(_key.low + mode * PITCH)


# Sense what is falling here, not wet tarmac or snow left on the ground.
func weather(sky: String) -> void:
	var snow: float = Weather.SNOW.get(sky, 0.0) if _one.car.open else 0.0
	_one.wash.snowfall(snow)
	_fall = maxf(snow, Weather.RAIN.get(sky, 0.0)) if _one.car.open else 0.0
	_update()


func _update() -> void:
	running = mode
	if not _one.car.driven or _one.car.state != _one.car.READY:
		running = OFF
	elif mode == AUTO:
		# Flurries stay below the sensor threshold. Rain and steady snow
		# get a low sweep. A storm or blizzard calls for high.
		running = HIGH if _fall >= .85 else LOW if _fall >= .4 else OFF
	if running != OFF and _one._wipe_time == 0.0:
		var period := FAST if running == HIGH else SLOW
		_manual = true
		_one._wipe_time = _one.STROKE
		_one._wipe_rate = _one.STROKE / period
		_one.wash.sweep(period)
		_one.set_process(true)


func request_wash() -> void:
	_wash_next = _manual


func parked() -> void:
	_manual = false
	if _wash_next:
		_wash_next = false
		if _one.car.driven:
			_one._wash_glass(null)
	_update()


func tidy() -> void:
	mode = OFF
	running = OFF
	_key.turn_to(_key.low)
	_manual = false
	_wash_next = false
