# The shop's wall hangers carry acoustic and electric guitars and banjos.
# Local origin is the bottom strap button, with the strings facing +Z.
extends RefCounted

const Solids := preload("res://town/exteriors/solids.gd")
const INK := Color("302338")
const MAPLE := Color("f3b565")
const NUT := Color("fff2c1")
const STEEL := Color("b7bac6")
const ROSE := Color("673733")
const RED := Color("d52d36")
const BLUE := Color("3257a0")
# The dark wood is an ebony fingerboard and rosewood sides.
const MADE := {MAPLE: "maple", ROSE: "mahogany", INK: "mahogany", RED: "enamel", BLUE: "enamel",
		STEEL: "chrome", NUT: "ivory"}
# An electric body has black lacquered sides, black pickups and plastic knobs.
const MADE_ELECTRIC := {RED: "enamel", BLUE: "enamel", ROSE: "mahogany", INK: "plastic", NUT: "plastic",
		STEEL: "chrome"}
const MADE_BANJO := {ROSE: "mahogany", STEEL: "chrome", NUT: "paper"}
# The pick guard and the ring round the sound hole. The hole itself has no grain.
const MADE_GUARD := {ROSE: "plastic"}


static func acoustic() -> Solids:
	return _make(MAPLE)


static func cherry() -> Solids:
	return _make(RED)


static func cobalt() -> Solids:
	return _make(BLUE)


static func banjo() -> Solids:
	return _make(NUT)


static func _make(tint: Color) -> Solids:
	var b := Solids.new()
	var electric := tint in [RED, BLUE]
	b.made = MADE_ELECTRIC if electric else (MADE_BANJO if tint == NUT else MADE)
	if tint == NUT:
		b.turn(Vector3(0,.16,0),Vector3.BACK, [ROSE,Vector2(0,-.09),Vector2(.158,-.09),
				STEEL,Vector2(.158,0),INK,Vector2(.146,0),NUT,Vector2(0,0)], 28)
		for i in 16:
			var at := Vector3(0,.16,0) + Vector3.UP.rotated(Vector3.BACK,TAU*i/16)*.153
			b.rod(at-Vector3.BACK*.075,at+Vector3.BACK*.007,.007,STEEL,5)
	else:
		var half := PackedVector2Array([Vector2(.053,.006),Vector2(.123,.023),Vector2(.168,.064),
				Vector2(.187,.115),Vector2(.185,.174),Vector2(.168,.212),Vector2(.138,.257),
				Vector2(.128,.291),Vector2(.136,.327),Vector2(.149,.361),Vector2(.145,.406),
				Vector2(.119,.451),Vector2(.086,.474),Vector2(.033,.482)])
		if electric:
			half = PackedVector2Array([Vector2(.047,.004),Vector2(.11,.014),Vector2(.143,.045),
					Vector2(.159,.093),Vector2(.152,.147),Vector2(.12,.22),Vector2(.117,.282),
					Vector2(.143,.37),Vector2(.12,.409),Vector2(.102,.373),Vector2(.08,.343),
					Vector2(.049,.346),Vector2(.029,.384)])
		var outline := half.duplicate()
		for i in range(half.size()-1,-1,-1):
			var v := half[i]
			if electric and i in [7,8,9]:
				v.y += .072
			outline.append(Vector2(-v.x,v.y))
		var depth := .052 if electric else .096
		b.raise(outline,Vector2(.12,.29),[ROSE, Vector2(1,-depth),Vector2(0,-depth),
				INK,Vector2(0,-.006),NUT,Vector2(.025,0),tint,Vector2(1,0)])
	if electric:
		b.ball(Vector3(.048,.228,.002),Vector3(.054,.098,.004),NUT)
		for y in [.191,.239,.291]:
			b.box(Vector3(0,y,.007),Vector3(.081,.02,.011),INK)
			b.panel(0,y,.014,.066,.007,STEEL)
		for i in 3:
			b.ball(Vector3(.072,.089+.031*i,.012),Vector3.ONE*.012,NUT,7,3)
	elif tint == MAPLE:
		b.made = MADE_GUARD
		b.turn(Vector3(0,.304,.001),Vector3.BACK,[ROSE,Vector2(.066,0),
				Vector2(.06,.001),NUT,Vector2(.055,.001),INK,Vector2(0,.001)],24)
		b.ball(Vector3(.081,.255,.003),Vector3(.024,.061,.003),ROSE)
	b.made = MADE
	b.box(Vector3(0,.139,.009),Vector3(.116,.028,.018),ROSE)
	b.box(Vector3(0,.144,.02),Vector3(.063,.009,.007),NUT)
	var start := .31 if tint != MAPLE else .37
	b.box(Vector3(0,(start+.888)*.5,-.015),Vector3(.057,.888-start,.051),ROSE)
	b.panel(0,(start+.888)*.5,.012,.053,.888-start,INK)
	b.box(Vector3(0,.944,-.009),Vector3(.074,.144,.042),tint if electric else ROSE)
	b.box(Vector3(0,.867,.015),Vector3(.058,.01,.008),NUT)
	for i in range(1,20):
		var y := .867 - .723*(1.0-pow(2.0,-i/12.0))
		if y < start:
			break
		b.panel(0,y,.014,.052,.0024,STEEL)
		if i in [3,5,7,9,12,15]:
			b.panel(0,y+.016,.015,.008,.008,NUT)
	for i in 6:
		var side := -1 if i < 3 else 1
		var y := .986-.039*(i%3)
		b.box(Vector3(side*.041,y,0),Vector3(.043,.011,.01),STEEL)
		b.box(Vector3(side*.061,y,0),Vector3(.012,.022,.012),NUT)
		var x := (i-2.5)*.008
		b.panel(x,.51,.023,.0015,.732,STEEL)
		b.strut(Vector3(x,.875,.023), Vector3(.024*side,y,.016),.0009,STEEL,4)
	return b
