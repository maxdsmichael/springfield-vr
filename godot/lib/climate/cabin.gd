extends RefCounted
## The air in one family car, the warmth of its engine and every pane of its glass.
##
## Nothing here says "frost now". The driver breathes, snow comes in on boots, the heater sends warmed
## street air where the MODE dial points, and each pane is as cold as the weather and the cabin make
## it. Mist and frost are what is left over (lib/climate/pane.gd). The dials are the only say the
## driver has: a weather report or a phone cannot reach the glass.
##
## Sizes are those of a mid-size American saloon of about 1990. Each constant is the plain engineering
## figure, with its unit.

const MoistAir := preload("res://lib/climate/moist_air.gd")
const Pane := preload("res://lib/climate/pane.gd")
const Space := preload("res://lib/climate/space.gd")
const Dashboard := preload("res://lib/car_dashboard.gd")
const Shell := preload("res://lib/climate/car_shell.gd")

const VOLUME := 2.6          # m3 of air between the glass, the seats and the dash
const DAMP_STORE := 2.0      # the seats and the headlining hold as much vapour again as the air
const TRIM := 70000.0        # J/K: the seats, the dash and the door cards, as far as the air warms them
const TRIM_LINK := 55.0      # W/K between them and the air
const SHELL := 24.0          # W/K through the roof, the doors and the floor, all lined
const SHELL_BLOWN := .4      # W/K more for each m/s of wind on the body
const LEAK := .0006          # kg/s through the seals of a shut, parked car: half its air in an hour
const LEAK_BLOWN := .5       # as much again for each 2 m/s of wind
const DOORWAY := .3          # kg/s through one door held wide open
const AJAR := .05            # radians: a door further open than this lets the street in

const ENGINE := 95000.0      # J/K: an iron block of 150 kg and 8 litres of coolant
const IDLE := 3500.0         # W into the coolant at idle,
const LOAD := 550.0          # and W more for each m/s on the road
const THERMOSTAT := 88.0     # degrees C: above this the radiator takes the rest
const ENGINE_LOSS := 12.0    # W/K from a warm block under a shut bonnet, in still air
const CORE := .75            # of the way to coolant temperature that the heater core warms its air
const BLOWER := .055         # kg/s: the fan, which has one speed and runs with the ignition
const RAM := .0012           # kg/s more through the same ducts for each m/s on the road

const BODY := 95.0           # W: a seated driver
const BREATH := 1.6e-5       # kg/s of vapour from his lungs and skin
const BOOTS := .05           # kg of snow that comes in on a pair of boots,
const COAT := 30.0           # and on a coat: half a square metre for a minute's walk in what is falling
const MATS_HOLD := .8        # kg: more than this runs out under the door
const MAT := .3              # m2 of mat that two wet boots soak,
const SOAKED := .12          # kg, when it is wet all over
const FLOOR_STILL := 5.0     # W/(m2 K) on the mats with no air sent there,
const FLOOR_BLOWN := 14.0    # and more with all of it

const STILL := 7.5           # W/(m2 K) on the room side of glass in still air: its slow rise, and radiation
const STIRRED := 2.5         # more with the fan stirring the cabin
# What the defrost slots add on each part of the windscreen, and how much of the air that touches the
# glass there is the heater's own, dry street air and not the cabin's. Then the same for the front
# door glass, which the two small outlets at the ends of the dash reach.
const JET_LOW := Vector2(30.0, .9)
const JET_HIGH := Vector2(16.0, .6)
const JET_RIM := Vector2(10.0, .45)
const JET_SIDE := Vector2(5.0, .25)
const JET_SIDE_RIM := Vector2(3.0, .15)
const FRAME := 9.0           # W/(m2 K) more that leaves the rim of a pane through its cold steel frame
const LEE := .6              # of the wind's film on glass in the body's wake: the back of the car
const SEEN := 1.0 / 64.0     # the paint is told when a film has changed by this much
const RESTS := .0004         # degrees a second: slower than this, the air has arrived
const DRY := 5e-8            # kg/s: less vapour than this on the move is none
const CRUISE := 11.0         # m/s: the road speed of a journey that is long under way

enum {SCREEN, FRONT, REAR, BACK}

