# "Doors: all open" in the settings panel. Every door in a doorway swings open to its stop, or shut
# again. Cupboard doors, lids, mirror cabinets and the fridge are plain hinges, not doors, so they are
# never touched. Closet doors are doors, but they belong to a prop, not to a doorway, so they are left
# alone too.
#
# Which doors count: every door hung in an opening of a room's wall (the back door too), and a door
# that belongs to a prop but stands across an opening between two rooms, so that just beyond one of its
# faces is that opening: the door at the head of the basement stairs. Just beyond a closet door is the
# closet, inside the room. The front door doesn't count (Door.entrance): it is the way in, and you ring
# the bell on the porch and open it yourself, so the setting leaves it as it is, open or shut.
#
# How it behaves:
# - A door swings at an even speed, so it looks like someone opened it. Shutting, it clicks home.
# - A door in a hand is left alone, and one taken while it swings stops there.
# - A door that would swing into you stops short of you, so it never shoves you or shuts you in.
# - A locked door is unlocked first, then opened. Shutting all doors leaves them unlocked.
# - What rooms are drawn follows by itself: lib/room_view.gd looks at each door's angle every frame.
class_name Doorways
extends Node

const SPEED := 2.0          # radians a second: a door takes about a second to swing all the way
const BEYOND := 0.12        # metres out from a prop's door where the opening it stands across must be
const TALL := 2.1           # metres: every opening counts as at least this tall, from its bottom up
const ROOM := 0.06          # metres kept between a swinging door and your body, beyond its own width
const SHUT := 0.01          # radians: nearer shut than this counts as shut

var doors: Array[Door] = []   # the doors in doorways
var you: XRToolsPlayerBody    # the walking body doors keep clear of (Player.body), or null
var _moving := {}             # door -> the angle it is swinging to


# Finds the doors in doorways, once the house is built.
func find(house: House) -> void:
	doors.clear()
	var openings: Array[AABB] = []
	for p: Dictionary in house.view.portals:
		openings.append(p.box)
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Door and not h.entrance and (hung_in_wall(h) or openings.any(func(o: AABB) -> bool: return stands_across(h, o))):
			doors.append(h)


# A door hung in an opening of a room's wall, not one that belongs to a prop (a closet's, the basement's).
static func hung_in_wall(door: Door) -> bool:
	return House.extras(door.part.get_parent()).get("kind", "") != "prop"


# Whether a door stands across this opening between two rooms: just beyond one of its faces is the
# opening. lib/sound_walls.gd uses it too, so the basement door muffles the basement.
static func stands_across(door: Door, opening: AABB) -> bool:
	opening.size.y = maxf(opening.size.y, TALL)   # the hole over a flight of stairs is a thin box in the floor
	var middle := door.body.global_transform * door._box.get_center()
	var out := door.body.global_basis[door._thin].normalized() * (door._box.size[door._thin] * 0.5 + BEYOND)
	return opening.has_point(middle + out) or opening.has_point(middle - out)


# Swing every doorway door open (true) or shut (false). `at_once` puts them there straight away (at
# launch, after tidying the room) instead of swinging them.
func set_all(open: bool, at_once := false) -> void:
	_moving.clear()
	for door in doors:
		if door.holder:   # in a hand: leave it be
			continue
		if open and door.lock:
			door.lock.turn_to(door.lock.low)
		var to := door.high if open else 0.0
		if at_once:
			if _gap(door, to) > 0.0:
				door.set_angle(to)
		elif absf(door.angle() - to) > SHUT:
			if open and absf(door.angle()) < SHUT:
				door.opened.emit()
			_moving[door] = to
	set_physics_process(not _moving.is_empty())


func _ready() -> void:
	set_physics_process(false)


func _physics_process(dt: float) -> void:
	for door: Door in _moving.keys():
		var to: float = _moving[door]
		var now := door.angle()
		var next := move_toward(now, to, SPEED * dt)
		var gap := _gap(door, next)
		if door.holder or (gap < 0.0 and gap < _gap(door, now)):   # taken, or coming into you: it stays where it is
			_moving.erase(door)
			continue
		door.set_angle(next)
		if absf(next - to) < 0.0001:
			_moving.erase(door)
			if to == 0.0:
				door.shut.emit()   # the click as it latches (Door plays it)
	if _moving.is_empty():
		set_physics_process(false)


# How far the door, open by `radians`, would be from your body, less the room it must keep: below 0, it
# is in your way. The door is a flat board from its hinge line out to its free edge; you are an upright
# post as wide as your body, from your feet up a metre at least. On another floor you are never in the way.
func _gap(door: Door, radians: float) -> float:
	if you == null:
		return INF
	var leaf := door.body.global_transform * door._box
	var feet := you.global_position.y
	if feet > leaf.end.y or feet + 1.0 < leaf.position.y:
		return INF
	var axis: Vector3 = door._axis
	var middle := door.body.global_transform * door._box.get_center()
	var out := _flat(middle - door._pivot, axis)        # from the hinge line to the middle of the board
	var along := (Basis(axis, radians - door.angle()) * out).normalized()
	var to_you := _flat(you.global_position - door._pivot, axis)
	var nearest := along * clampf(to_you.dot(along), 0.0, out.length() * 2.0)
	var thick: float = door._box.size[door._thin] * 0.5
	return to_you.distance_to(nearest) - (you.player_radius + thick + ROOM)


# A vector with its part along the hinge line taken away.
static func _flat(v: Vector3, axis: Vector3) -> Vector3:
	return v - axis * v.dot(axis)
