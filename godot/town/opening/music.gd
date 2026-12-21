extends RefCounted
## Rehearsal furniture inside the school's west wing. The spec owns the
## partitions, doors, risers and windows. The shot and the playable room
## share the same frame, looking south from the north wall.
const ROOM := Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(-134.66, -.34, -10))
const Batch := preload("res://town/exteriors/batch.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Band := preload("res://town/opening/band.gd")
const Winds := preload("res://town/opening/winds.gd")
const PLUM := Color("693e64")
const ORANGE := Color("ed923b")
const OAK := Color("be7742")
const BASE := Color("963f37")
const TILE := Color("475aaa")
const INK := Color("292138")
const METAL := Color("63677b")
const PAPER := Color("fff2cd")
const RED := Color("bd253d")
const NAVY := Color("233779")
const BRASS := Color("f4bc54")
const AQUA := Color("8de1da")
const KEY := Color("983e80")

var _s: Batch
var _d: Batch


func build(shell: Batch, detail: Batch, parent: Node, paint: Material) -> void:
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
	_hall()
	_decor()
	_risers()
	# The players' things are one mesh of their own. It drops out down the
	# street, long before the walls around it do.
	var band := Batch.new()
	band.frame = ROOM
	Band.new().seat(band)
	band.bake(parent, "School band", paint, 48)
	# Late in the day the sun comes in low and lays its shadow across the floor.
	(parent.get_node("School band") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	shell.frame = saved
	detail.frame = saved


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
		for side: float in [-1,1]:
			_s.box(Vector3(mid.x + side * 1.397, mid.y, .018), Vector3(.072,2,.082), PLUM)
			_s.box(Vector3(mid.x, mid.y + side * .965, .02), Vector3(2.72,.068,.086), PLUM)
			_s.box(Vector3(mid.x + side*.680,mid.y+.19,-.019),Vector3(1.331,.049,.065),PLUM)
		_s.box(Vector3(mid.x,mid.y,-.019),Vector3(.054,1.86,.065),PLUM)
		_s.box(Vector3(mid.x, 1.234, .077), Vector3(2.98,.08,.202), OAK)


func _floor() -> void:
	_s.box(Vector3(0, 3.955, -5.44), Vector3(8.64, .07, 10.84), Color("ffe0a2"))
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
	_notice(-.74, 1.79, .029, .907, 1.12, Color("b6d09c"), 2)
	_poster(.53,2.22,Color("ece2a8"),"SPRING","CONCERT")
	_d.panel(.64,1.24,.022,.986,.72,INK)
	_d.panel(.64,1.24,.027,.964,.698,Color("cf89a0"))
	_d.lettering("BAND TRYOUTS",Vector3(.64,1.469,.032),.797,.098,INK)
	for i in 4:
		_d.panel(.64,1.35-.084*i,.033,.79,.009,KEY)
		_d.panel(.492,1.38-.084*i,.034,.008,.067,KEY)
	_d.lettering("FRIDAY",Vector3(.64,.981,.033),.369,.071,PLUM)
	_zone(Vector3(-2.70, 0, -1.40), PI)
	_notice(.518, 1.49, .02, .67, 1.42, Color("efbc86"), 3)
	_poster(-.633,2.04,PAPER,"AFTER SCHOOL","JAZZ CLUB")
	_zone()


func _poster(x: float, y: float, paper: Color, title: String, event: String) -> void:
	_d.panel(x,y,.017,.80,.986,INK)
	_d.panel(x,y,.023,.774,.96,paper)
	_d.lettering(title,Vector3(x,y+.333,.029),.681,.107,PLUM)
	_d.lettering(event,Vector3(x,y-.3,.029),.686,.136,INK)
	# Printed bands curve around a pair of notes.
	for i in 4:
		var r := .315-i*.038
		var tint: Color = [RED,ORANGE,BRASS,AQUA][i]
		for j in 14:
			var a := Vector2.LEFT.rotated(PI*(j+1)/14.)
			var b := Vector2.LEFT.rotated(PI*j/14.)
			_d.face(Vector3(x+a.x*r,y-.106-a.y*r,.03), Vector3(x+b.x*r,y-.106-b.y*r,.03),
				Vector3(x+b.x*(r-.039),y-.106-b.y*(r-.039),.03),tint,
				Vector3(x+a.x*(r-.039),y-.106-a.y*(r-.039),.03))
	_note(x-.069,y-.07,.052,.219,INK)
	_note(x+.043,y-.045,.052,.205,KEY)


func _decor() -> void:
	# A pair of framed instruments and the pinboard behind the back row.
	_zone(Vector3(-.18, 0, -10.86))
	_s.box(Vector3(2.526, 2.35, .069), Vector3(3.62, 1.91, .138), Color("981f27"))
	_s.panel(2.526, 2.35, .151, 3.37, 1.67, Color("783224"))
	_notice(1.38, 1.97, .172, .51, .57, PAPER, 0)
	_notice(1.62, 2.77, .172, .38, .46, Color("f6cc85"), 1)
	_notice(2.29, 2.15, .172, .67, .9, Color("d69860"), 2)
	_notice(2.72, 2.79, .172, .54, .35, PAPER, 3)
	_notice(3.21, 2.24, .172, .35, .53, PAPER, 4)
	_notice(3.79, 2.66, .172, .53, .79, Color("c7ded4"), 5)
	_notice(3.8, 1.77, .172, .49, .24, Color("ffdb90"), 1)
	for i in 2:
		var x := -.943 + .99*i
		_s.box(Vector3(x, 2.87, .052), Vector3(.87, 1.15, .104), PLUM)
		_s.panel(x, 2.87, .114, .733, 1.01, INK)
		_note(x, 2.84, .136, .74, BRASS if i else PAPER)
	_s.panel(-2.26, 2.66, .044, .94, 1.36, PAPER)
	for i in 3:
		_d.lettering(["A","B","C"][i], Vector3(-2.566,3.0-i*.34,.057), .129, .149, INK)
		_d.panel(-2.129, 3.0-i*.34, .059, .44-i*.084, .21, [AQUA,RED,BRASS][i])
	_zone(Vector3(-4.32, 0, -5.26), PI/2)
	for i in 4:
		var x := (i-1.5)*.677
		_s.box(Vector3(x, .734, .655), Vector3(.659, 1.24, .03), RED)
		_d.box(Vector3(x+.216, .85, .701), Vector3(.035, .27, .062), BRASS)
	_notice(.298, 1.017, .684, .266, .315, PAPER, 0)
	_zone(Vector3(-4.32, 0, -5.73), PI/2)
	_s.box(Vector3(-.184, 2.662, .079), Vector3(3.78, 1.56, .158), OAK)
	_s.panel(-.184, 2.662, .167, 3.649, 1.443, Color("f0d197"))
	for y: float in [2.332, 3.005]:
		for i in 5:
			_s.panel(-.184, y+(i-2)*.105, .183, 3.486, .019, INK)
		for i in 4:
			_d.panel(-1.21+i*.887, y, .19, .024, .445, INK)
	_clef(-1.698, 2.98, .213, .78)
	_note(-1.674, 2.30, .211, .497, INK)
	# A metronome takes the place of a figurative ornament.
	Band.metronome().stamp(_d, Transform3D(Basis(Vector3.UP,.22),Vector3(.92,1.43,.36)))
	_zone()


func _notice(x: float, y: float, z: float, w: float, h: float, color: Color, style: int) -> void:
	_d.panel(x, y, z, w+.028, h+.028, INK)
	_d.panel(x, y, z+.008, w, h, color)
	var n := clampi(int(h/.099), 2, 8)
	for i in n:
		var length := w * (.47 + .113 * ((i+style)%4))
		var line := y + h * (.31 - .69*i/n)
		_d.panel(x-.386*w+length/2, line, z+.015, length, h*.036, BASE if i == 0 else INK)
	_d.box(Vector3(x,y+h*.436,z+.024), Vector3(.046,.042,.031), NAVY)


func _note(x: float, y: float, z: float, size: float, color: Color) -> void:
	_d.box(Vector3(x+.097*size,y,z), Vector3(.067*size,.768*size,.025), color)
	# The head leans like a printed one and bulges a little towards the room.
	var head := Solids.new()
	head.sweep(PackedVector3Array([Vector3.ZERO,Vector3.BACK]), [color,Vector2(1,-.04*size),Vector2(1,.02*size),
			Vector2(.7,.04*size),Vector2(0,.045*size)], 14, Vector2(.185,.125)*size, Vector3(.95,.32,0))
	head.stamp(_d, Transform3D(Basis.IDENTITY,Vector3(x,y-.326*size,z)))
	_beam(Vector3(x+.118*size,y+.373*size,z),Vector3(x+.316*size,y+.249*size,z),.064*size,color)


func _clef(x: float, y: float, z: float, size: float) -> void:
	var path := [Vector2(-.12,-.45),Vector2(-.104,-.535),Vector2(.03,-.527),Vector2(.079,-.423),
			Vector2(-.066,.34),Vector2(-.034,.483),Vector2(.027,.542),Vector2(.082,.436),
			Vector2(.064,.303),Vector2(-.195,-.056),Vector2(-.175,-.219),Vector2(-.06,-.31),
			Vector2(.098,-.276),Vector2(.167,-.137),Vector2(.13,-.008),Vector2(.03,.042),
			Vector2(-.075,-.026),Vector2(-.049,-.135)]
	for i in range(1,path.size()):
		var a: Vector2 = path[i-1]
		var b: Vector2 = path[i]
		_beam(Vector3(x+a.x*size,y+a.y*size,z),Vector3(x+b.x*size,y+b.y*size,z),.047,INK)


func _beam(a: Vector3, b: Vector3, diameter: float, color: Color) -> void:
	var axis := (b-a).normalized()
	var right := axis.cross(Vector3.BACK if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
	var saved := _d.frame
	_d.frame = saved * Transform3D(Basis(right,axis,right.cross(axis)),(a+b)*.5)
	_d.box(Vector3.ZERO,Vector3(diameter,a.distance_to(b),diameter),color)
	_d.frame = saved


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
