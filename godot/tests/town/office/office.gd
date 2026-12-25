extends SceneTree
## Build the executive trim alone. The room owns all the contacts checked below.

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("OFFICE FAIL ", label)


func _run() -> void:
	# Load after the project autoloads used by the plant finish starting.
	var office: Node3D = load("res://town/office/office.gd").new()
	root.add_child(office)
	office.setup(root, [{"id":"plant"}])
	_check(office.get_child_count() == 0, "the hall gets no office trim")
	office.setup(root, [{"id":"plant-office", "rect":Rect2(-98,47,12,10), "floor":1.75}])
	_check(office.position.is_equal_approx(Vector3(-98,1.75,57)), "the office follows a relocated plant")
	var joinery: MeshInstance3D = office.get_node("Joinery")
	_check(office.get_child_count() == 1 and joinery.mesh.get_surface_count() == 1,
			"the whole installation shares one static surface, including the nine screens")
	var faces := joinery.mesh.get_faces()
	_check(faces.size() > 0 and faces.size() < 3*101406, "stay below the previous room's triangle count")
	var clearances := {
		"floor path to the visitor side of the desk": AABB(Vector3(5.4,.045,-7.04),Vector3(1.2,2.12,7.04)),
		"loose folder": AABB(Vector3(6.34,.84,-7.9),Vector3(.34,.31,.26)),
		"coffee mug": AABB(Vector3(4.995,.84,-8.155),Vector3(.21,.3,.21)),
		"records drawers": AABB(Vector3(.69,.08,-6.665),Vector3(.57,1.23,2.49))
	}
	var hits := {}
	var crowns := Vector3.ZERO
	for i in range(0,faces.size(),3):
		var bounds := AABB(faces[i],Vector3.ZERO).expand(faces[i+1]).expand(faces[i+2])
		for zone: String in clearances:
			if bounds.intersects(clearances[zone]):
				hits[zone] = true
		for k in 3:
			var p := faces[i+k]
			if p.z < -8.45 and p.z > -9.45 and absf(p.x-6) < .7 and p.y < 2.5:
				var part := 0 if p.x < 5.72 else (2 if p.x > 6.28 else 1)
				crowns[part] = maxf(crowns[part],p.y)
	for zone: String in clearances:
		_check(not hits.has(zone),zone+" stays clear")
	_check(crowns.y > 1.9 and minf(crowns.x,crowns.z) > crowns.y+.08, "both wings rise above the chair back")
	print("OFFICE ",_checks," checks, ",_failures," failures, ",faces.size()/3," triangles")
	office.free()
	quit(int(_failures != 0))
