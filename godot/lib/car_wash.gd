# Each moving door keeps its own wash texture. The fixed skin has five independently finishable
# areas on the same texture, so the hose can cross a seam without a gap in the stroke.
extends Node

signal finished
const NOTES := [0, 2, 4, 5, 7, 9, 12, 14, 16]

const PAINT := preload("res://shaders/car_dirt.gdshader")
const GLASS_PAINT := preload("res://shaders/car_glass_dirt.gdshader")
const GRAIN := preload("res://shaders/road_grime.png")
const OneDraw := preload("res://lib/one_draw.gd")
const COLOURS := 16         # of one panel: car_dirt.gdshader has room for so many
const DENSITY := 34.0       # ~2.9 cm wash resolution across body panels and windows
const COLUMNS := 8
const UPLOAD_INTERVAL := 1.0 / 22.0
const COMPLETE_SHARE := 0.91
const WINDOW := "9cddea"    # the one colour of all glass in both car models
# The light model shows its colours paler than they are written. Under lacquer these two meet that half way.
const PALER := ["ff8fba", "453c4c"]
const PAINT_STEP := 0.04   # seconds of spray on one spot painted as one brush (see Stroke)
const STROKE := 1.2   # seconds for one pass out and back while washing
const BLADES := Vector4(-.144, .480, .090, .590)   # pivot X on each side, then heel and tip along the arm
const ARC := Vector2(.090, 1.745)                 # parked angle and travel, in the plane of the glass
const GLASS_DRY := 1.0 / 0.18   # after the wipers park, give the last rivulets time to drain
const FROST_STEP := 1.0 / 64.0
const WINTER_STEP := Vector2.ONE * FROST_STEP

class Coat:
	var mesh: MeshInstance3D
	var rest: Transform3D
	var lower: Vector3
	var cells: Vector3i
	var size: Vector2i                 # the mask's picture: slices side by side, COLUMNS to a row
	var bytes: PackedByteArray         # that picture's RG8 data, painted here and copied to the texture to upload
	var texture: ImageTexture
	var materials: Array[ShaderMaterial] = []
	var glass: Array[ShaderMaterial] = []   # those of them that are its windows
	var inside := {}                   # what the cabin's air has left on them: uniform name -> value (inside())
	var surface_mask: PackedByteArray
	var shell: PackedInt32Array        # every cell the paint shader can read, by flat_index, in order
	var surface_total := 0
	var cleaned_count := 0
	var completed := false
	var gleam := 0.0
	var dirty := false                 # changed since the last upload
	var washed := false                # changed since it was set up or reset
	var wet := 0.0
	var sections := 1
	var totals := PackedInt32Array()
	var scores := PackedInt32Array()
	var done := 0

	# Where cell (x, y, z) starts in `bytes`: two bytes a cell, R then G.
	func byte_at(x: int, y: int, z: int) -> int:
		return 2 * ((floori(float(y) / COLUMNS) * cells.z + z) * size.x + (y % COLUMNS) * cells.x + x)

	func flat_index(x: int, y: int, z: int) -> int:
		return (y * cells.z + z) * cells.x + x

# Spray not painted yet. A jet held on a spot lands within a cell of where it did the tick before, so
# those ticks are added up and painted as one brush every PAINT_STEP: the same grime comes off, and
# the mask is only uploaded 22 times a second anyway. A jet swept faster is painted every tick.
class Stroke:
	var coat: Coat
	var centre: Vector3                # in the coat's cells, the fan's shift included
	var flow: float
	var fwd_axis: Vector2
	var fwd_stretch: float
	var dt: float                      # seconds of spray held, not painted yet
	var tick: int                      # the physics tick it was last sprayed on

var _car: Node3D
var roams := false                 # a car of the town: where it stands decides what gets wet, and then all of it does. Set it before setup()
var _house: House        # knows the hour, for paint that mirrors the sky
var _day := -1.0
var _outside := false
var _open_air := -1.0    # and how much of the street its paint mirrors: see weather()
var _weather := Vector2.ZERO
var _wash_water := 0.0
var _swept := 0.0
var _windshield: Array[ShaderMaterial] = []
var _cold := .08          # how much of the snow that lands on the screen lies there, and does not melt (screen_cold())
var _measured := false    # the car's own weather says what lies on the screen (screen_film())
var _fall := 0.0
var _winter := Vector2.ZERO    # powder on the outside, water still draining off
var _winter_goal := Vector2.ZERO
var _timing := Vector4(STROKE, 2.0, GLASS_DRY, STROKE)
var _motor_tick := false
var _dose := 0.0
var _wash_age := GLASS_DRY
var _blade := 0.0
var _clean_sweep := 0.0
var _clean_strength := 0.0
var _previous_clean := 0.0
var _car_bounds := AABB()
var _coats := {}
var _bodies := {}
var _pending: Array[Coat] = []
var _until_upload := 0.0
var _masks_task := -1   # the WorkerThreadPool task building the coats' masks, until it is waited for
var _stroke: Stroke     # the spot being sprayed
var _rate := 0.0        # what the last brush painted stripped, as spray() answers
var panels_completed := 0
var total_panels := 0
var all_clean := false


