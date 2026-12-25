extends RefCounted
## A mittened snowman covers a stop if this machine has no local costume
## from the character creator. Its mitten offers the same handoff.

const Solids := preload("res://town/exteriors/solids.gd")
const Wrap := preload("res://town/christmas/parcels/wrapping.gd")


static func build(tint: Color, paint: Material) -> Node3D:
	var b := Solids.new()
	var snow := Color("ecfaff")
	b.ball(Vector3(0,.32,0),Vector3(.36,.38,.36),snow,16,10)
	b.ball(Vector3(0,.78,0),Vector3(.29,.32,.29),snow,16,10)
	b.ball(Vector3(0,1.2,0),Vector3.ONE*.23,snow,16,10)
	b.hoop(Vector3(0,1.006,0),Vector3.UP,.205,.052,tint,20,8)
	b.box(Vector3(.105,.879,.267), Vector3(.103,.261,.04), tint)
	for s: int in [-1,1]:
		b.ball(Vector3(s*.072,1.236,.214), Vector3.ONE*.025,Wrap.PLUM)
		var hand := Vector3(s*.28,.89 if s < 0 else 1.025,.426 if s < 0 else .098)
		if s > 0:
			hand.x = .49
		b.strut(Vector3(s*.18,.76,0),hand,.035,Color("693c40"))
		b.ball(hand, Vector3(.078,.067,.118),tint)
		b.ball(hand + Vector3(-s*.063,.026,-.032),Vector3.ONE*.042,tint)
	for x in range(-2,3):
		b.ball(Vector3(.035*x,1.104+.007*x*x,.212),Vector3.ONE*.013,Wrap.PLUM)
	b.turn(Vector3(0,1.174,.20),Vector3(0,.2,1),[Color("fb8637"),Vector2(.037,0),Vector2(0,.14)],10)
	b.turn(Vector3(0,1.345,0),Vector3.UP,[tint, Vector2(.194,0),Vector2(.164,.117),Vector2(.012,.221)],16)
	b.hoop(Vector3(0,1.345,0),Vector3.UP,.189,.034,Wrap.CREAM,20,8)
	b.ball(Vector3(0,1.57,0),Vector3.ONE*.056,Wrap.CREAM)
	var guest := Node3D.new()
	var mesh := b.mesh_with(paint)
	for title in ["Near","Street","Far"]:
		var level := MeshInstance3D.new()
		level.name = title
		level.mesh = mesh
		guest.add_child(level)
	return guest
