extends RefCounted
## The room's answer to the landing in the last house shot: the sofa, the picture over it, the floor
## lamp and the remote on the arm. Everything comes from the clock, so a seek gives the same frame.
const LAND := 71.72
const RUSH := 69.42      # the last of them hurries by under the picture, and its wind takes one corner
const HOP := .048        # cues.gd's own bounce at the landing. Here the cushions throw them instead
# Rod, board, soother, instrument, groceries: how wide each presses, how deep it stays, how hard it lands.
const LOADS := [[.12,.022,1.5],[.14,.030,1.9],[.135,.022,1.5],[.165,.030,1.9],[.215,.036,2.3]]

var _couch: Node
var _lamp: Node
var _picture: Carried
var _remote: Carried
var _posed := false


func setup(house: Node) -> void:
	var room: Node = house.get_node("tv-room")
	_couch = room.get_node("couch").get_meta("behaviour")
	_lamp = room.get_node("floor lamp").get_meta("behaviour")
	_picture = room.get_node("sailboat picture").get_meta("carried")
	_remote = room.get_node("tv remote").get_meta("carried")


# A damped spring, `age` after it was let go at `from` moving at `speed`, on its way to `rest`.
static func _spring(age: float, from: float, speed: float, rest: float, rate: float, damp: float) -> float:
	var off := from - rest
	return rest + exp(-damp*age)*(off*cos(rate*age) + (speed+damp*off)/rate*sin(rate*age))


func pose(on: bool, t: float, group: Array[Node3D]) -> void:
	if not on and not _posed:
		return
	_posed = on
	var age := t - LAND
	var down := on and age > 0
	var couch: MeshInstance3D = _couch.couch
	# The frame of the sofa takes the weight too: down, out at the sides, and back.
	var squash := _spring(age,0.,1.5,.006,31.,13.) if down else 0.
	couch.scale = Vector3(1.+squash*.6, 1.-squash, 1.+squash*.35)
	for i in LOADS.size():
		var load_: Array = LOADS[i]
		var depth := _spring(age,0.,load_[2],load_[1],33.,13.) if down else 0.
		var at := group[i].global_position if on else Vector3.ZERO
		_couch.dent(i, couch.to_local(at), load_[0], depth)
		if down:
			group[i].position.y -= depth + squash*.26 + HOP*maxf(0.,sin(PI*clampf(age/.20,0,1)))
	if not on:
		couch.lod_bias = 1.0   # dent() asks for every corner of the sofa; the house needs that no longer
	# Crooked from the rush past, and the thump beneath it knocks it level again.
	var tilt := 0.
	if on and t > RUSH:
		tilt = _spring(t-RUSH,0.,0.,.075,9.,3.2) if not down else _spring(age,.075,-1.2,0.,24.,13.)
	_turn(_picture, tilt)
	_lamp.tip_shade(Vector3(-.5,0,1).normalized()*_spring(age,0.,2.4,0.,24.,5.) if down else Vector3.ZERO)
	if _remote.lies_still():
		var look := _remote.looks
		look.global_transform = _remote.body.global_transform
		if down:
			var flight := clampf(age/.19,0.,1.)
			look.global_position.y += .17*flight*(1.-flight)
			look.rotate_object_local(Vector3.RIGHT,.35*sin(PI*flight))


# About its nail, at the top of the drawing. Leave it be while the player has it off the wall.
func _turn(item: Carried, tilt: float) -> void:
	if not item.lies_still():
		return
	var home := item.body.global_transform
	var nail := home*(item.box.get_center() + Vector3.UP*item.box.size.y*.47)
	item.looks.global_transform = Transform3D(Basis(Vector3.RIGHT,tilt),nail)*Transform3D(Basis.IDENTITY,-nail)*home
