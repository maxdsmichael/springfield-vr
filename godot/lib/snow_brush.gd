extends Node
## A snow brush with an ice scraper at the other end of its handle. One lies in each family car, on
## the back seat. It is an ordinary loose thing: the Grabber gives it to a hand, and it rides in the
## car with everything else that lies there (lib/interact/cargo.gd).
##
## Draw the bristles over the car and they push the lying snow off, a stripe at a time
## (lib/car_snow.gd). Draw the blade over glass and it takes the ice and the hoar frost, which no
## wiper moves. It does nothing by itself: a patch is cleared where the tool is, and nowhere else.
##
## It makes no sound yet. There is no recording of a brush on a car or of a scraper on glass
## (docs/sound-audit.md).

const Trim := preload("res://lib/car_trim.gd")

# Where the bristles end, and the edge of the blade: points in the tool's own frame. The handle
# lies along z, the bristles hang down from one end of it, and the blade is at the other end.
const BRISTLES := [Vector3(0, -.062, .11), Vector3(0, -.062, .19), Vector3(0, -.062, .27)]
const BLADE := [Vector3(-.035, 0, -.335), Vector3(.035, 0, -.335)]
const BRUSH_REACH := .055    # m round each of those points
const BLADE_REACH := .045
const NEAR := Vector3(1.7, 2.3, 3.3)   # m from a car's middle: further out the tool cannot touch it
# Glass in a door. It stands too upright for the sheet on the car, so the blade works on it by the
# stroke: this share of the pane's ice for each metre that the blade is drawn over it.
const DOOR_GLASS := AABB(Vector3(.70, .86, -.80), Vector3(.30, .48, 2.5))
const BY_THE_METRE := 1.2

var tool: Carried
var _house: Node
var _cars: Array = []        # behaviours/marges_car.gd: each family car that has weather on it
var _blade_was := Vector3.INF
var _buzzed := 0.0


## Makes the tool and lays it on the back seat of `one` (behaviours/marges_car.gd).
func fit(one: Node) -> void:
	name = "Snow brush"
	_house = one.app.house
	var trim := Trim.new()
	trim.bar(Vector3(0, 0, -.03), Vector3(.024, .024, .52), Color("#2B2F3A"))        # the handle
	trim.bar(Vector3(0, -.006, .19), Vector3(.05, .014, .21), Color("#B5332E"))      # the back of the brush
	trim.bar(Vector3(0, -.036, .19), Vector3(.042, .05, .20), Color("#E4E6EA"))      # its bristles
	trim.bar(Vector3(0, 0, -.30), Vector3(.10, .007, .075), Color("#7DB3D6"))        # the blade
	var house := one.app.house as Node3D
	var looks := trim.finish(house, "snow brush", "plastic")
	# Across the back seat on the passenger's side, bristles to the seat back.
	var back := .82 if one.sedan else .96
	looks.global_transform = one.prop.global_transform * Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, PI / 2.0), Vector3(.41, .615, back))
	tool = Carried.make(looks, house, {"material": "plastic", "mass": .32})
	tool.taken.connect(_taken)
	tool.released.connect(_let_go)
	set_physics_process(false)


func _taken(_hand: XRController3D) -> void:
	if _cars.is_empty():
		# It clears either family car. They are looked up once, when a hand first takes it.
		for behaviour: Node in _house.behaviours:
			if "shell" in behaviour and behaviour.shell:
				_cars.append(behaviour)
	_blade_was = Vector3.INF
	set_physics_process(true)


func _let_go(_hand: XRController3D) -> void:
	set_physics_process(tool.holder != null)      # passed to the other hand, it still works


# Only while a hand has it.
func _physics_process(dt: float) -> void:
	_buzzed = maxf(0.0, _buzzed - dt)
	var here := tool.body.global_transform
	var worked := 0.0
	for one: Node in _cars:
		var shell: RefCounted = one.shell
		if shell == null or shell.look == null:
			continue
		var at: Transform3D = one.prop.global_transform.affine_inverse() * here
		var off := at.origin - Vector3(0, .9, 0)
		if absf(off.x) > NEAR.x or absf(off.y) > NEAR.y or absf(off.z) > NEAR.z:
			continue
		for point: Vector3 in BRISTLES:
			worked += shell.look.clear_at(at * point, BRUSH_REACH) * 400.0
		var edge := Vector3.ZERO
		for point: Vector3 in BLADE:
			edge += at * point * .5
			if shell.look.clear_at(at * point, BLADE_REACH, true) > 0.0 or shell.look.scraped_share(shell.part_of(at * point)) > 0.0:
				worked += .1
		# The blade on the glass of a door.
		var side := Vector3(absf(edge.x), edge.y, edge.z)
		if DOOR_GLASS.has_point(side) and _blade_was != Vector3.INF:
			if shell.scrape_door(edge, BY_THE_METRE * edge.distance_to(_blade_was)):
				worked += .3
		_blade_was = edge
	if worked > 0.0 and _buzzed == 0.0 and tool.holder:
		# The hand feels the snow that the brush pushes, and the blade bite.
		Hands.buzz(tool.holder, clampf(.15 + worked, .15, .6), .04, 90.0)
		_buzzed = .06
