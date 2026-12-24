# What lies loose in a car while it drives. The physics would let it fly out at the back. So from the moment the car
# sets off until it stands still again, each thing keeps its place in the car and comes along. One that you let go in
# there meanwhile sinks to what is under it, lies down flat and rides on too. A car that stands has no cargo: then all
# of it are ordinary loose things again, at rest.
extends Node

const SINKS := 2.0          # m/s at most: it looks dropped, and no cup breaks
const GRAVITY := 9.8
const DEEP := 1.5           # metres: nothing falls further in a car
const MANY := 256           # shapes, not things: one bowl has 14
const STILL := .05          # m/s: slower than this it lies there, it is only not asleep yet
const TOUCHES := .004       # metres: this near above a thing it lies on it
const LEVEL := .9           # the cosine: on a steeper slope it does not stay
const OUT := .004           # metres at a time out of what it touches,
const ASIDE := .02          # and down a slope
const BROAD := .95          # metres from the middle line: further out a thing stands beside the car, not on it

var boxes: Array[AABB] = []          # where there is room for things, in the body's own frame
var riders: Array[Carried] = []
var _car: Node3D
var _places: Array[Place] = []       # of the riders
var _passed: Array[PhysicsBody3D] = []     # no wall to the car now: the riders, what sits on them, what is in your hands
var _with_held: Array[Carried] = []        # lay in or on what a hand took, and go with that until the car stands
var _all := PhysicsShapeQueryParameters3D.new()
var _under := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()


# Where a rider is, in the body's own frame.
class Place:
	var from: Transform3D
	var to: Transform3D
	var deep := 0.0         # metres from there to there, for the corner that goes furthest,
	var sunk := 0.0         # so far,
	var fast := 0.0         # and how fast
	var on: Node            # what it comes to lie on,
	var cue := ""           # and how that sounds
	var loose := false      # no frozen thing before, and none when the car stands: take away the crate and it falls


func setup(car: Node3D, room: Array[AABB]) -> void:
	_car = car
	boxes = room
	for body: CollisionObject3D in car.bodies:
		body.set_meta(&"cargo", self)
	var whole := BoxShape3D.new()
	whole.size = car.size
	_all.shape = whole
	_all.collision_mask = Layers.ITEMS | Layers.FURNITURE
	_under.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS


# The car is about to set off. All that lies in it stays as it is, things on things too. What lies on top of the car stays
# behind, and falls.
func gather() -> void:
	var held: Array[Carried] = []
	var falling: Array[int] = []
	_all.transform = _car.global_transform.translated_local(_car.center)
	for found in _car.get_world_3d().direct_space_state.intersect_shape(_all, MANY):
		var thing := Holdable.of(found.collider) as Carried
		if thing == null or thing.body in _passed:
			continue
		if thing.holder:
			held.append(thing)
		elif thing.seat == null:
			var lies := thing.lies_still()
			var falls := not lies and thing.body.linear_velocity.length() > STILL
			if not _take_in(thing):
				if lies and absf(_middle(thing).x) < BROAD:
					thing.knock_free()
			elif falls:
				falling.append(riders.size() - 1)
		let_pass(thing)
	for thing in held:                       # the apple in the bowl in your hand
		var at: Transform3D = _car.prop.global_transform.affine_inverse() * thing.body.global_transform
		_goes_along(thing, at, thing, at)
	for i in falling:
		if riders[i].seat == null:
			_find_floor(riders[i], _places[i])


func _middle(thing: Carried) -> Vector3:
	return _car.prop.to_local(thing.body.global_transform * thing.box.get_center())


# It is no wall to the car, and nothing that the car looks for.
func let_pass(thing: Carried) -> void:
	if thing.body in _passed:
		return
	_passed.append(thing.body)
	_car.ignore(thing.body.get_rid(), true)
	for rider in thing.riders:   # a barbecue has its lid on
		if is_instance_valid(rider) and rider.seat == thing:
			let_pass(rider)


func _has_room(thing: Carried) -> bool:
	var middle := _middle(thing)
	return boxes.any(func(box: AABB) -> bool: return box.has_point(middle))


# Let go in here, it sinks to what is under it and rides along from then on, if this is a place for things.
func keep(thing: Carried) -> bool:
	if not thing in riders:
		if not _take_in(thing):
			return false
		_find_floor(thing, _places[-1])
	return true


# It came in from outside and has met the car. It rides from the end of this step on: now the physics is at work.
func catches(thing: Carried) -> bool:
	if not _car.rolling or not _has_room(thing):
		return false
	_car.keep.call_deferred(thing)
	return true


func _take_in(thing: Carried) -> bool:
	if thing.holder or not _has_room(thing):
		return false
	let_pass(thing)
	var place := Place.new()
	place.from = _car.prop.global_transform.affine_inverse() * thing.body.global_transform
	place.to = place.from
	place.loose = not thing.body.freeze
	thing.body.freeze = true
	thing.body.linear_velocity = Vector3.ZERO
	thing.body.angular_velocity = Vector3.ZERO
	riders.append(thing)
	_places.append(place)
	_car.draw_with(thing)
	return true


