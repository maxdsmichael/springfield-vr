extends RefCounted
## The town's light for the hour and the cloud: one low or high key light, a coloured sky above it, the
## air between you and the hills, and what the ground throws back. Every number of the colour script is
## in HOURS. Nothing runs between changes. The house app sets the same sun for its own rooms first
## (pc_detail.gd), and this has the last word outdoors.

# hour: light from overhead, from the side and from below, the key light, the air far off, how thick it is.
# Linear colours. The key light is the sun by day. At night it is the moon, which only brightens its side
# of the sky. It is out for a moment at both changes, so that it can cross the sky unseen.
const HOURS := [
	[4.6, Vector3(.145, .195, .41), Vector3(.12, .15, .295), Vector3(.075, .09, .18), Vector3(.15, .20, .38), Vector3(.034, .052, .135), .0014],
	[5.4, Vector3(.24, .27, .52), Vector3(.30, .26, .44), Vector3(.17, .16, .26), Vector3.ZERO, Vector3(.16, .13, .24), .0022],
	[6.4, Vector3(.33, .31, .52), Vector3(.45, .33, .42), Vector3(.25, .21, .25), Vector3(.98, .50, .27), Vector3(.52, .30, .30), .0021],
	[8.0, Vector3(.31, .37, .55), Vector3(.37, .36, .47), Vector3(.28, .28, .26), Vector3(1.10, .84, .58), Vector3(.40, .42, .50), .0017],
	[10.5, Vector3(.30, .37, .54), Vector3(.35, .37, .49), Vector3(.31, .33, .27), Vector3(1.13, 1.0, .77), Vector3(.25, .33, .48), .0012],
	[15.2, Vector3(.30, .37, .54), Vector3(.35, .37, .49), Vector3(.31, .33, .27), Vector3(1.13, .98, .73), Vector3(.25, .33, .48), .0012],
	[17.3, Vector3(.30, .31, .51), Vector3(.38, .32, .42), Vector3(.28, .23, .22), Vector3(1.22, .74, .36), Vector3(.42, .34, .39), .0014],
	[18.6, Vector3(.33, .27, .51), Vector3(.47, .29, .40), Vector3(.25, .18, .24), Vector3(1.12, .48, .19), Vector3(.50, .20, .18), .0014],
	[19.4, Vector3(.24, .24, .52), Vector3(.30, .23, .45), Vector3(.17, .15, .27), Vector3.ZERO, Vector3(.16, .09, .18), .0016],
	[20.6, Vector3(.145, .195, .41), Vector3(.12, .15, .295), Vector3(.075, .09, .18), Vector3(.15, .20, .38), Vector3(.034, .052, .135), .0014],
]
# A closed sky at noon and at midnight: above, beside, below, the air.
const GREY_DAY := [Vector3(.33, .40, .57), Vector3(.27, .32, .46), Vector3(.18, .22, .28), Vector3(.17, .235, .37)]
const GREY_NIGHT := [Vector3(.15, .21, .43), Vector3(.135, .19, .375), Vector3(.085, .115, .22), Vector3(.024, .040, .098)]
const LOWEST := .23      # radians. A lower sun would draw every shadow across the whole street
# What the rooms had before the outdoors got a sky of its own. They keep it.
const ROOM_NIGHT := Color("adb6ed")
const ROOM_DAY := Color("d3dfff")
const WALL := .1         # half a wall, so that two rooms meet inside it
const SKIN := .05        # but the outer walls of the town's own buildings are thin. Their faces stand 6 cm outside the lot

var _town: Node
var _env: Environment
var _sun: DirectionalLight3D
var _paint := ShaderMaterial.new()
var _rooms: Array[ReflectionProbe] = []
var _lit_by_sky: Array[ReflectionProbe] = []     # rooms with a window, where lightning shows
var _room_light := .36
var _flash := 0.0
var _reach := 0.0      # the sun's own shadow maps (main.gd, _sun_shadows)
var _splits := DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
var _first := .1
var _part := 0         # of the day (RoomView.DAY_PARTS)


