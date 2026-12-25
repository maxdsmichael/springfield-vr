extends RefCounted
## Settings, "Picture detail": what a weaker PC leaves out of the town. High is the town as it is made, and then
## nothing here runs. Medium and Low only turn what the engine has already. docs/town-pc.md says what each saves.

# Of the width and the height of each eye's picture. The engine's sharper scaling (FSR) cannot write into
# a headset's pictures, so it is plain scaling everywhere.
const SIZE := {"high": 1.0, "medium": .85, "low": .7}

var _town: Node
var _step := "high"
var _shade := false      # the contact shade in corners, as the town has it


func setup(town: Node) -> void:
	_town = town
	_shade = town._env.ssao_enabled
	town.panel.changed.connect(func(key: String, _by: int) -> void:
		if key == "detail":
			apply())
	apply()


func apply() -> void:
	var step: String = _town.settings.value("detail")
	if step == _step:
		return
	_step = step
	var view: Viewport = _town.get_viewport()
	var headset := XRServer.primary_interface as OpenXRInterface
	if view.use_xr and headset:
		# A share of the size that the runtime asks for. Whatever you choose in its own app still counts.
		headset.render_target_size_multiplier = SIZE[step]
		_town._pc_rate(headset.display_refresh_rate)
	else:
		view.scaling_3d_scale = SIZE[step]
	_town._env.ssao_enabled = _shade and step == "high"
	_town._sun_shadows()
	if step != "high":
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	if step == "low":
		var sun: DirectionalLight3D = _town.sun
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = .15
		sun.directional_shadow_max_distance = 62.0
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
	if _town.mirrors:
		_town.mirrors.use(step)
	_town.light._reach = 0.0   # after a flash of lightning it puts back these shadow maps, not the last ones
