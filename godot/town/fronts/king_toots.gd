# The display on Walnut Street is the actual instrument window. Its single
# pane sits inside the wall between the blue deck and the gilded surround.
extends RefCounted

const Batch := preload("res://town/exteriors/batch.gd")
const COPPER := Color("be522b")
const CORAL := Color("f28a77")
const BORDER := Color("703136")
const INK := Color("281939")
const GOLD := Color("ffcb4f")
const BLUE := Color("208695")
const MADE := {"COPPER": "", "BORDER": "wood"}   # copper is only its colour


func build(wall: Batch, trim: Batch, lights: Node, w: float, h: float,
		cuts: Array[Rect2], door: float) -> void:
	for pane in cuts:
		var p := pane.get_center()
		lights.clear(wall.frame, p.x, p.y, pane.size.x, pane.size.y, -.035)
		_surround(wall, trim, p, pane.size)
	cuts.append(Rect2(door-.9, 0, 1.8, 2.3))
	wall.pierced(0, 1.445, .006, w, 2.89, COPPER, cuts)
	wall.pierced(0, .093, .02, w, .186, BORDER, cuts)
	for s in [-1, 1]:
		wall.box(Vector3(door+s*.986,1.15,.035), Vector3(.172,2.30,.184), BORDER)
		trim.box(Vector3(door+s*.963,1.15,.134), Vector3(.082,2.30,.021), Color("db7547"))
	wall.box(Vector3(door,2.398,.035), Vector3(2.144,.196,.184), BORDER)
	trim.panel(door,2.375,.134,1.99,.082,Color("db7547"))
	var mid := (h+2.89)*.5
	wall.box(Vector3(0,mid,.024), Vector3(w,h-2.89,.208), CORAL)
	wall.box(Vector3(0,h+.057,.052), Vector3(w,.114,.31), BORDER)
	wall.box(Vector3(0,2.904,.099), Vector3(w,.099,.214), BORDER)
	trim.panel(0,2.949,.21,w,.024,Color("ffc184"))
	_mask(wall, trim, Vector3(-3.09,mid,.137))
	var base := wall.frame
	wall.frame = base * Transform3D(Basis.from_scale(Vector3(1,1.27,1)), Vector3(.83,mid,.144))
	wall.lettering("KING TOOT'S", Vector3(0,.229,0), 5.79, .497, INK)
	wall.lettering("MUSIC STORE", Vector3(0,-.267,0), 5.68, .398, INK)
	wall.frame = base


func _surround(wall: Batch, trim: Batch, p: Vector2, size: Vector2) -> void:
	for i in 4:
		var length := size.x if i%2 == 0 else size.y
		var height := size.y if i%2 == 0 else size.x
		var base := wall.frame
		var pose := base * Transform3D(Basis(Vector3.BACK,i*PI/2),Vector3(p.x,p.y,0))
		wall.frame = pose
		trim.frame = pose
		var y := height/2+.102
		wall.box(Vector3(0,y,.05), Vector3(length+(.408 if i%2 == 0 else 0.),.204,.168), BORDER)
		trim.panel(0,y,.14,length,.144,GOLD)
		# Square meander, joined where the steps meet.
		var n := roundi(length/.196)
		var step := length/n
		for j in n:
			var x := -length/2 + (j+.5)*step
			trim.panel(x-.089*step,y+.042,.145,.65*step,.024,BORDER)
			trim.panel(x-.352*step,y-.011,.145,.124*step,.082,BORDER)
			trim.panel(x+.179*step,y-.013,.145,.124*step,.086,BORDER)
			trim.panel(x+.39*step,y-.046,.145,.636*step,.024,BORDER)
			trim.panel(x-.091*step,y-.029,.145,.12*step,.062,BORDER)
		trim.panel(length*.5+.102,y,.145,.135,.135,GOLD)
		trim.panel(length*.5+.102,y,.148,.072,.072,BORDER)
		wall.frame = base
		trim.frame = base


# Striped headdress, brow band and gold funerary mask on the fascia.
func _mask(wall: Batch, trim: Batch, at: Vector3) -> void:
	var base := wall.frame
	wall.frame = base.translated_local(at)
	trim.frame = wall.frame
	for i in 24:
		var a := Vector3.UP.rotated(Vector3.BACK,i*TAU/24)
		var b := Vector3.UP.rotated(Vector3.BACK,(i+1)*TAU/24)
		wall.face(Vector3.ZERO,a*.662,b*.662,INK)
		wall.face(Vector3.BACK*.006,a*.614+Vector3.BACK*.006,b*.614+Vector3.BACK*.006,
				BLUE if i%2 else GOLD)
	for s in [-1,1]:
		for j in 7:
			var x: float = (.31+j*.049)*s
			wall.panel(x,-.27,.02,.05,.72-absf(j-2)*.056,BLUE if j%2 else GOLD)
		trim.panel(s*.267,-.094,.031,.103,.184,GOLD)
	wall.panel(0,.263,.035,.737,.109,GOLD)
	wall.panel(0,.029,.033,.558,.381,GOLD)
	wall.face(Vector3(-.279,-.16,.033),Vector3(-.143,-.43,.033),Vector3(.143,-.43,.033),
			GOLD,Vector3(.279,-.16,.033))
	wall.panel(0,-.515,.024,.153,.217,GOLD)
	for s in [-1,1]:
		trim.panel(.136*s,.107,.038,.183,.03,INK)
		trim.panel(.136*s,.036,.038,.116,.04,INK)
		trim.panel(.203*s,.055,.039,.067,.024,INK)
	trim.panel(0,-.1,.038,.052,.156,Color("c37528"))
	trim.panel(0,-.246,.038,.153,.035,BORDER)
	trim.panel(0,.342,.042,.095,.171,INK)
	trim.panel(0,.411,.044,.143,.113,Color("d44637"))
	for i in 3:
		trim.panel(0,-.456-i*.066,.034,.148,.023,INK)
	wall.frame = base
	trim.frame = base
