extends RefCounted
## Rehearsal furniture inside the school's west wing. The spec owns the
## partitions, doors, risers and windows. The shot and the playable room
## share the same frame, looking south from the north wall.
const ROOM := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(-134.66, -.34, -10))
const Batch := preload("res://town/exteriors/batch.gd")
const Band := preload("res://town/opening/band.gd")
const Winds := preload("res://town/opening/winds.gd")
const PLUM := Color("693e64")
const ORANGE := Color("ed923b")
const OAK := Color("be7742")
const BASE := Color("963f37")
const TILE := Color("475aaa")
const METAL := Color("63677b")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const BRASS := Color("f4bc54")

var _s: Batch
var _d: Batch
var _prints: SurfaceTool


func build(shell: Batch, detail: Batch, parent: Node3D, paint: Material) -> void:
	_s = shell
	_d = detail
	var saved := shell.frame
	# Orange acoustic lining stops at the school window reveals and
	# at the pair of working doors to the central locker hallway.
	_zone(Vector3(0, 0, -10.86))
	_panels(8.64)
	_zone(Vector3(0, 0, -.02), PI)
	_panels(8.64)
	_zone(Vector3(4.32, 0, -5.44), -PI/2)
	_panels(10.84, [Rect2(-3.41,1.32,2.72,1.86), Rect2(-.29,1.32,2.72,1.86)])
	_zone(Vector3(-4.32, 0, -5.44), PI/2)
	_panels(10.84, [Rect2(-4.04,0,2.1,2.5)])
	_zone()
	_floor()
	_prints = SurfaceTool.new()
	_prints.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prints.set_material(preload("res://town/opening/music_prints.tres"))
	_hall()
	_decor()
	_risers()
	# The players' things are one mesh of their own. It drops out down the
	# street, long before the walls around it do.
	var band := Batch.new()
	band.frame = ROOM
	var players := Band.new()
	players.seat(band)
	band.bake(parent, "School band", paint, 48)
	# Late in the day the sun comes in low and lays its shadow across the floor.
	(parent.get_node("School band") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var walls := _prints.commit()
	_pages(players.scores)
	var paper := MeshInstance3D.new()
	paper.name = "Music room prints"
	paper.set_meta("posters", walls)
	paper.mesh = _prints.commit()
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.set_meta(&"no_ink", true)
	parent.add_child(paper)
	shell.frame = saved
	detail.frame = saved


func _pages(scores: Array) -> void:
	for i in scores.size():
		_d.frame = ROOM * scores[i][0]
		_sheet(Vector3.ZERO, scores[i][1], Rect2(1440+304*(i%2),1816,288,216))


func _zone(origin := Vector3.ZERO, yaw := 0.0) -> void:
	_s.frame = ROOM * Transform3D(Basis(Vector3.UP, yaw), origin)
	_d.frame = _s.frame


func _panels(width: float, holes: Array[Rect2] = []) -> void:
	_s.pierced(0, 1.98, 0, width, 3.96, ORANGE, holes)
	_s.pierced(0, .108, .018, width, .216, BASE, holes)
	for i in range(1,16):
		var x := (float(i) / 16 - .5) * width
		_d.pierced(x, 2.065, .006, .024, 3.69, Color("b46436"), holes)
	for cut in holes:
		if cut.position.y <= 0:
			continue
		var mid := cut.get_center()
		# The casing laps the lining and the reveal. Butt each rail
		# against its post instead of crossing it at the same depth.
		var half := cut.size*.5 - Vector2(.02,.024)
		var rail := half.x - .027
		for side: float in [-1,1]:
			_s.box(Vector3(mid.x+side*(half.x+.044),mid.y,.01), Vector3(.088,2,.098), PLUM)
			_s.box(Vector3(mid.x,mid.y+side*(half.y+.044),.012), Vector3(half.x*2,.088,.102), PLUM)
			_s.box(Vector3(mid.x+side*(rail*.5+.027),mid.y+.19,-.019), Vector3(rail,.049,.065), PLUM)
		_s.box(Vector3(mid.x,mid.y,-.019),Vector3(.054,half.y*2,.065),PLUM)
		_s.box(Vector3(mid.x, 1.234, .077), Vector3(2.98,.08,.202), OAK)


func _floor() -> void:
	_s.box(Vector3(0, 3.955, -5.44), Vector3(8.67, .07, 10.87), Color("ffe0a2"))
	_s.frame = ROOM * Transform3D(Basis(Vector3.RIGHT,-PI/2), Vector3.ZERO)
	_s.panel(0, 5.44, .004, 8.64, 10.84, NAVY)
	for i in 12:
		for j in 15:
			var tint := TILE.lightened(.041 * ((i+j)%2))
			_s.panel((i-5.5)*.72, .04+(j+.5)*.72, .012, .703, .703, tint)
	_zone()
	for x: float in [-3.1, 0, 3.1]:
		for z: float in [-5.39, -8.99]:
			_s.box(Vector3(x, 3.857, z), Vector3(.53, .126, 2.54), METAL)
			_s.box(Vector3(x, 3.773, z), Vector3(.447, .042, 2.39), PAPER)


func _hall() -> void:
	# Sign faces the lockers. Notes and concert announcements face each
	# other, just as they appear on the walk from the podium to the exit.
	_zone(Vector3(-4.51, 0, -2.45), -PI/2)
	_d.lettering("MUSIC",Vector3(0,2.864,.012),1.22,.218,PAPER)
	_zone()
	for z: float in [-1.46, -3.44]:
		_s.box(Vector3(-2.77, .085, z), Vector3(3.098, .17, .155), BASE)
	for z: float in [-1.88, -3.02]:
		_s.box(Vector3(-2.74, 3.053, z), Vector3(2.77, .094, .44), Color("ffda80"))
	_zone(Vector3(-2.70, 0, -3.50))
	_sheet(Vector3(-.74, 1.79, .0015), Vector2(.935, 1.148), Rect2(1680, 16, 352, 444))
	_sheet(Vector3(.53, 2.22, .0015), Vector2(.80, .986), Rect2(848, 16, 800, 986))
	_sheet(Vector3(.64, 1.24, .0015), Vector2(.986, .72), Rect2(16, 1030, 986, 720))
	_zone(Vector3(-2.70, 0, -1.40), PI)
	_sheet(Vector3(.518, 1.49, .0015), Vector2(.698, 1.448), Rect2(1680, 496, 272, 500))
	_sheet(Vector3(-.633, 2.04, .0015), Vector2(.80, .986), Rect2(16, 16, 800, 986))
	_zone()


# One face per sheet. The paper, type and ink share a depth even when viewed
# along the wall. The crops are in the 2048 by 2048 viewBox of music_prints.svg.
func _sheet(at: Vector3, size: Vector2, crop: Rect2, tint := Color.WHITE) -> void:
	_prints.set_color(tint)
	_prints.set_normal(_d.frame.basis.z)
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
			Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		var offset := size * (corner - Vector2(.5, .5))
		_prints.set_uv((crop.position + corner * crop.size) / 2048.)
		_prints.add_vertex(_d.frame * (at + Vector3(offset.x, -offset.y, 0)))


func _decor() -> void:
	# A pair of framed instruments and the pinboard behind the back row.
	_zone(Vector3(-.18, 0, -10.86))
	_s.box(Vector3(2.526, 2.35, .069), Vector3(3.62, 1.91, .138), Color("981f27"))
	_s.panel(2.526, 2.35, .151, 3.37, 1.67, Color("783224"))
	_notice(1.38, 1.97, .151, .51, .57, PAPER, 0)
	_notice(1.62, 2.77, .151, .38, .46, Color("f6cc85"), 1)
	_notice(2.29, 2.15, .151, .67, .9, Color("d69860"), 2)
	_notice(2.72, 2.84, .151, .54, .35, PAPER, 3)
	_notice(3.21, 2.24, .151, .35, .53, PAPER, 4)
	_notice(3.79, 2.66, .151, .53, .79, Color("c7ded4"), 5)
	_notice(3.8, 1.77, .151, .49, .24, Color("ffdb90"), 1)
	for i in 2:
		var x := -.943 + .99*i
		_s.box(Vector3(x, 2.87, .052), Vector3(.87, 1.15, .104), PLUM)
		_sheet(Vector3(x, 2.87, .106), Vector2(.733, 1.01), Rect2(1440 + i*286, 1460, 248, 340))
	_sheet(Vector3(-2.26, 2.66, .0075), Vector2(.94, 1.36), Rect2(1040, 1460, 380, 550))
	_zone(Vector3(-4.32, 0, -5.26), PI/2)
	for i in 4:
		var x := (i-1.5)*.677
		_s.box(Vector3(x, .734, .655), Vector3(.659, 1.24, .03), RED)
		_d.box(Vector3(x+.216, .85, .701), Vector3(.035, .27, .062), BRASS)
	_notice(.298, 1.017, .670, .266, .315, PAPER, 0)
	_zone(Vector3(-4.32, 0, -5.73), PI/2)
	_s.box(Vector3(-.184, 2.662, .079), Vector3(3.78, 1.56, .158), OAK)
	_sheet(Vector3(-.184, 2.662, .160), Vector2(3.649, 1.443), Rect2(1040, 1040, 992, 390))
	# A metronome takes the place of a figurative ornament.
	Band.metronome().stamp(_d, Transform3D(Basis(Vector3.UP,.22),Vector3(.92,1.43,.36)))
	_zone()


func _notice(x: float, y: float, z: float, w: float, h: float, color: Color, style: int) -> void:
	_sheet(Vector3(x, y, z+.0015), Vector2(w+.028, h+.028), Rect2(16 + 242*(style%4), 1780, 215, 240), color)
	# Only the pushpin stands proud of a note on the bulletin board.
	_d.box(Vector3(x, y+h*.39, z+.009), Vector3(.031, .028, .015), NAVY)


func _risers() -> void:
	# A clear aisle splits both sets of risers. The spec has the solid steps.
	for side: float in [-1, 1]:
		for row in 3:
			_s.box(Vector3(side*2.105,.098+row*.218,-6.40-row*1.67),Vector3(2.96,.038,1.659),Color("9a4773"))


# The hall shot uses the same instrument as the first chair, but larger.
func solo(parent: Node3D, paint: Material) -> void:
	var sax := Batch.new()
	Winds.saxophone().stamp(sax, Transform3D(Basis.from_scale(Vector3.ONE*1.45),Vector3(0,-.016,.03)))
	sax.bake(parent,"Solo",paint,0)
