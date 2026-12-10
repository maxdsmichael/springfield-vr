# Behaviour "floor_drain": recessed cast-iron garage or utility floor drain grate.
#
# Registers in `Water.DRAINS` so cellular `WaterSheet` floor runoff (including muddy car-wash water
# streaming off Marge's station wagon) slopes gently toward this grate, swirls across the slots, and
# drains away down the sump pipe. Sleeps completely while dry.
extends Node3D

var app: Node
var prop: Node3D
var capture_radius := 0.24       # grate mouth + bevel apron radius where water actively swirls into the sump
var slope_radius := 6.8          # full garage slab drainage basin sloping gently toward the grate
var drained_litres := 0.0
var mud_drained := 0.0
var draining_rate := 0.0
var last_liquid_colour := Water.COLOUR

var _sump_film: MeshInstance3D
var _film_mat: StandardMaterial3D
var _slab_mat: ShaderMaterial
var _idle_cool := 0.0


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	add_to_group(Water.DRAINS)

	_apply_poured_concrete_floor()

	# Subtle liquid sheen down inside the dark sump beneath the iron bars while water is draining:
	_sump_film = MeshInstance3D.new()
	_sump_film.name = "drain sump water"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.088
	disc.bottom_radius = 0.088
	disc.height = 0.002
	disc.radial_segments = 12
	_sump_film.mesh = disc
	_film_mat = StandardMaterial3D.new()
	_film_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_film_mat.albedo_color = Water.COLOUR.darkened(0.35)
	_sump_film.material_override = _film_mat
	_sump_film.position = Vector3(0.0, 0.0022, 0.0)
	_sump_film.visible = false
	_sump_film.set_meta("no_ink", true)
	prop.add_child(_sump_film)
	set_physics_process(false)


func drain_world() -> Vector3:
	if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null:
		var c := (prop as MeshInstance3D).mesh.get_aabb().get_center()
		return prop.to_global(Vector3(c.x, 0.0, c.z))
	return prop.global_position if prop != null else global_position


func _apply_poured_concrete_floor() -> void:
	var room: Node3D = get_meta("room") if has_meta("room") else (prop.get_parent() as Node3D if prop != null else null)
	if room == null or not ResourceLoader.exists("res://shaders/concrete_slab.gdshader"):
		return
	var floor_mi := room.find_child("floor", false, false) as MeshInstance3D
	if floor_mi == null or floor_mi.mesh == null:
		return
	var sh: Shader = load("res://shaders/concrete_slab.gdshader")
	if sh == null:
		return
	var fbox := floor_mi.mesh.get_aabb()
	var d_loc := floor_mi.to_local(drain_world())
	_slab_mat = ShaderMaterial.new()
	_slab_mat.shader = sh
	_slab_mat.set_shader_parameter("room_size", Vector2(maxf(fbox.size.x, 1.0), maxf(fbox.size.z, 1.0)))
	_slab_mat.set_shader_parameter("joint_xy", Vector2(fbox.size.x * 0.5, fbox.size.z * 0.5))
	_slab_mat.set_shader_parameter("drain_xy", Vector2(d_loc.x, -d_loc.z))
	_slab_mat.set_shader_parameter("tint", Color.WHITE)
	for s in floor_mi.mesh.get_surface_count():
		floor_mi.set_surface_override_material(s, _slab_mat)
	if app != null and "house" in app and app.house != null and app.house.has_method("_refresh_room_light"):
		app.house._refresh_room_light(room)


func accept_runoff(litres: float, colour: Color, dt: float) -> void:
	if litres <= 0.0:
		return
	drained_litres += litres
	# Track muddy brown dirt content mixed into the runoff (clean Water.COLOUR has b > r; mud has r > b):
	var mud_factor := clampf((colour.r - colour.b * 0.52) * 2.2, 0.0, 1.0)
	mud_drained += litres * mud_factor
	last_liquid_colour = last_liquid_colour.lerp(colour, 0.35)
	draining_rate = litres / maxf(dt, 0.01)
	if _sump_film != null:
		_sump_film.visible = true
		_film_mat.albedo_color = last_liquid_colour.darkened(0.28)
	_idle_cool = 0.45
	set_physics_process(true)


func _physics_process(dt: float) -> void:
	_idle_cool -= dt
	if _idle_cool <= 0.0:
		draining_rate = 0.0
		if _sump_film != null:
			_sump_film.visible = false
		set_physics_process(false)


func tidy() -> void:
	drained_litres = 0.0
	mud_drained = 0.0
	draining_rate = 0.0
	last_liquid_colour = Water.COLOUR
	if _sump_film != null:
		_sump_film.visible = false
	set_physics_process(false)
