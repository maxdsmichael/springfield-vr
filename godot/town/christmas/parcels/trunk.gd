extends Node3D
## The sedan's own hinged lid and cargo hold. The gold sleeve on the chrome
## pull releases the catch. The player can also lift the lid by either edge.
## Both rows stay on the carpet until a hand actually takes a box.

const Solids := preload("res://town/exteriors/solids.gd")
const Wrap := preload("res://town/christmas/parcels/wrapping.gd")
const Sedan := preload("res://town/vehicle/family_car.gd")
# These are in the sedan prop's frame. The trunk node uses the axle frame.
const LATCH := Sedan.SEAT * Vector3(0,.762,2.285)
const CARPET := Sedan.SEAT * Vector3(0,.473,1.999)
# Leave room along both walls for a hand curled around the outside
# edge of a parcel, including the thick fleece trim above the palm.
const LINE := .375
const DEPTH := .283
const OPEN_TIME := .36

var latch := Holdable.new()
var opened := false
var ready_to_take := false
var _shown := false
var _handle := MeshInstance3D.new()
var _lid: Hinge
var _car: Sedan
var _boxes: Array
var _app: Node
var _live := false
var _driving := false
var _popping := false
var _closing := false
var _opening := 0.
var _placed: Transform3D


func setup(app: Node, parcels: Array, car: Sedan) -> void:
	_app = app
	_boxes = parcels
	_car = car
	for leaf in car.leaves:
		if leaf.part.name == &"moving car trunk":
			_lid = leaf
			break
	assert(_lid != null, "The sedan's hinges must be mounted before setting up parcels")
	# The car already supplies the metal bar and the solid hit by the desktop
	# ray. Just slip a gold grip and a small star over it for Santa's round.
	var grip := Solids.new()
	grip.strut(Vector3(-.082,0,0), Vector3(.082,0,0), .016, Wrap.GOLD, 12)
	for side: int in [-1,1]:
		grip.strut(Vector3(side*.076,0,0), Vector3(side*.085,0,0), .017, Wrap.LIGHT, 12)
	grip.frame.origin = Vector3(0,0,.017)
	Wrap._star(grip,.038,Wrap.CHERRY,Wrap.GOLD)
	_handle.mesh = grip.mesh_with(app.shells.paint)
	_lid.part.add_child(_handle)
	_handle.position = _lid._rest.affine_inverse() * to_global(LATCH)
	latch.locks_hand = false
	latch.priority = 2
	latch.within = .115
	_handle.add_child(latch)
	latch.taken.connect(_pop)
	set_active(false)


func set_active(active: bool) -> void:
	set_physics_process(active)
	_handle.visible = active
	if not active:
		_stop_opening()
		if _live and not _lid.holder and (opened or _closing):
			_lid.set_angle(0.)
		_closing = false
	_live = active
	_driving = _car.driven or _car.rolling
	_update_lid(true)


func _pop(hand: XRController3D) -> void:
	_app.grabber.finish_action(hand)
	if latch.enabled and not _lid.holder:
		Haptics.thud(hand,.21)
		latch.enabled = false
		opened = true
		_opening = 0.
		_popping = true
		_lid.stays = true
		_lid.opened.emit()


func _stop_opening() -> void:
	if _popping:
		_popping = false
		_lid.stays = false


func _update_lid(refresh: bool) -> void:
	var angle := _lid.angle()
	var shut := absf(angle) < Hinge.LATCHED
	opened = _live and not _closing and (_popping or not shut)
	latch.enabled = _live and not _driving and not _closing and not opened and _lid.body.freeze and not _lid.holder
	var clear := opened and not _driving and angle >= _lid.high - deg_to_rad(.5)
	# The cargo system moves sleeping parcels on the road. Refresh the
	# return points on parking or when the car has moved during Tidy.
	if not refresh and clear == ready_to_take and _shown == (opened or _closing) \
			and (_driving or _placed == global_transform):
		return
	_shown = opened or _closing
	ready_to_take = clear
	_placed = global_transform
	for i in _boxes.size():
		stow(i)


func _physics_process(dt: float) -> void:
	var moving := _car.driven or _car.rolling
	var parked := _driving and not moving
	_driving = moving
	if _lid.holder:
		# Gripping the panel takes over from the latch or automatic close.
		_stop_opening()
		_closing = false
	elif _driving and opened:
		_close()
	if _popping:
		_opening = minf(1., _opening + dt / OPEN_TIME)
		_lid.set_angle(_lid.high * smoothstep(0., 1., _opening))
		if _opening == 1.:
			_stop_opening()
	if _closing:
		_closing = not _lid.swing_shut(3.6)
	_update_lid(parked)


func stow(index: int) -> void:
	var box: AABB = _boxes[index].gift.box
	var p := CARPET + Vector3(((index % 3) - 1) * LINE, -box.position.y, -DEPTH if index >= 3 else 0.)
	_boxes[index].pack(global_transform.translated_local(p), _shown, ready_to_take, _live)


func _close() -> void:
	_stop_opening()
	_closing = true
	opened = false


func check_distance(eye: Vector3) -> void:
	if not opened or _lid.holder:
		return
	var p := to_local(eye) - LATCH
	if Vector2(p.x,p.z).length_squared() > 2.25 or p.z < -.6:
		_close()