func setup(car: MeshInstance3D, panels: Array, outside: bool) -> void:
	set_process(false)
	_car = car
	_outside = outside
	var jobs := []
	for mesh: MeshInstance3D in panels:
		if mesh == null or mesh.mesh == null or _coats.has(mesh):
			continue
		var coat := Coat.new()
		coat.mesh = mesh
		coat.rest = car.global_transform.affine_inverse() * mesh.global_transform
		coat.sections = 5 if mesh == car else 1
		total_panels += coat.sections
		var local_box: AABB = coat.rest * mesh.mesh.get_aabb()
		_car_bounds = local_box if _car_bounds.size == Vector3.ZERO else _car_bounds.merge(local_box)
		var bounds: AABB = local_box.grow(0.06)
		coat.lower = bounds.position
		coat.cells = Vector3i((bounds.size * DENSITY).ceil()) + Vector3i.ONE
		coat.size = Vector2i(coat.cells.x * COLUMNS, coat.cells.z * ceili(float(coat.cells.y) / COLUMNS))
		_fill(coat, Color(1.0, 0.0, 0.0, 1.0))
		coat.texture = ImageTexture.create_from_image(_picture(coat))
		jobs.append([coat, mesh.mesh.get_faces()])   # a mesh is read here, on the main thread
		_coats[mesh] = coat
		apply_panel_materials(mesh)
		_paint_drawing(mesh)
	if Settings.pc_detail:
		_send_wiper()
	# Finding the cells each panel covers is a lot of GDScript and needs nothing but the coats' own
	# arrays, so it runs on a worker thread beside the rest of the house's loading. Whatever reads or
	# paints a mask waits for it first (_masks_ready); nobody can reach the car before it is done.
	_masks_task = WorkerThreadPool.add_task(_build_masks.bind(jobs), false, "car wash masks")
	set_process(true)


static func _build_masks(jobs: Array) -> void:
	for job: Array in jobs:
		_build_surface_mask(job[0], job[1])


func _masks_ready() -> void:
	if _masks_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_masks_task)
		_masks_task = -1


func _exit_tree() -> void:
	_masks_ready()