# Each pane's box in the car's own frame, for the paint to find its rim: low corner, high corner.
# Along the car and up for glass in the sides. Across and up for glass that faces back.
const FRONT_BOX := Vector4(-.845, .853, .105, 1.264)
const REAR_BOX := Vector4(.219, .853, 1.077, 1.264)
const GATE_BOX := Vector4(-.637, .834, .637, 1.327)
const SEDAN_BACK := Vector4(-.77, .846, .77, 1.292)
const WAGON_SIDES := Vector4(1.19, .854, 2.03, 1.283)


class Glass:
	var kind := SCREEN
	var middle: Pane
	var rim: Pane
	var low: Pane              # the windscreen's lower part, where the defrost slots are
	var mesh: MeshInstance3D   # whose paint shows it
	var uniform: StringName
	var leaf: Node             # the door it is in, or none
	var sent := Vector4.ZERO
	var sent_low := Vector2.ZERO


var air: Space
var trim := 20.0             # degrees C
var engine := 20.0           # its coolant
var mats := 0.0              # kg of snow and meltwater on the floor
var sky: RefCounted          # the air outdoors (lib/climate/outdoors.gd)
var clock: Node              # lib/climate/climate.gd
var supply := 20.0           # what comes out of the ducts now
var _one: Node               # behaviours/marges_car.gd
var _car: Node               # town/vehicle/family_car.gd
var _dash: Dashboard
var _wash: Node
var _glass: Array[Glass] = []
var _screen: Glass
var _seated := false
var _frame := -1
## The outside of the car: the snow, the water and the ice on its glass and its paint. The glass is
## between the two: the cabin's air warms it, and what lies on it outside cools it.
var shell: Shell
var _journey := false        # working out a journey long under way: its outside has met the road's wind


func fit(one: Node, the_clock: Node) -> void:
	_one = one
	_car = one.car
	_dash = one.dashboard
	_wash = one.wash
	clock = the_clock
	sky = clock.sky
	air = Space.new(VOLUME, sky.temp, sky.ratio)
	air.buffer = DAMP_STORE
	trim = sky.temp
	engine = sky.temp
	var body: MeshInstance3D = one.prop
	shell = one.shell
	_screen = _pane(SCREEN, body, &"inside_film", null, .42, .22, 5.0)
	_screen.low = Pane.new(.40, 5.0, sky.temp)
	for door: Node in one.doors:
		var rear := "rear" in String(door.part.name)
		_pane(REAR if rear else FRONT, door.part, &"inside_film", door, .25 if rear else .28, .11 if rear else .12, 4.0)
		_wash.inside(door.part, &"own_pane", REAR_BOX if rear else FRONT_BOX)
		door.opened.connect(wake)
		door.shut.connect(wake)
	if one.sedan:
		_pane(BACK, body, &"inside_rear", null, .75, .29, 4.0)
		_wash.inside(body, &"rear_pane", SEDAN_BACK)
	else:
		# The wagon has a window each side of its load, and one more in the gate.
		_pane(BACK, body, &"inside_rear", null, .50, .26, 4.0)
		_wash.inside(body, &"rear_pane", WAGON_SIDES)
		if one._gate:
			_pane(BACK, one._gate.part, &"inside_film", one._gate, .45, .18, 4.0)
			_wash.inside(one._gate.part, &"own_pane", GATE_BOX)
			one._gate.opened.connect(wake)
			one._gate.shut.connect(wake)
	if shell:
		shell.bind(Shell.SCREEN_LOW, [_screen.low])
		for glass in _glass:
			shell.bind(_outside(glass), [glass.middle, glass.rim])
	clock.enrol(self)


func _pane(kind: int, mesh: MeshInstance3D, uniform: StringName, leaf: Node, middle: float, rim: float, millimetres: float) -> Glass:
	var glass := Glass.new()
	glass.kind = kind
	glass.mesh = mesh
	glass.uniform = uniform
	glass.leaf = leaf
	glass.middle = Pane.new(middle, millimetres, sky.temp)
	glass.rim = Pane.new(rim, millimetres, sky.temp)
	glass.rim.edge_loss = FRAME
	_glass.append(glass)
	return glass


# Which part of the car's outside a pane belongs to.
static func _outside(glass: Glass) -> int:
	return Shell.SCREEN if glass.kind == SCREEN else Shell.BACK if glass.kind == BACK else Shell.SIDES


## A dial, a door, the key or the roof over it changed.
func wake() -> void:
	clock.wake()