func setup(town: Node) -> void:
	_town = town
	_env = town._env
	_sun = town.sun
	_paint.shader = preload("res://town/sky/fill.gdshader")
	var sky := Sky.new()
	sky.sky_material = _paint
	sky.radiance_size = Sky.RADIANCE_SIZE_32    # only soft light is read from it
	sky.process_mode = Sky.PROCESS_MODE_QUALITY  # drawn again when the hour changes, never in between
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 1.0
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = .87
	_env.tonemap_white = 4.0
	_env.glow_bloom = .01
	_env.glow_intensity = .22
	_env.fog_enabled = true
	_env.fog_sky_affect = .23
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.05
	_shut_out_the_sky()
	town.house.view.find_shade(range(RoomView.DAY_PARTS).map(func(i: int) -> Array:
		return range(3).map(func(k: int) -> Vector3: return _toward_sun((i + k * .5) / RoomView.DAY_PARTS))))


# A room must not fill with the light of the open air. Godot lights everything inside such a box with
# the box's own flat colour instead. The boxes draw nothing: no layer is on, and there is no reflection.
func _shut_out_the_sky() -> void:
	var house: House = _town.house
	for room: String in house.view.rooms:
		if not house._yards.has(room):
			_room(room, _inside(house.view.rooms[room]), _town.weather._sky_rooms.has(room))
	for id: String in ["row-03", "E3-s2"]:    # the church and the grocery are not rooms of the house app
		var lot: Dictionary = _town.lots[_town.index[id]]
		var r: Rect2 = lot.rect.grow(-WALL)
		_room(id, AABB(Vector3(r.position.x, lot.floor - .2, r.position.y), Vector3(r.size.x, lot.height + .2, r.size.y)), true)


# The box of light must end inside the outer wall, or the room shows on the front of the house as a square in
# another shade. Number 742 has walls of its own, 24 cm thick.
func _inside(room: AABB) -> AABB:
	var box := room.grow(WALL)
	var middle := room.get_center()
	for lot: Dictionary in _town.lots:
		if lot.special and lot.id != "home" and lot.rect.has_point(Vector2(middle.x, middle.z)):
			var walls: Rect2 = lot.rect.grow(SKIN)
			return box.intersection(AABB(Vector3(walls.position.x, box.position.y, walls.position.y),
					Vector3(walls.size.x, box.size.y, walls.size.y)))
	return box


func _room(label: String, box: AABB, window: bool) -> void:
	var probe := ReflectionProbe.new()
	probe.name = "Indoor light " + label
	probe.size = box.size
	probe.position = box.get_center()
	probe.interior = true
	probe.cull_mask = 0
	probe.blend_distance = .05
	probe.max_distance = .1
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_town.add_child(probe)
	_rooms.append(probe)
	if window:
		_lit_by_sky.append(probe)


func set_hour(hour: float) -> void:
	var cloud: float = _town.house.overcast
	var now := _at(hour)
	var day := smoothstep(5.0, 7.4, hour) * (1.0 - smoothstep(17.6, 20.0, hour))
	var grey := smoothstep(.15, .95, cloud)
	var heavy := .76 if _town.weather.stormy() else 1.0    # thunder clouds let less through than rain clouds
	var shut: Array[Vector3] = []
	for i in 4:
		shut.append((GREY_NIGHT[i] as Vector3).lerp((GREY_DAY[i] as Vector3) * heavy, day))
	_paint.set_shader_parameter("above", (now[0] as Vector3).lerp(shut[0], grey))
	_paint.set_shader_parameter("beside", (now[1] as Vector3).lerp(shut[1], grey))
	_paint.set_shader_parameter("below", (now[2] as Vector3).lerp(shut[2], grey))
	_env.ambient_light_energy = 1.0
	_env.ambient_light_color = Color.WHITE    # not seen under a sky, but the weather adds its tint to it
	var air := (now[4] as Vector3).lerp(shut[3], grey)
	_env.fog_light_color = Color(air.x, air.y, air.z).linear_to_srgb()
	_env.fog_light_energy = 1.0
	_env.fog_density = now[5] + cloud * .0016
	_key(hour, now[3], cloud)

	var share := smoothstep(5.8, 7.4, hour) * (1.0 - smoothstep(17.3, 19.4, hour))
	_room_light = lerpf(.24, .36, share) - cloud * .05
	var tint := ROOM_NIGHT.lerp(ROOM_DAY, share)
	for probe in _rooms:
		probe.ambient_color = tint
		probe.ambient_color_energy = _room_light


