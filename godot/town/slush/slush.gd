# PC shop only. Frame matches Grocer._dispenser: +Z faces the customer.
extends Node3D

const Batch := preload("res://town/exteriors/batch.gd")
const Valve := preload("res://town/slush/valve.gd")
const FOIL := Color("f9fff7")
const INK := Color("272039")


func setup(app: Node, lots: Array) -> void:
	var index: int = app.index.kwik
	var site: Dictionary = lots[index]
	var rect: Rect2 = site.rect
	var origin := Vector3(rect.position.x, site.floor, rect.end.y)
	transform = Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT),
			origin + Vector3(11.686, .9, -3.57))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .64
	var metal := Batch.new()
	for i in 2:
		var x := -.215 + .43*i
		var tint := Color("d02945") if i else Color("803aab")
		var valve := Valve.new()
		valve.name = "Cherry" if i else "Grape"
		valve.position.x = x
		add_child(valve)
		valve.setup(app.grid, index, paint, tint)
		metal.box(Vector3(x,.218,.121),Vector3(.058,.084,.047),FOIL)
		metal.box(Vector3(x,.259,.126),Vector3(.098,.039,.058),FOIL)
		metal.box(Vector3(x,.215,.146),Vector3(.033,.038,.01),tint)
		metal.box(Vector3(x,.174,Valve.SPOUT.z),Vector3(.034,.016,.034),INK)
	metal.box(Vector3(0,.184,.005),Vector3(.28,.089,.021),INK)
	metal.lettering("PUSH CUP",Vector3(0,.184,.022),.245,.048,FOIL)
	metal.bake(self,"Dispensers",paint,56)