## 0 to 1: how much of the road the film on the windscreen hides from the driver.
func hidden() -> float:
	var low := maxf(_screen.low.mist(), _screen.low.rime())
	var high := maxf(_screen.middle.mist(), _screen.middle.rime())
	return .5 * (low + high)


## Dry and as cold as the street, with a cold engine: the morning's car. Tidy asks for this.
func reset(keep_outside := false) -> void:
	air.temp = sky.temp
	air.ratio = sky.ratio
	trim = sky.temp
	engine = sky.temp
	mats = 0.0
	for glass in _glass:
		for pane: Pane in [glass.middle, glass.rim, glass.low]:
			if pane:
				pane.glass = sky.temp
				pane.wipe()
		_show(glass)
	if shell and not keep_outside:
		shell.reset(sky.temp)
	wake()


## As it is after a long time like this: the same weather, dials, key and driver. A parked car is
## cold and dry. A scene that begins in the middle of a journey asks for this with the engine running,
## so that it does not start with a stone cold one.
func settle() -> void:
	# The forecast changes in its own time: what lies on the car stays, and thaws or builds (climate.gd).
	var keeps: bool = clock.eased
	if _car.state != _car.READY:
		reset(keeps)
		if shell and not keeps:
			shell.settle(_car.open)
		return
	engine = THERMOSTAT
	if shell and not keeps:
		shell.reset(sky.temp)
	# The car may stand at this instant, but it has come a long way. Its roof and its glass carry what
	# an hour on the road leaves on them, with the wipers going, and not an hour of standing snow.
	_journey = true
	for i in 900:
		_step(clock.STEP)
	_journey = false
	for glass in _glass:
		_show(glass)


func advance(dt: float) -> bool:
	# The block went on cooling while everything else was asleep.
	var frame := Engine.get_physics_frames()
	if _frame >= 0:
		var slept: float = float(frame - _frame) / Engine.physics_ticks_per_second * clock.PACE - dt
		if slept > dt:
			engine += (sky.temp - engine) * (1.0 - exp(-slept * ENGINE_LOSS / ENGINE))
	_frame = frame
	var busy := _step(dt)
	for glass in _glass:
		_show(glass)
	return busy


