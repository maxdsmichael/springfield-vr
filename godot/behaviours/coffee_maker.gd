# Behaviour "coffee_maker": the countertop drip coffee brewer on the kitchen's east counter.
#
# The rocker switch on its front is the game's own, split off in the room's spec ("moving coffee switch",
# a button). Push it with a fingertip (or press the thumb button while holding the brewer) and it lights
# up, and coffee drips from the bottom of the filter basket straight down into the glass "coffee pot"
# standing under it, a Vessel. With the pot taken away it drips onto the warming plate, as a real one
# does. It switches itself off after BREW_SECONDS, or when the pot is full; push the switch again to stop
# it sooner. The stream is lib/water.gd, told the coffee's colour, which the pot takes on as it fills.
extends Node3D

const COFFEE_COLOUR := Water.COFFEE
const DRIP_LOCAL := Vector3(0.0045, 0.186, 0.012)   # the middle of the underside of the filter basket, in the prop's own frame
const SWITCH_OFF := Color("#7A2220")
const SWITCH_ON := Color(1.0, 0.28, 0.18)
const BREW_SECONDS := 10.0

var app: Node
var prop: MeshInstance3D
var carried: Carried
var pot_carried: Carried
var pot_vessel: Vessel
var brew_button: PushButton
var water: Water
var brewing := false
var brews := 0

var _switch_mat: StandardMaterial3D
var _steam_cd := 0.0
var _time_left := 0.0
var _thumb_was := false


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	carried = prop.get_meta("carried", null)

	var pot_mesh := prop.find_child("coffee pot", true, false) as Node3D
	if pot_mesh == null and prop.get_parent():
		pot_mesh = prop.get_parent().find_child("coffee pot", true, false) as Node3D
	if pot_mesh:
		pot_carried = pot_mesh.get_meta("carried", null)
		var vessels := pot_mesh.find_children("*", "Vessel", true, false)
		if not vessels.is_empty():
			pot_vessel = vessels[0]

	_build_switch_and_drip()

	if carried:
		carried.taken.connect(func(hand: XRController3D):
			_thumb_was = app.grabber.pressing_thumb(hand)
			set_physics_process(true))
		carried.released.connect(func(_hand: XRController3D):
			if not brewing:
				set_physics_process(false))
	set_physics_process(false)


func _build_switch_and_drip() -> void:
	var sw := prop.find_child("moving coffee switch", true, false) as MeshInstance3D
	_switch_mat = StandardMaterial3D.new()   # its own paint, so it can light up
	_switch_mat.albedo_color = SWITCH_OFF
	sw.material_override = _switch_mat
	brew_button = PushButton.on(sw)
	brew_button.pressed.connect(func(hand):
		toggle_brew(hand))

	water = Water.new()
	water.name = "coffee drip"
	water.position = DRIP_LOCAL
	prop.add_child(water)
	water.set_liquid(COFFEE_COLOUR)
	if carried and carried.body:
		water.past = [carried.body.get_rid()]


func toggle_brew(hand: Node = null) -> void:
	_set_brewing(not brewing, hand)


func supply_changed(powered: bool) -> void:
	if not powered and brewing:
		_set_brewing(false)
		set_physics_process(carried != null and carried.holder != null)


func _set_brewing(on_now: bool, hand: Node = null) -> void:
	if on_now and not app.house.appliances_on:
		return
	if brewing == on_now:
		return
	brewing = on_now
	if brewing:
		brews += 1
		_time_left = BREW_SECONDS
		_switch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_switch_mat.albedo_color = SWITCH_ON
	else:
		_switch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_switch_mat.albedo_color = SWITCH_OFF
	if water:
		water.set_liquid(COFFEE_COLOUR)
		water.flow = 0.36 if brewing else 0.0
	if app.house.appliances_on:
		Sounds.play("knob_click", prop.global_position, -4.0, 1.15 if brewing else 0.92)
	if hand is XRController3D:
		Haptics.tap(hand, 0.45)
	if brewing:
		set_physics_process(true)


func _physics_process(dt: float) -> void:
	var holder := carried.holder if carried else null
	if holder != null:
		var thumb_now: bool = app.grabber.pressing_thumb(holder)
		if thumb_now and not _thumb_was:
			toggle_brew(holder)
		_thumb_was = thumb_now

	if brewing:
		_time_left -= dt
		_steam_cd -= dt
		if _steam_cd <= 0.0:
			_steam_cd = 0.45 * randf_range(0.6, 1.4)
			Fire.spawn_puff(self, prop.to_global(DRIP_LOCAL + Vector3(-0.02 + randf_range(-0.012, 0.012), 0.02, randf_range(-0.012, 0.012))), Color(0.95, 0.96, 0.98), 0.022, 0.24, 0.85)
		var pot_full: bool = pot_vessel != null and pot_carried != null and pot_carried.seat == carried and pot_vessel.water >= pot_vessel.holds * 0.92
		if _time_left <= 0.0 or pot_full:
			_set_brewing(false)
			return
	elif holder == null:
		set_physics_process(false)


func tidy() -> void:
	_set_brewing(false)
	if pot_vessel:
		pot_vessel.tidy()
	set_physics_process(false)