# Flat on the side that is nearest to down, on what a cast finds under it. A cast does not see what it begins in: pressed
# into a cushion it would sink through the seat. So first it goes out of what it touches, and on the slope of a seat's back
# it goes aside until it lies on something.
func _find_floor(thing: Carried, place: Place) -> void:
	var turned := place.from.basis.orthonormalized()
	var up := turned.y
	for side: Vector3 in [turned.x, turned.z]:
		if absf(side.y) > absf(up.y):
			up = side
	var flat := Basis(Quaternion(up * signf(up.y), Vector3.UP)) * place.from.basis
	place.to = Transform3D(flat, place.from * thing.box.get_center() - flat * thing.box.get_center())
	var space := _car.get_world_3d().direct_space_state
	_under.motion = _car.prop.global_basis.y * -DEEP
	var met := {}
	var down := 0.0
	for i in 12:
		_ask_under(thing, place.to)
		met = space.get_rest_info(_under)
		var step := OUT
		if met.is_empty():
			down = space.cast_motion(_under)[0] * DEEP
			_ask_under(thing, place.to.translated(Vector3.DOWN * (down + TOUCHES)))
			met = space.get_rest_info(_under)
			step = ASIDE
			if met.is_empty():
				break
		var away: Vector3 = _car.prop.global_basis.inverse() * met.normal
		if step == ASIDE:
			if away.y > LEVEL:
				break
			away.y = 0
		place.to.origin += away.normalized() * step
	place.to.origin.y -= down
	for corner: Vector3 in [thing.box.position, thing.box.end]:
		place.deep = maxf(place.deep, (place.from * corner).distance_to(place.to * corner))
	if met:
		place.on = instance_from_id(met.collider_id)
		place.cue = Matter.contact_cue(Matter.surface(place.on, met.shape), Matter.surface(thing.body))


# A hand has `held`. What lies in it or on it goes with it, and what lies on that. `at`: where it was in the car.
func _goes_along(held: Carried, at: Transform3D, on: Carried, on_at: Transform3D) -> void:
	for i in riders.size():
		if not is_instance_valid(riders[i]) or riders[i].holder or riders[i].seat:
			continue
		var thing := riders[i]
		var lies := _places[i].to * thing.box
		var under := lies.get_center()
		under.y = lies.position.y - TOUCHES
		if on.box.has_point(on_at.affine_inverse() * under):
			thing.sit_on(held, false)
			thing.move_seat(at.affine_inverse() * _places[i].to)
			_with_held.append(thing)
			_goes_along(held, at, thing, _places[i].to)


# By its own shape. A bowl has many: its box will do.
func _ask_under(thing: Carried, at: Transform3D) -> void:
	var solids := thing.body.find_children("", "CollisionShape3D", false, false)
	if solids.size() == 1:
		_under.shape = solids[0].shape
		_under.transform = _car.prop.global_transform * at * solids[0].transform
	else:
		_box.size = thing.box.size
		_under.shape = _box
		_under.transform = _car.prop.global_transform * at * Transform3D(Basis(), thing.box.get_center())
	var own: Array[RID] = [thing.body.get_rid()]
	for rider in thing.riders:
		if is_instance_valid(rider):
			own.append(rider.body.get_rid())
	_under.exclude = own


# Each step while there is cargo, when the car stands where it goes.
func go(dt: float) -> void:
	var stands: Transform3D = _car.prop.global_transform
	for i in range(riders.size() - 1, -1, -1):
		if not is_instance_valid(riders[i]) or riders[i].holder or riders[i].seat or riders[i].broken:
			if is_instance_valid(riders[i]) and riders[i].holder:
				_goes_along(riders[i], _places[i].to, riders[i], _places[i].to)
			riders.remove_at(i)
			_places.remove_at(i)
			continue
		var thing := riders[i]
		var place := _places[i]
		if not thing.body.freeze:            # struck loose. In here it stays where it is
			thing.body.freeze = true
		if place.sunk < place.deep:
			place.fast = minf(place.fast + GRAVITY * dt, SINKS)
			place.sunk = minf(place.sunk + place.fast * dt, place.deep)
			if place.sunk == place.deep:
				_lands(thing, place)
			else:
				thing.body.global_transform = stands * place.from.interpolate_with(place.to, place.sunk / place.deep)
				continue
		var at := stands * place.to
		if thing.body.global_transform != at:    # put there again it would wake, when the car stands and lets it out
			thing.body.global_transform = at


func _lands(thing: Carried, place: Place) -> void:
	var voice := Sounds.play(place.cue if place.cue else "land_" + thing.kind.sound, thing.body.global_position, -10.0)
	if voice:
		voice.reparent(thing.body)           # it goes on with the car
	var on := Holdable.of(place.on) as Carried if is_instance_valid(place.on) else null
	if on and on.holder:                     # in the bowl in your other hand
		thing.sit_on(on, false)
		_with_held.append(thing)


# The car stands. What has not landed yet falls the rest of the way by itself. All else sleeps where it is, and nothing
# jumps.
func let_out() -> void:
	for i in riders.size():
		if not is_instance_valid(riders[i]):
			continue
		var thing := riders[i]
		_car.draw_with(thing, false)
		if thing.holder or thing.seat:
			continue
		if thing.body.global_position.distance_to(_car.prop.global_transform * _places[i].to.origin) > DEEP:
			continue                         # Tidy has put it back already
		if _places[i].sunk < _places[i].deep:
			thing.knock_free()
		elif _places[i].loose:
			thing.body.freeze = false
			thing.body.sleeping = true
	for thing: Variant in _with_held:
		if is_instance_valid(thing) and thing.seat:
			var in_hand: bool = thing.seat.holder != null
			_car.draw_with(thing, false)
			thing.body.global_transform = thing.seat.body.global_transform * thing._on_seat     # the hand may have moved since
			thing.knock_free()
			thing.body.sleeping = not in_hand
	riders.clear()
	_places.clear()
	_with_held.clear()
	for body: Variant in _passed:            # a glass may have broken in here
		if is_instance_valid(body):
			_car.ignore(body.get_rid(), false)
	_passed.clear()