func _step(dt: float) -> bool:
	var running: bool = _car.state == _car.READY
	var manned: bool = _car.driven
	var speed := absf(_car.speed)
	var out_temp: float = sky.temp
	var out_ratio: float = sky.ratio
	var wind := 0.0
	if _car.open:
		wind = sky.wind
	elif clock.rooms:
		# Under a roof. In our own garage the air round it is the garage's.
		var room: Space = clock.rooms.around(_one.prop.global_position)
		if room:
			out_temp = room.temp
			out_ratio = room.ratio
	var blast := sqrt(wind * wind + speed * speed)
	var outer := MoistAir.wind_film(blast)

	# Snow comes in with whoever sits down.
	if manned and not _seated and sky.snowfall > 0.0:
		mats = minf(MATS_HOLD, mats + BOOTS + sky.snowfall * COAT)
	_seated = manned

	# The engine warms its coolant. The heater core and the cold round the block take from it.
	var fan := (BLOWER if running else 0.0) + RAM * speed
	var blend: float = _dash.heat.share()
	if running:
		engine += (IDLE + LOAD * speed) * dt / ENGINE
	var core := fan * MoistAir.HEAT_AIR * blend * CORE
	var loss := ENGINE_LOSS * (1.0 + .12 * blast)
	var hold := ENGINE / dt
	engine = minf(THERMOSTAT, (hold * engine + (core + loss) * out_temp) / (hold + core + loss))
	supply = out_temp + blend * CORE * maxf(0.0, engine - out_temp)

	# Where the MODE dial sends it: the dash, the feet, the screen. Each is that share of the fan's push.
	var ducts: Vector3 = Dashboard.DUCTS[_dash.air_mode()]
	var push := fan / BLOWER
	var jet := ducts.z * push
	var ajar := 0.0
	for glass in _glass:
		if glass.leaf and glass.leaf.angle() > AJAR:
			ajar += 1.0

	var was_temp := air.temp
	air.begin()
	air.flow(fan, supply, out_ratio)
	air.flow(LEAK * (1.0 + LEAK_BLOWN * .5 * blast) + DOORWAY * ajar, out_temp, out_ratio)
	air.link(SHELL + SHELL_BLOWN * blast, out_temp)
	air.link(TRIM_LINK, trim)
	if manned:
		air.heat(BODY)
		air.vapour(BREATH)
	var moving := _dry_mats(dt, ducts.y * push)
	# What lies on the outside, with the glass as warm as the last step left it.
	var weathered := shell != null and shell.step(dt, out_temp, out_ratio, _car.open, maxf(speed, CRUISE) if _journey else speed,
			engine, air.temp, _journey or (not shell.look and _one.wipers_on))

	var film := STILL + STIRRED * minf(push, 1.5)
	for glass in _glass:
		var wake_film := outer * (LEE if glass.kind == BACK else 1.0)
		if glass.leaf and glass.leaf.angle() > AJAR:
			# A pane in an open door has the street on both sides.
			glass.middle.step(dt, out_temp, out_ratio, wake_film, out_temp, wake_film)
			glass.rim.step(dt, out_temp, out_ratio, wake_film, out_temp, wake_film)
			continue
		# The outside of the pane meets the weather, or the snow and ice that lie on it.
		var out := Vector3(wake_film, out_temp, 0.0)
		if shell:
			out = shell.meets(_outside(glass))
		match glass.kind:
			SCREEN:
				var low := shell.meets(Shell.SCREEN_LOW) if shell else out
				moving += _touch(glass.low, dt, film, JET_LOW * jet, out_ratio, low)
				moving += _touch(glass.middle, dt, film, JET_HIGH * jet, out_ratio, out)
				moving += _touch(glass.rim, dt, film, JET_RIM * jet, out_ratio, out)
			FRONT:
				moving += _touch(glass.middle, dt, film, JET_SIDE * jet, out_ratio, out)
				moving += _touch(glass.rim, dt, film, JET_SIDE_RIM * jet, out_ratio, out)
			_:
				moving += _touch(glass.middle, dt, film, Vector2.ZERO, out_ratio, out)
				moving += _touch(glass.rim, dt, film, Vector2.ZERO, out_ratio, out)
	air.finish(dt)
	trim += (air.temp - trim) * (1.0 - exp(-dt * TRIM_LINK / TRIM))
	return running or manned or ajar > 0.0 or moving > DRY or absf(air.temp - was_temp) > RESTS * dt \
			or absf(trim - air.temp) > .25 or weathered


# One pane for one step. `jet` is what the heater's own air adds to the film there, and how much of the
# air on the glass it is. What the pane takes, the cabin's air gives. `out` is what its outside meets:
# W/(m2 K), towards how many degrees, and W/m2 that it is owed back.
func _touch(pane: Pane, dt: float, film: float, jet: Vector2, out_ratio: float, out: Vector3) -> float:
	var reach := minf(jet.y, 1.0)
	pane.step(dt, lerpf(air.temp, supply, reach), lerpf(air.ratio, out_ratio, reach), film + jet.x, out.y, out.x, out.z)
	air.heat(-pane.heat_taken)
	air.vapour(-pane.vapour_taken)
	return absf(pane.vapour_taken)


# Snow on the mats melts and dries into the cabin's air, fast under a hot floor vent.
func _dry_mats(dt: float, feet: float) -> float:
	if mats <= 0.0:
		return 0.0
	var foot := lerpf(air.temp, supply, minf(1.0, .7 * feet))
	var wet := MoistAir.wet_bulb(foot, air.ratio)
	var area := MAT * minf(1.0, mats / SOAKED)
	var goes := MoistAir.vapour_film(FLOOR_STILL + FLOOR_BLOWN * minf(feet, 1.5)) * area * (MoistAir.saturation(wet) - air.ratio)
	goes = clampf(goes, 0.0, mats / dt)
	mats -= goes * dt
	air.vapour(goes)
	air.heat(-goes * MoistAir.CONDENSING)
	return goes


func _show(glass: Glass) -> void:
	var film := Vector4(glass.middle.mist(), glass.rim.mist(), glass.middle.rime(), glass.rim.rime()).snappedf(SEEN)
	if film != glass.sent:
		glass.sent = film
		_wash.inside(glass.mesh, glass.uniform, film)
	if glass.low:
		var low := Vector2(glass.low.mist(), glass.low.rime()).snappedf(SEEN)
		if low != glass.sent_low:
			glass.sent_low = low
			_wash.inside(glass.mesh, &"inside_low", low)