func apply_panel_materials(mesh: MeshInstance3D) -> void:
	var coat: Coat = _coats.get(mesh)
	if coat == null or mesh.mesh == null:
		return
	if mesh == _car:
		_windshield.clear()
	coat.materials.clear()
	coat.glass.clear()
	for surface in mesh.mesh.get_surface_count():
		var current := mesh.get_active_material(surface)
		var is_glass := bool(mesh.get_meta("glass_surfaces", []).has(surface))
		if current is BaseMaterial3D and (current as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			is_glass = true
		var paint := _washable(coat, GLASS_PAINT if is_glass else PAINT)
		if is_glass and current is BaseMaterial3D:
			paint.set_shader_parameter("base_color", current.albedo_color)
		mesh.set_surface_override_material(surface, paint)


func _washable(coat: Coat, shader: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("grain", GRAIN)
	paint.set_shader_parameter("dirt", coat.texture)
	paint.set_shader_parameter("rest_pose", coat.rest)
	paint.set_shader_parameter("grid_origin", coat.lower)
	paint.set_shader_parameter("cells", Vector3(coat.cells))
	paint.set_shader_parameter("density", DENSITY)
	paint.set_shader_parameter("columns", float(COLUMNS))
	paint.set_shader_parameter("gleam", 0.0)
	paint.set_shader_parameter("bodywork", coat.sections > 1)
	paint.set_shader_parameter("outside", _outside)
	paint.set_shader_parameter("roams", roams)
	if shader == GLASS_PAINT or shader == Stuff.version(GLASS_PAINT):
		paint.render_priority = 1
		coat.glass.append(paint)
		for parameter: StringName in coat.inside:
			paint.set_shader_parameter(parameter, coat.inside[parameter])
		if coat.mesh == _car:
			_windshield.append(paint)
			paint.set_shader_parameter("blades", BLADES)
			paint.set_shader_parameter("arc", ARC)
			paint.set_shader_parameter("stroke_clock", _timing)
			paint.set_shader_parameter("winter", _winter.snapped(WINTER_STEP))
	coat.materials.append(paint)
	return paint


# A body drawn for the PC takes this one's place after the house is built (lib/pc_detail.gd). It wears the paints that the
# part had at first. Here each becomes lacquer, chrome, rubber or glass that can be dirty, wet and washed like the old skin.
func _paint_drawing(mesh: MeshInstance3D) -> void:
	if not Stuff.on() or not mesh.has_meta("paints"):
		return
	mesh.set_meta("paints", (mesh.get_meta("paints") as Array).map(func(plain: Material) -> Material:
		return _glossy(_coats[mesh], plain as BaseMaterial3D) if plain is BaseMaterial3D else plain))


func _glossy(coat: Coat, plain: BaseMaterial3D) -> ShaderMaterial:
	var glass := plain.albedo_color.to_html(false) == WINDOW
	var paint := _washable(coat, Stuff.version(GLASS_PAINT if glass else PAINT))
	paint.set_shader_parameter("base_color", Color(.64, .89, .96, .15))
	paint.set_shader_parameter("tint", Color.WHITE)
	if not glass:
		Stuff.give(paint)
		var shown := Color.WHITE if plain.vertex_color_use_as_albedo else plain.albedo_color
		if shown.to_html(false) in PALER:
			shown = shown.lerp(shown.linear_to_srgb(), .5)
		paint.set_shader_parameter("colour", shown)
	return paint


# The colours that only the drawing has are on one surface more. lib/pc_detail.gd calls this as soon as the drawn body is
# in place: in the town the wheels are cut out of it soon after, and they take the paints it has then.
func dress_drawing() -> void:
	if not Stuff.on():
		return
	for mesh: MeshInstance3D in _coats:
		var panes := []
		for i in mesh.mesh.get_surface_count():
			var plain := mesh.get_surface_override_material(i) as BaseMaterial3D
			if plain and plain.vertex_color_use_as_albedo:
				mesh.set_surface_override_material(i, _glossy(_coats[mesh], plain))
		_join(mesh)
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_surface_override_material(i) as ShaderMaterial
			if paint and paint.shader in [GLASS_PAINT, Stuff.version(GLASS_PAINT)]:
				panes.append(i)
		mesh.set_meta("glass_surfaces", panes)


# A drawn panel has a surface for each of its paints, up to fourteen, and each was a draw of its own, in the picture and again
# in every map of the sun's shadow. All but the glass is one now. The first paint stays, and knows the colours of the others.
func _join(mesh: MeshInstance3D) -> void:
	var skins := []
	var worn: Array[ShaderMaterial] = []
	var colours := PackedColorArray()
	for i in mesh.mesh.get_surface_count():
		var paint := mesh.get_surface_override_material(i) as ShaderMaterial
		if paint == null:
			return
		if paint.shader != Stuff.version(PAINT):
			worn.append(paint)
			continue
		if skins.is_empty():
			worn.push_front(paint)
		skins.append(i)
		colours.append(paint.get_shader_parameter("colour"))
	if skins.size() < 2 or skins.size() > COLOURS:
		return
	var was := mesh.mesh
	mesh.mesh = OneDraw.surfaces(was, skins, not (roams and mesh == _car))    # the town cuts the wheels out of it, and no copy stays
	for child in mesh.get_children():
		if child is MeshInstance3D and child.mesh == was:       # its outline
			child.mesh = mesh.mesh
	for i in worn.size():
		mesh.set_surface_override_material(i, worn[i])
	worn[0].set_shader_parameter("many", true)
	worn[0].set_shader_parameter("colours", colours)
	worn[0].set_shader_parameter("colour", Color.WHITE)
	var coat: Coat = _coats[mesh]
	coat.materials.assign(coat.materials.filter(func(paint: ShaderMaterial) -> bool: return paint in worn))


# The lacquer has to know how bright the sky is. A parked car rests, so the house tells it when the hour changes.
func _keep_glossy() -> void:
	if _house == null:
		var top: Node = _car
		while top and not top is House:
			top = top.get_parent()
		_house = top
		if _house == null:
			return
		_house.daylight_changed.connect(_keep_glossy.unbind(1))
	var hours := House.time_weights(_house.solar_hour)
	var day := hours.x + .45 * (1.0 - hours.x) * clampf(hours.y + hours.z, 0.0, 1.0)
	if not is_equal_approx(day, _day):
		_day = day
		for coat: Coat in _coats.values():
			for m in coat.materials:
				m.set_shader_parameter("daylight", day)


# A wheel that was cut out of the body, with its middle at `place` in the car's frame. It keeps the dirt it had: its
# paint is a copy of the body's that reads the same picture. The wheel turns under it, and the dirt turns with the tyre.
func share_paint(mesh: MeshInstance3D, place: Transform3D) -> void:
	var coat: Coat = _coats[_car]
	for i in mesh.get_surface_override_material_count():
		var paint := mesh.get_surface_override_material(i) as ShaderMaterial
		if paint in coat.materials:
			paint = paint.duplicate()
			paint.set_shader_parameter("rest_pose", coat.rest * place)
			mesh.set_surface_override_material(i, paint)
			coat.materials.append(paint)


static func _build_surface_mask(coat: Coat, faces: PackedVector3Array) -> void:
	var total_voxels := coat.cells.x * coat.cells.y * coat.cells.z
	coat.surface_mask.resize(total_voxels)
	coat.surface_mask.fill(0)
	coat.surface_total = 0
	# The shell is what spray() paints: every cell the paint shader can read, and no others. The shader
	# blends two slices, and four cells across each, round each point of a panel, so it reads cells up
	# to one away from the cell nearest a sample point (samples lie under a cell apart). Painting the
	# cells deep inside the car or out in the air showed nothing, and was most of the work.
	var near := PackedByteArray()   # 2: a cell nearest a sample point; 1: a cell round one
	near.resize(total_voxels)
	near.fill(0)
	var centres := PackedInt32Array()
	var at_edge := false            # a sample in the grid's outermost cells (bounds are grown, so never)
	var n := faces.size()
	var max_idx := coat.cells - Vector3i.ONE
	var i := 0
	while i + 2 < n:
		var a := (coat.rest * faces[i] - coat.lower) * DENSITY
		var b := (coat.rest * faces[i + 1] - coat.lower) * DENSITY
		var c := (coat.rest * faces[i + 2] - coat.lower) * DENSITY
		i += 3
		var lowest := a.min(b).min(c)
		var highest := a.max(b).max(c)
		at_edge = at_edge or lowest.x < 0.5 or lowest.y < 0.5 or lowest.z < 0.5 or highest.x > max_idx.x - 0.5 or highest.y > max_idx.y - 0.5 or highest.z > max_idx.z - 0.5
		# Subdivide large hood, roof and windshield triangles densely so every surface voxel is tracked:
		var max_edge := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		var needed := ceili(max_edge / 0.85)
		var divs := clampi(needed, 1, 28)
		for iu in range(divs + 1):
			var fu := float(iu) / float(divs)
			for iv in range(divs + 1 - iu):
				var fv := float(iv) / float(divs)
				var fw := maxf(0.0, 1.0 - fu - fv)
				var s := a * fw + b * fu + c * fv
				var p := Vector3i(s.round()).clamp(Vector3i.ZERO, max_idx)
				var idx := coat.flat_index(p.x, p.y, p.z)
				if near[idx] == 0:
					near[idx] = 2
					centres.append(idx)
		# The count above samples a big panel more thinly than a cell, which is fine for counting but
		# would leave holes in the shell: sample those panels again, finely, for the shell alone.
		if needed > divs:
			for iu in range(needed + 1):
				var fu := float(iu) / float(needed)
				for iv in range(needed + 1 - iu):
					var fv := float(iv) / float(needed)
					var s := a * maxf(0.0, 1.0 - fu - fv) + b * fu + c * fv
					var p := Vector3i(s.round()).clamp(Vector3i.ZERO, max_idx)
					var idx := coat.flat_index(p.x, p.y, p.z)
					if near[idx] == 0:
						near[idx] = 2
						centres.append(idx)
	_count_exterior(coat, centres)
	var shell := centres.duplicate()
	var round_one := PackedInt32Array()   # from a cell to the 26 round it, in flat_index steps
	for dy in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				round_one.append((dy * coat.cells.z + dz) * coat.cells.x + dx)
	for centre in centres:
		if at_edge:   # past the grid's edge a step would wrap round to its far side: step with care
			var p := Vector3i(centre % coat.cells.x, floori(float(centre) / (coat.cells.x * coat.cells.z)), floori(float(centre) / coat.cells.x) % coat.cells.z)
			for step in 27:
				var q := (p + Vector3i(step % 3, floori(step / 9.0), floori(step / 3.0) % 3) - Vector3i.ONE).clamp(Vector3i.ZERO, max_idx)
				var j := coat.flat_index(q.x, q.y, q.z)
				if near[j] == 0:
					near[j] = 1
					shell.append(j)
			continue
		for step in round_one:
			var j := centre + step
			if near[j] == 0:
				near[j] = 1
				shell.append(j)
	shell.sort()
	coat.shell = shell


# Mark the outermost samples seen from above, either side and either end. The underside, seats,
# backs of hubcaps and hidden parts of the door jambs must never be required to finish a wash.
static func _count_exterior(coat: Coat, centres: PackedInt32Array) -> void:
	var sx := coat.cells.x
	var sz := coat.cells.z
	var first := {}
	for index in centres:
		var p := Vector3i(index % sx, floori(float(index)/(sx*sz)), floori(float(index)/sx)%sz)
		var at := coat.lower + Vector3(p)/DENSITY
		if at.y < .215 or at.y > 1.415:
			continue
		var side := Vector3i(p.z,p.y,1 if at.x > 0 else 2)
		var end := Vector3i(p.x,p.y,3 if at.z > 0 else 4)
		var top := Vector3i(p.x,p.z,0)
		if absf(at.x) > .635 and (not first.has(side) or (index - int(first[side])) * signf(at.x) > 0):
			first[side] = index
		if absf(at.z) > 2.15 and (not first.has(end) or (index - int(first[end])) * signf(at.z) > 0):
			first[end] = index
		if at.y > .78 and (not first.has(top) or index > first[top]):
			first[top] = index
	coat.totals.resize(coat.sections)
	coat.scores.resize(coat.sections)
	for index: int in first.values():
		if coat.surface_mask[index] != 0:
			continue
		var cell := Vector3(index % sx, floori(float(index)/(sx*sz)), floori(float(index)/sx)%sz)
		var zone := _section(coat, coat.lower + cell/DENSITY)
		coat.surface_mask[index] = zone + 1
		coat.surface_total += 1
		coat.totals[zone] += 1


# The same cuts as car_finish.gdshaderinc, in metres with the doors shut.
static func _section(coat: Coat, at: Vector3) -> int:
	if coat.sections == 1:
		return 0
	if absf(at.x) > .765 and at.y < .86:
		return 3 if at.x < 0 else 4
	if at.z < -1.03:
		return 0
	return 2 if at.z > 1.40 else 1


# Projects an exterior wash hit on curved/sunken bodywork (such as the hood valley between raised fenders,
# roof, or windshield) out to the nearest lower rocker sill or bumper drip lip so muddy runoff cascades
# onto the garage floor instead of forming trapped puddles on the hood or leaking into the cabin!
func shed_point(world_point: Vector3, world_normal: Vector3) -> Vector3:
	if _car == null or _car_bounds.size == Vector3.ZERO:
		return world_point + Vector3(world_normal.x, 0.0, world_normal.z) * 0.08
	var lp := _car.to_local(world_point)
	var x0 := _car_bounds.position.x
	var x1 := _car_bounds.end.x
	var z0 := _car_bounds.position.z
	var z1 := _car_bounds.end.z
	var d_left := absf(lp.x - x0)
	var d_right := absf(x1 - lp.x)
	var d_front := absf(lp.z - z0)
	var d_rear := absf(z1 - lp.z)
	var drip := lp
	var min_d := minf(minf(d_left, d_right), minf(d_front, d_rear))
	if min_d == d_right:
		drip.x = x1 + 0.045
	elif min_d == d_left:
		drip.x = x0 - 0.045
	elif min_d == d_front:
		drip.z = z0 - 0.045
	else:
		drip.z = z1 + 0.045
	drip.y = clampf(minf(lp.y - 0.04, 0.24), 0.14, 0.26)
	return _car.to_global(drip)


func bind_body(body: CollisionObject3D, mesh: MeshInstance3D) -> void:
	if body == null or not _coats.has(mesh):
		return
	_bodies[body] = _coats[mesh]
	body.set_meta(&"car_wash", self)


func _grid_point(coat: Coat, world_point: Vector3) -> Vector3:
	return (coat.rest * coat.mesh.to_local(world_point) - coat.lower) * DENSITY


# Fraction of the original coat left at this point, including partially washed brush edges.
func remaining_at(body: CollisionObject3D, world_point: Vector3) -> float:
	_masks_ready()
	if _stroke != null:
		_paint(_stroke)
	var coat: Coat = _bodies.get(body)
	if coat == null:
		return 1.0
	var p := Vector3i(_grid_point(coat, world_point).round()).clamp(Vector3i.ZERO, coat.cells - Vector3i.ONE)
	if coat.done & (1 << _section(coat, coat.lower + Vector3(p) / DENSITY)):
		return 0.0
	# Only the shell is painted. A point off it (inside a door, say) reads the nearest shell cell
	# within three, as the brush, which reaches further than that, painted both alike.
	var nearest := p
	if not _in_shell(coat, coat.flat_index(p.x, p.y, p.z)):
		var best := INF
		for z in range(maxi(p.z - 3, 0), mini(p.z + 4, coat.cells.z)):
			for y in range(maxi(p.y - 3, 0), mini(p.y + 4, coat.cells.y)):
				for x in range(maxi(p.x - 3, 0), mini(p.x + 4, coat.cells.x)):
					var gap := Vector3(x - p.x, y - p.y, z - p.z).length_squared()
					if gap < best and _in_shell(coat, coat.flat_index(x, y, z)):
						best = gap
						nearest = Vector3i(x, y, z)
	return coat.bytes[coat.byte_at(nearest.x, nearest.y, nearest.z)] / 255.0


func _in_shell(coat: Coat, flat: int) -> bool:
	var k := coat.shell.bsearch(flat)
	return k < coat.shell.size() and coat.shell[k] == flat


func clean_progress() -> float:
	_masks_ready()
	if _stroke != null:
		_paint(_stroke)
	var surf := 0
	var clean := 0
	for coat: Coat in _coats.values():
		surf += maxi(coat.surface_total, 1)
		clean += coat.surface_total if coat.completed else coat.cleaned_count
	return clampf(float(clean) / float(maxi(surf, 1)), 0.0, 1.0)


# Sprays pressurized water onto `body` at `world_point`, stripping grime and returning normalized
# dirt removed [0..1] this step so runoff water carries visible brown mud down to the garage floor drain!
# On top-facing panels like the hood and roof, grazing spray fans forward along `jet_dir` so raised
# fender ridges never shadow the sunken hood valley when spraying from waist/chest height beside the car!
# A jet held on one spot is painted a few ticks at a time (see Stroke); the answer while it is held
# is what that spot gave last time it was painted.
func spray(body: CollisionObject3D, world_point: Vector3, normal: Vector3, flow: float, dt: float, jet_dir := Vector3.ZERO) -> float:
	_masks_ready()
	var coat: Coat = _bodies.get(body)
	if coat == null or flow <= 0.0 or dt <= 0.0:
		return 0.0
	var pressure := clampf(flow / 1.85, 0.0, 1.0)
	var centre := _grid_point(coat, world_point)
	var fwd_axis := Vector2.ZERO
	var fwd_stretch := 1.0
	if normal.y > 0.48 and jet_dir.length_squared() > 0.01:
		var local_dir := (coat.rest.basis * (coat.mesh.global_transform.basis.inverse() * jet_dir)).normalized()
		var h2 := Vector2(local_dir.x, local_dir.z)
		var grazing := clampf(h2.length(), 0.0, 1.0)
		if grazing > 0.20:
			fwd_axis = h2 / grazing
			# Shift and elongate the pressurized fan forward over raised fender ridges into the hood valley:
			var shift := lerpf(0.06, 0.17, pressure) * grazing * DENSITY
			centre += Vector3(fwd_axis.x * shift, -0.015 * DENSITY, fwd_axis.y * shift)
			fwd_stretch = 1.0 + 0.85 * grazing
	var tick := Engine.get_physics_frames()
	var held := _stroke
	var same_spot := held != null and held.coat == coat and held.tick >= tick - 1 \
			and held.centre.distance_to(centre) < 1.0 and absf(held.flow - flow) < 0.02 \
			and held.fwd_axis.distance_to(fwd_axis) < 0.05 and absf(held.fwd_stretch - fwd_stretch) < 0.03
	if same_spot:
		held.centre = held.centre.lerp(centre, dt / (held.dt + dt))
		held.dt += dt
		held.tick = tick
		if held.dt >= PAINT_STEP:
			_paint(held)
	else:
		if held != null:
			_paint(held)
		held = Stroke.new()
		held.coat = coat
		held.centre = centre
		held.flow = flow
		held.fwd_axis = fwd_axis
		held.fwd_stretch = fwd_stretch
		held.dt = dt
		held.tick = tick
		_stroke = held
		_paint(held)   # a new spot is painted at once, so the answer is its own
	set_process(true)   # what is held is painted once the spray moves on or stops
	return _rate


func _paint(stroke: Stroke) -> void:
	if stroke.dt <= 0.0:
		return
	var coat := stroke.coat
	var centre := stroke.centre
	var flow := stroke.flow
	var dt := stroke.dt
	var fwd_axis := stroke.fwd_axis
	var fwd_stretch := stroke.fwd_stretch
	stroke.dt = 0.0
	var pressure := clampf(flow / 1.85, 0.0, 1.0)
	var radius := lerpf(0.145, 0.245, pressure) * DENSITY
	var reach_xz := radius * fwd_stretch
	var r2 := radius * radius
	var ry := radius * 1.45
	var low := Vector3i((centre - Vector3(reach_xz, ry, reach_xz)).ceil()).max(Vector3i.ZERO)
	var high := Vector3i((centre + Vector3(reach_xz, ry, reach_xz)).floor()).min(coat.cells - Vector3i.ONE)
	# High spigot opening + trigger squeeze surges stripping power like a real pressure washer:
	var strength := minf(dt, 0.08) * flow * lerpf(3.8, 6.4, pressure)
	coat.wet = 1.0
	var strip := strength * 255.0   # the same, in the mask's bytes
	var changed := false
	var stripped := 0               # bytes of grime off the panel's own cells,
	var stripped_beside := 0        # and off the cells round them, which count for less
	var sx := coat.cells.x
	var sz := coat.cells.z
	var bytes := coat.bytes         # the coat's own arrays, not copies: what is written here stays
	var mask := coat.surface_mask
	var shell := coat.shell
	var shell_size := shell.size()
	# Each row of cells along x crosses the brush between two points; with the fan stretched, solve
	# a*dx^2 + 2*b*dx + c = 0 for them. Only the shell's cells between them are visited.
	var stretched := fwd_stretch > 1.01
	var squash := 1.0 - 1.0 / (fwd_stretch * fwd_stretch)
	var a := 1.0 - squash * fwd_axis.x * fwd_axis.x
	for y in range(low.y, high.y + 1):
		var dy := (float(y) - centre.y) * 0.68
		if dy * dy >= r2:
			continue
		var slice_at := 2 * (floori(float(y) / COLUMNS) * sz * coat.size.x + (y % COLUMNS) * sx)
		for z in range(low.z, high.z + 1):
			var dz := float(z) - centre.z
			var mid := centre.x
			var half := 0.0
			if stretched:
				var b := -squash * fwd_axis.x * fwd_axis.y * dz
				var c := dz * dz * (1.0 - squash * fwd_axis.y * fwd_axis.y) + dy * dy - r2
				var disc := b * b - a * c
				if disc < 0.0:
					continue
				mid -= b / a
				half = sqrt(disc) / a
			else:
				var room := r2 - dy * dy - dz * dz
				if room < 0.0:
					continue
				half = sqrt(room)
			var x_from := maxi(low.x, ceili(mid - half - 0.01))   # a hair wide: the test below decides
			var x_to := mini(high.x, floori(mid + half + 0.01))
			if x_from > x_to:
				continue
			var flat_row := (y * sz + z) * sx
			var row_at := slice_at + 2 * z * coat.size.x
			var k := shell.bsearch(flat_row + x_from)
			while k < shell_size:
				var f_idx := shell[k]
				k += 1
				var x := f_idx - flat_row
				if x > x_to:
					break
				var dx := float(x) - centre.x
				var eff_dx := dx
				var eff_dz := dz
				if fwd_stretch > 1.01:
					var along := dx * fwd_axis.x + dz * fwd_axis.y
					var perp_x := dx - fwd_axis.x * along
					var perp_z := dz - fwd_axis.y * along
					var scaled_along := along / fwd_stretch
					eff_dx = perp_x + fwd_axis.x * scaled_along
					eff_dz = perp_z + fwd_axis.y * scaled_along
				var d2 := eff_dx * eff_dx + dy * dy + eff_dz * eff_dz
				if d2 >= r2:
					continue
				var norm_d := sqrt(d2 / r2)
				# Flat pressurized core (< 0.56) strips crisply; outer fan mists and softens:
				var weight := 1.0 if norm_d < 0.56 else ((1.0 - (norm_d - 0.56) / 0.44) * 0.72)
				# In bytes (0-255), as the mask stores them: the same rounding the picture's own pixels had.
				var at := row_at + 2 * x
				var dirt := bytes[at]
				var wet := bytes[at + 1]
				var next_dirt := roundi(maxf(0.0, dirt - strip * weight))
				var next_wet := maxi(wet, roundi(clampf((1.08 - norm_d) * 1.25, 0.0, 1.0) * 255.0))
				if next_dirt < dirt or next_wet > wet + 2:   # a wet change under 0.01 isn't written
					bytes[at] = next_dirt
					bytes[at + 1] = next_wet
					changed = true
					var zone := mask[f_idx] - 1
					if zone >= 0:
						if not (coat.done & (1 << zone)):
							stripped += dirt - next_dirt
							if dirt > 20 and next_dirt <= 20:
								coat.scores[zone] += 1
								coat.cleaned_count += 1
					elif not coat.completed:
						stripped_beside += dirt - next_dirt
	var stripped_dirt := (stripped + stripped_beside * 0.15) / 255.0

	if not coat.completed:
		for zone in coat.sections:
			if coat.done & (1 << zone) or coat.totals[zone] == 0:
				continue
			if coat.scores[zone] >= coat.totals[zone] * COMPLETE_SHARE:
				_complete_section(coat, zone, centre)

	if changed:
		coat.washed = true
		if not coat.dirty:
			coat.dirty = true
			_pending.append(coat)
		set_process(true)

	_rate = clampf(stripped_dirt / maxf(dt * 75.0, 0.02), 0.0, 1.0)


func _complete_section(coat: Coat, zone: int, centre: Vector3) -> void:
	coat.done |= 1 << zone
	coat.cleaned_count += coat.totals[zone] - coat.scores[zone]
	coat.completed = coat.done == (1 << coat.sections) - 1
	coat.gleam = 1.0
	for m in coat.materials:
		m.set_shader_parameter("finished", coat.done)
		m.set_shader_parameter("shine_section", zone)
		m.set_shader_parameter("gleam", 1.0)
	var at := coat.mesh.to_global(coat.rest.affine_inverse() * (coat.lower + centre / DENSITY))
	Sounds.note("toaster_ding", at, NOTES[panels_completed % NOTES.size()], -14.0)
	panels_completed += 1
	if panels_completed == total_panels:
		all_clean = true
		finished.emit()


# The blower takes the water off a panel without doing any of the washing for you.
func dry(body: CollisionObject3D, seconds: float) -> void:
	var coat: Coat = _bodies.get(body)
	if coat and coat.wet > 0:
		coat.wet = maxf(0, coat.wet - seconds * .8)
		for m in coat.materials:
			m.set_shader_parameter("wetness", coat.wet)


# exposure: how much of the rain falls on it. open_air: how far the door of its garage is open, 0 to 1, or 2 out in the
# street. The paint mirrors that at once. A car of the town gets wet slowly, so for it the two are not the same.
func weather(mode: String, exposure: float, open_air := exposure) -> void:
	if Stuff.on():
		_keep_glossy()
		if not is_equal_approx(open_air, _open_air):
			_open_air = open_air
			for coat: Coat in _coats.values():
				for m in coat.materials:
					m.set_shader_parameter("open_air", open_air)
	var rain := 1.0 if mode == "storm" or mode == "hurricane" else (.69 if mode == "rain" else 0.0)
	var frost := .45 if mode == "flurries" else 1.0 if mode in Settings.SNOW_LEVELS else 0.0
	var next := Vector2(rain, frost) * exposure
	if _weather.is_equal_approx(next):
		return
	if roams and next.x == 0.0 and _weather.x > 0.0:
		_leave_water(_weather.x * .65)
	_weather = next
	for coat: Coat in _coats.values():
		for m in coat.materials:
			m.set_shader_parameter("weather", next)


func _glass(parameter: StringName, value: Variant) -> void:
	for paint in _windshield:
		paint.set_shader_parameter(parameter, value)


# What the cabin's own air has left on the inside of one part's windows: mist and frost, as the car's
# climate works them out (lib/climate/cabin.gd). Nothing here decides it. The values are kept, so paint
# that is made later, for a body drawn again, wears them too.
func inside(mesh: MeshInstance3D, parameter: StringName, value: Variant) -> void:
	var coat: Coat = _coats.get(mesh)
	if coat == null:
		return
	coat.inside[parameter] = value
	for paint in coat.glass:
		paint.set_shader_parameter(parameter, value)


## Each mesh of the car, with its place in the car's own frame when every lid is shut.
func panels() -> Dictionary:
	var places := {}
	for mesh: MeshInstance3D in _coats:
		places[mesh] = (_coats[mesh] as Coat).rest
	return places


## What lies on the outside of the windscreen now: loose snow and water, each 0 to 1. The car's own
## weather works them out (lib/climate/car_shell.gd). The blades draw their marks in them. From the
## first call on, snowfall() and screen_cold() below decide nothing.
func screen_film(powder: float, water: float) -> void:
	_measured = true
	_winter_goal = Vector2(powder, water)
	if _winter != _winter_goal:
		set_process(true)


# For a car with no weather of its own (a test stand). How cold the windscreen is to the snow that
# lands on it: 1 lets all of it lie, 0 melts all of it.
func screen_cold(share: float) -> void:
	if share != _cold:
		_cold = share
		_thaw()


# Driven by the sky and the garage roof. Snow settles on cold glass. On
# hot glass the same flakes feed the little streams under the wipers.
func snowfall(amount: float) -> void:
	_fall = amount
	_thaw()


func _thaw() -> void:
	if _measured:
		return
	_winter_goal = Vector2(_fall * _cold, _fall * (1.0 - _cold))
	if _winter != _winter_goal:
		set_process(true)


# The washer and the last of the rain can leave a thin wet film. Like
# meltwater it drains away, even if the next sweep is a dry one.
func _leave_water(amount: float) -> void:
	if amount > _winter.y:
		_winter.y = amount
		_glass(&"winter", _winter.snapped(WINTER_STEP))
		set_process(true)


# A new press starts a pair, even on an empty tank. The switch can also
# call for one sweep without running the pump.
func washer(strength: float = 1.0) -> void:
	_dose = clampf(strength, 0.0, 1.0) if Settings.pc_detail else 1.0
	_begin_pass(STROKE, 2)


func sweep(period: float = STROKE) -> void:
	_dose = 0.0
	_begin_pass(period, 1)


func _begin_pass(period: float, count: int) -> void:
	_wash_water = _dose
	_swept = 0.0
	if Settings.pc_detail:
		# Until the next blade arrives a point is still drying from the
		# previous pass, even if the driver has changed speed.
		var pause := maxf(0.0, _wash_age - _timing.x * _timing.y)
		_timing = Vector4(period, count, pause, _timing.x)
		_glass(&"stroke_clock", _timing)
		_wash_age = 0.0
		_motor_tick = true
		_blade = 0.0
		_previous_clean = _clean_strength
		_glass(&"previous_clean", _previous_clean)
		_send_wiper()
	_glass("spritz", _wash_water)
	_glass("swept", 0.0)
	set_process(true)


# Include melted slush and the water from WASH when choosing the rubber sound.
func wetness() -> float:
	return maxf(_dose, maxf(_weather.x, minf(_winter.y, _winter_goal.y)) if _outside or roams else 0.0)


func wipe(angle: float, remaining := -1.0) -> void:
	if Settings.pc_detail and _wash_age < GLASS_DRY:
		# While the motor runs its position is the clock. In particular a
		# pass begun on the last one's return is still at zero this frame.
		if remaining >= 0.0:
			_wash_age = _timing.x * (_timing.y - remaining / STROKE)
			_motor_tick = true
			if roams and remaining == 0.0 and _dose > 0.0:
				_leave_water(.24 * _dose)
		_blade = angle
		# Rain reaches the wagon's tail only while it stays parked. An empty pump on
		# dry glass moves the rubber without lifting any more dust.
		var liquid := wetness()
		if liquid > 0.0 and angle > 0.0:
			_clean_sweep = maxf(_clean_sweep, angle)
			# A partial dose lifts a fraction of the remaining film per
			# press, independent of how many frames that sweep takes.
			_clean_strength = maxf(_clean_strength, lerpf(_previous_clean, 1.0, sqrt(liquid)))
	if angle > _swept:
		_swept = angle
		_glass("swept", angle)


func _send_wiper() -> void:
	_glass(&"washer_motion", Vector4(_wash_age, _blade, _clean_sweep, _clean_strength))


func reset() -> void:
	_masks_ready()
	_winter = _winter_goal
	_glass(&"winter", _winter.snapped(WINTER_STEP))
	_wash_water = 0.0
	_swept = 0.0
	if Settings.pc_detail:
		_dose = 0.0
		_wash_age = GLASS_DRY
		_motor_tick = false
		_blade = 0.0
		_clean_sweep = 0.0
		_clean_strength = 0.0
		_previous_clean = 0.0
		_timing = Vector4(STROKE, 2.0, GLASS_DRY, STROKE)
		_glass(&"stroke_clock", _timing)
		_glass(&"previous_clean", 0.0)
		_send_wiper()
	_glass("spritz", 0.0)
	_glass("swept", 0.0)
	panels_completed = 0
	all_clean = false
	_pending.clear()
	_stroke = null
	_rate = 0.0
	for coat: Coat in _coats.values():
		if not coat.washed:   # still as it was set up: tidying it again would only upload the same mask
			continue
		coat.washed = false
		coat.completed = false
		coat.cleaned_count = 0
		coat.gleam = 0.0
		coat.dirty = false
		coat.wet = 0
		coat.done = 0
		coat.scores.fill(0)
		_fill(coat, Color(1.0, 0.0, 0.0, 1.0))
		coat.texture.update(_picture(coat))
		for m in coat.materials:
			m.set_shader_parameter("gleam", 0.0)
			m.set_shader_parameter("wetness", 0.0)
			m.set_shader_parameter("finished", 0)
	set_process(false)


# The whole mask one colour: Image.fill does it natively, and the data is kept.
func _fill(coat: Coat, colour: Color) -> void:
	var picture := Image.create_empty(coat.size.x, coat.size.y, false, Image.FORMAT_RG8)
	picture.fill(colour)
	coat.bytes = picture.get_data()


# The mask as a picture to upload. It shares the bytes rather than copying them; a picture made for
# each upload and let go means painting after it doesn't have to copy them either.
func _picture(coat: Coat) -> Image:
	return Image.create_from_data(coat.size.x, coat.size.y, false, Image.FORMAT_RG8, coat.bytes)


func _process(dt: float) -> void:
	var keep_awake := false
	if _masks_task >= 0:
		keep_awake = not WorkerThreadPool.is_task_completed(_masks_task)
		if not keep_awake:
			_masks_ready()   # done: this only frees the task
	if _winter != _winter_goal:
		var old := _winter
		_winter.x = move_toward(old.x, _winter_goal.x, dt * (.25 if old.x > _winter_goal.x else .14))
		var melt := maxf(0.0, old.x - _winter.x)
		var drain := .35 if old.y < _winter_goal.y else .075
		_winter.y = minf(1.0, move_toward(old.y, _winter_goal.y, dt * drain) + .7 * melt)
		if _winter.snapped(WINTER_STEP) != old.snapped(WINTER_STEP):
			_glass(&"winter", _winter.snapped(WINTER_STEP))
		keep_awake = keep_awake or _winter != _winter_goal
	if _wash_age < GLASS_DRY:
		if not _motor_tick:
			_wash_age = minf(GLASS_DRY, _wash_age + dt)
		_motor_tick = false
		if _wash_water > 0.0:
			_wash_water = _dose * (1.0 - _wash_age / GLASS_DRY)
			_glass("spritz", _wash_water)
		_send_wiper()
		keep_awake = keep_awake or _wash_age < GLASS_DRY
	elif _wash_water > 0.0:
		_wash_water = maxf(0, _wash_water-dt*.18)
		_glass("spritz", _wash_water)
		keep_awake = true
	for mesh: MeshInstance3D in _coats:
		var coat: Coat = _coats[mesh]
		if coat.wet > 0:
			var before := ceili(coat.wet*40)
			coat.wet = maxf(0, coat.wet - dt/17.0)
			if before == 40 or ceili(coat.wet*40) != before:
				for m in coat.materials:
					m.set_shader_parameter("wetness", coat.wet)
			keep_awake = true
		if coat.gleam > 0.0:
			coat.gleam = maxf(0.0, coat.gleam - dt * 1.65)
			for m in coat.materials:
				m.set_shader_parameter("gleam", coat.gleam)
			if coat.gleam > 0.001:
				keep_awake = true

	if _stroke != null:
		keep_awake = true
		if _stroke.tick < Engine.get_physics_frames() - 1:   # the jet moved off the car or stopped
			_paint(_stroke)
			_stroke = null

	_until_upload -= dt
	if _until_upload <= 0.0 and not _pending.is_empty():
		for coat: Coat in _pending:
			coat.texture.update(_picture(coat))
			coat.dirty = false
		_pending.clear()
		_until_upload = UPLOAD_INTERVAL

	if not _pending.is_empty():
		keep_awake = true
	if not keep_awake:
		set_process(false)