func _at(hour: float) -> Array:
	if hour <= HOURS[0][0] or hour >= HOURS[-1][0]:
		return HOURS[0].slice(1)
	var i := 1
	while HOURS[i][0] < hour:
		i += 1
	var part: float = inverse_lerp(HOURS[i - 1][0], HOURS[i][0], hour)
	var out := []
	for j in range(1, HOURS[i].size()):
		out.append(lerp(HOURS[i - 1][j], HOURS[i][j], part))
	return out


func _toward_sun(part: float) -> Vector3:
	var az := lerpf(.18, 2.96, part)
	var up := maxf(sin(part * PI) * .98 - .04, LOWEST)
	return Vector3(cos(az) * cos(up), sin(up) if up == LOWEST else up, sin(az) * cos(up) * .85 + .32)


# The arcs of the dome's sun and moon (suburbs.gdshader).
func _key(hour: float, light: Vector3, cloud: float) -> void:
	var sunny := hour > 5.4 and hour < 19.4
	var az: float
	var up: float
	var toward: Vector3
	if sunny:
		var part := clampf((hour - 6.0) / 13.0, 0.0, 1.0)
		toward = _toward_sun(part)
		_part = mini(int(part * RoomView.DAY_PARTS), RoomView.DAY_PARTS - 1)
	else:
		var part := fposmod(hour - 18.0, 24.0) / 12.0
		az = lerpf(.28, 2.86, part)
		up = maxf(sin(part * PI) * .80 + .04, .5)
		toward = Vector3(cos(az) * cos(up), up, sin(az) * cos(up) * .82 + .36)
	var strength := maxf(light.x, maxf(light.y, light.z))
	_sun.look_at(_sun.global_position - toward)
	# Only the sun is a lamp with a shadow. Under heavy cloud and by night the sky does the work alone:
	# the shadow map would cost as much as the rest of the street, and the lamps drown a moon shadow.
	_sun.light_energy = strength * (1.0 - smoothstep(0.0, .75, cloud)) if sunny else 0.0
	if strength > 0.0:
		light /= strength
		_sun.light_color = Color(light.x, light.y, light.z).linear_to_srgb()
	_sun.visible = _sun.light_energy > .02
	_near_shadows(false)
	var side := Vector2(toward.x, toward.z).normalized()
	_paint.set_shader_parameter("glow_side", side)
	_paint.set_shader_parameter("glow", light * strength * (.16 if sunny else .85) * (1.0 - cloud))


# A flash is over before anybody looks down the street: two shadow maps close by instead of four.
func _near_shadows(near: bool) -> void:
	if _reach == 0.0:
		_reach = _sun.directional_shadow_max_distance
		_splits = _sun.directional_shadow_mode
		_first = _sun.directional_shadow_split_1
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if near else _splits
	_sun.directional_shadow_max_distance = 44.0 if near else _reach
	_sun.directional_shadow_split_1 = .28 if near else _first
	# The sun leaves out what stands in the shade now (lib/room_view.gd). A flash may come from any side.
	_sun.shadow_caster_mask |= RoomView.INDOORS | RoomView.SUNNY
	if not near:
		_sun.shadow_caster_mask &= ~(RoomView.INDOORS | RoomView.SUNNY) | 1 << 3 + _part


# For as long as a flash lasts the bolt is the key light. It casts shadows, as the sun does.
func flash(strength: float, bearing: Vector2) -> void:
	if strength <= 0.0:
		if _flash > 0.0:
			# Only the key light and the rooms. The weather takes back what it added to the ambient light.
			_flash = 0.0
			var hour: float = _town.house.solar_hour
			_key(hour, _at(hour)[3], _town.house.overcast)
			for probe in _lit_by_sky:
				probe.ambient_color_energy = _room_light
		return
	_flash = strength
	_sun.look_at(_sun.global_position - Vector3(bearing.x, .75, bearing.y))
	_sun.light_color = Color(.80, .88, 1.0)
	_sun.light_energy = .8 * strength
	_sun.visible = true
	_near_shadows(true)
	for probe in _lit_by_sky:
		probe.ambient_color_energy = _room_light + .3 * strength
