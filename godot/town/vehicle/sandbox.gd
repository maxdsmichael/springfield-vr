# Standalone practice lot. Drive into the narrow bay to test blocked exits.
extends Node3D

const Car := preload("res://town/vehicle/car.gd")
var player := Player.new()
var grabber := HandGrabber.new()
var car := Car.new()


func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	get_viewport().use_xr = xr != null and xr.is_initialized()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, 34, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("a9deef")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("dedbf2")
	sky.environment.ambient_light_energy = .68
	add_child(sky)
	_block(Vector3(0,-.1,0), Vector3(48,.2,34), "575666")
	for side: int in [-1, 1]:
		_block(Vector3(0,.5,side*16.9), Vector3(48,1,.2), "c89871")
		_block(Vector3(side*23.9,.5,0), Vector3(.2,1,34), "c89871")
		_block(Vector3(10,.66,side*1.39), Vector3(6,1.32,.24), "df8953")
		_block(Vector3(-9,.53,side*8), Vector3(3,1.06,3), "849781")
	_block(Vector3(13,.66,0), Vector3(.24,1.32,3), "df8953")
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/ink.gdshader")
	player.build(ink, grabber)
	add_child(player)
	player.grabber = grabber
	grabber.hands = player.hands
	add_child(grabber)
	add_child(car)
	car.setup(self, Vector3.ZERO)
	player.spawn(Vector3(0,0,-1.72), PI)


func _block(at: Vector3, size: Vector3, colour: String) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(colour)
	box.material = mat
	visual.mesh = box
	body.add_child(visual)
	var solid := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	solid.shape = shape
	body.add_child(solid)
	add_child(body)
