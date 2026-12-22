# View-space VR Performance Stats HUD + rolling telemetry & frame-spike file logger.
#
# - Toggleable in the wrist settings menu ("Picture & sound -> Dev stats: Off / Compact / Detailed") or via
#   `--perf-hud compact|detailed`.
# - Sits at a compact, unobtrusive spot in the upper-left inner view cone (-0.125, +0.088, -0.68 m from
#   the eye, ~10.4 deg left and 7.4 deg up): comfortably out of the centre sightline and hands, yet 100%
#   inside Meta Quest 3's single-eye video-capture crop rectangle so recorded walk-throughs show live stats!
# - Redraws its tiny SubViewport only 4 times a second (UPDATE_ONCE) when visible, and UPDATE_DISABLED when
#   Off.
# - Writes structured 1-second PERF summaries and, with diagnostics, the first spike each second to `logs/perf_latest.log`
#   (plus rolling `logs/perf_<timestamp>.log`, keeping the newest 8 sessions) in the Quest external files
#   folder (`/sdcard/Android/data/org.springfieldvr.app/files/logs/` when present, else `user://logs/`).
class_name PerfHud
extends Node3D

const GPU_TIME := "/perfmetrics_meta/app/gpu_frametime"
const SPIKE_THRESHOLD_MS := 18.5
const WARMUP_GRACE_S := 2.5
const REFRESH_INTERVAL_S := 0.25
const FLUSH_INTERVAL_S := 4.0
const MAX_ROLLING_LOGS := 8

const COMPACT_VP := Vector2i(384, 146)
const DETAILED_VP := Vector2i(420, 224)
const COMPACT_QUAD := Vector2(0.156, 0.060)
const DETAILED_QUAD := Vector2(0.174, 0.093)

static var _active_instance: PerfHud

var app: Node
var mode := "off"
var log_dir := ""
var log_path_latest := ""
var log_path_session := ""
var spike_count := 0

var _vp: SubViewport
var _quad_mi: MeshInstance3D
var _quad_mesh: QuadMesh
var _card: PanelContainer
var _accent_style: StyleBoxFlat
var _line1: Label
var _line2: Label
var _line3: Label
var _line4: Label
var _line5: Label

var _session_t := 0.0
var _hud_accum := 0.0
var _sec_accum := 0.0
var _flush_accum := 0.0
var _sec_frames := 0
var _over_90_budget := 0
var _over_72_budget := 0
var _sec_sum_dt := 0.0
var _sec_max_dt := 0.0
var _sec_sound_us := 0
var _sec_worst_t := 0.0
var _sec_event := ""
var _sec_misses := 0
var _hud_max_dt := 0.0
var _last_room := "unknown"
var _recent_event := ""
var _recent_event_t := -99.0

var _file_latest: FileAccess
var _file_session: FileAccess
var _logging_enabled := false
var _detail_log := false
var _previous_us := 0
var _spikes_at_start := 0
var _hud_frames := 0
var _xr: OpenXRInterface
var _metrics: Object
var _metrics_checked := false


static func mark_event(tag: String) -> void:
	if _active_instance != null and is_instance_valid(_active_instance):
		_active_instance._recent_event = tag
		_active_instance._recent_event_t = _active_instance._session_t


func setup(main: Node, enable_file_log := false, detail_log := false) -> void:
	app = main
	_active_instance = self
	name = "PerfHud"
	set_meta("no_ink", true)
	_build_hud_nodes()
	_detail_log = detail_log
	if enable_file_log or detail_log:
		_xr = XRServer.find_interface("OpenXR") as OpenXRInterface
		_open_logs()
	set_mode(mode)


func attach_to_camera(cam: Node3D) -> void:
	if cam == null:
		return
	if get_parent() != cam:
		if get_parent() != null:
			get_parent().remove_child(self)
		cam.add_child(self)
	_apply_layout_for_mode()


func set_mode(new_mode: String) -> void:
	if not new_mode in ["off", "compact", "detailed"]:
		new_mode = "off"
	mode = new_mode
	if _quad_mi == null or _vp == null:
		return
	var show_on := mode != "off"
	if not is_processing():
		_previous_us = 0
	set_process(show_on or _logging_enabled)
	visible = show_on
	_quad_mi.visible = show_on
	if not show_on:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_apply_layout_for_mode()
	_refresh_labels(0.0138)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_hud_nodes() -> void:
	_vp = SubViewport.new()
	_vp.name = "HudViewport"
	_vp.transparent_bg = true
	_vp.gui_disable_input = true
	_vp.size = COMPACT_VP
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)

	_card = PanelContainer.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_accent_style = StyleBoxFlat.new()
	_accent_style.bg_color = Color(0.08, 0.08, 0.11, 0.84)
	_accent_style.border_color = Color("#66E866")
	_accent_style.border_width_left = 6
	_accent_style.border_width_top = 3
	_accent_style.border_width_right = 3
	_accent_style.border_width_bottom = 3
	_accent_style.set_corner_radius_all(14)
	_accent_style.content_margin_left = 14
	_accent_style.content_margin_right = 12
	_accent_style.content_margin_top = 8
	_accent_style.content_margin_bottom = 8
	_card.add_theme_stylebox_override("panel", _accent_style)
	_vp.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_card.add_child(vbox)

	var font := Menu.font()
	_line1 = _make_label(font, 26, Color("#66E866"))
	_line2 = _make_label(font, 21, Color("#FFFDF5"))
	_line3 = _make_label(font, 20, Color("#FED90F"))
	_line4 = _make_label(font, 19, Color("#D8E2EC"))
	_line5 = _make_label(font, 18, Color("#B8C7D6"))
	for lbl in [_line1, _line2, _line3, _line4, _line5]:
		vbox.add_child(lbl)

	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = COMPACT_QUAD
	_quad_mi = MeshInstance3D.new()
	_quad_mi.name = "HudQuad"
	_quad_mi.set_meta("no_ink", true)
	_quad_mi.mesh = _quad_mesh
	_quad_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad_mi.ignore_occlusion_culling = true

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.render_priority = 12
	mat.albedo_texture = _vp.get_texture()
	_quad_mi.material_override = mat
	add_child(_quad_mi)


static func _make_label(font: Font, px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#1A1010"))
	l.add_theme_constant_override("outline_size", 5)
	l.clip_text = true
	return l


func _apply_layout_for_mode() -> void:
	if _vp == null or _quad_mesh == null:
		return
	var detailed := mode == "detailed"
	_vp.size = DETAILED_VP if detailed else COMPACT_VP
	_quad_mesh.size = DETAILED_QUAD if detailed else COMPACT_QUAD
	_line4.visible = detailed
	_line5.visible = detailed
	# Upper-left inner view space: 10.4 deg left, 7.4 deg up -> clear of center view & inside Quest video capture!
	var pos := Vector3(-0.130, 0.082, -0.68) if detailed else Vector3(-0.124, 0.088, -0.68)
	transform = Transform3D(Basis.looking_at(-pos.normalized(), Vector3.UP) * Basis(Vector3.UP, PI), pos)
	# Note: QuadMesh faces +Z in Godot; looking_at(-pos) points -Z toward origin, so rotating PI about Y makes +Z face the eye upright!


func _resolve_log_dir() -> String:
	if OS.get_name() == "Android":
		var ext_base := "/sdcard/Android/data/org.springfieldvr.app/files"
		if DirAccess.dir_exists_absolute(ext_base):
			return ext_base + "/logs"
	return OS.get_user_data_dir().path_join("logs")


func _open_logs() -> void:
	log_dir = _resolve_log_dir()
	if DirAccess.make_dir_recursive_absolute(log_dir) != OK and not DirAccess.dir_exists_absolute(log_dir):
		return
	_prune_old_logs(log_dir)
	var dt := Time.get_datetime_dict_from_system()
	var stamp := "%04d%02d%02d_%02d%02d%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	log_path_latest = log_dir.path_join("perf_latest.log")
	log_path_session = log_dir.path_join("perf_%s.log" % stamp)
	_file_latest = FileAccess.open(log_path_latest, FileAccess.WRITE)
	_file_session = FileAccess.open(log_path_session, FileAccess.WRITE)
	_logging_enabled = _file_latest != null or _file_session != null
	if _logging_enabled:
		var header := "# Springfield VR Performance & Spike Log\n# started=%04d-%02d-%02d %02d:%02d:%02d os=%s model=%s xr=%s\n" % [
			dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second,
			OS.get_name(), OS.get_model_name(), str(get_viewport().use_xr if get_viewport() else false)
		]
		_write_log(header, true)


static func _prune_old_logs(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	var names: Array[String] = []
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.begins_with("perf_20") and f.ends_with(".log"):
			names.append(f)
		f = dir.get_next()
	dir.list_dir_end()
	names.sort()
	while names.size() >= MAX_ROLLING_LOGS:
		var oldest: String = names.pop_front()
		DirAccess.remove_absolute(folder.path_join(oldest))


func _write_log(line: String, flush_now := false) -> void:
	if not _logging_enabled:
		return
	if _file_latest != null:
		_file_latest.store_string(line)
		if flush_now:
			_file_latest.flush()
	if _file_session != null:
		_file_session.store_string(line)
		if flush_now:
			_file_session.flush()


func _current_room_name() -> String:
	if app == null or not ("house" in app) or app.house == null or app.house.view == null:
		return "house"
	var view: RoomView = app.house.view
	var eye := (app.head as Node3D).global_position if app.get("head") != null else global_position
	var best := ""
	var best_vol := INF
	for r: String in view.rooms:
		var box: AABB = view.rooms[r]
		if box.has_point(eye):
			var vol := box.size.x * box.size.y * box.size.z
			if vol < best_vol:
				best_vol = vol
				best = r
	if best != "":
		return best
	for r: String in view._also:
		for ab: AABB in view._also[r]:
			if ab.has_point(eye):
				return r
	return _last_room


# The card, walk log and bench all read the app counter. A vendor may expose
# only compositor timings or no counters at all. Never poll an unsupported path.
func gpu_time_ms() -> float:
	if not _metrics_checked:
		_metrics_checked = true
		if get_viewport().use_xr and Engine.has_singleton("OpenXRVendorPerformanceMetrics"):
			var pm := Engine.get_singleton("OpenXRVendorPerformanceMetrics")
			if pm.call("is_enabled") and GPU_TIME in pm.call("get_performance_metrics_counter_paths"):
				pm.call("set_capture_performance_metrics", true)
				_metrics = pm
	if _metrics == null:
		return -1.0
	var state: Dictionary = _metrics.call("query_performance_metrics_counter", GPU_TIME)
	return float(state.get("float_value", -1.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		_previous_us = 0
		if _logging_enabled:
			_write_log("# %s %s\n" % ["pause" if what == NOTIFICATION_APPLICATION_PAUSED else "resume", Time.get_time_string_from_system()], true)


func _process(dt: float) -> void:
	# The simulation step may be smoothed or capped. Compare actual frame intervals with the recording.
	var now := Time.get_ticks_usec()
	if _previous_us:
		dt = (now - _previous_us) * 0.000001
	_previous_us = now
	_hud_frames += 1
	_session_t += dt
	_hud_accum += dt
	_sec_accum += dt
	_flush_accum += dt
	_sec_frames += 1
	_sec_sum_dt += dt
	if _logging_enabled:
		# The POSE log resets slowest_us only in diagnostics. Keep our own peak
		# so a single expensive sound at launch cannot mask the rest of a walk.
		if app.house.walls:
			_sec_sound_us = maxi(_sec_sound_us, app.house.walls.cost_us)
		if dt > _sec_max_dt:
			_sec_worst_t = _session_t
			_sec_event = _recent_event if _session_t - _recent_event_t < 1.0 else ""
	if _session_t > 0.35:
		_sec_max_dt = maxf(_sec_max_dt, dt)
		_hud_max_dt = maxf(_hud_max_dt, dt)
	else:
		_sec_max_dt = minf(dt, 0.025)
		_hud_max_dt = minf(dt, 0.025)

	var frame_ms := dt * 1000.0
	if Settings.pc_detail and _session_t > WARMUP_GRACE_S and dt > 1.0 / 90.0:
		_over_90_budget += 1
		if dt > 1.0 / 72.0:
			_over_72_budget += 1
	if _session_t > WARMUP_GRACE_S and frame_ms >= SPIKE_THRESHOLD_MS:
		spike_count += 1
		if dt > 1.5 / 72.0:
			_sec_misses += 1
		if _detail_log and spike_count == _spikes_at_start + 1:
			var rname := _current_room_name()
			_last_room = rname
			var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var drawn_rooms: Array = []
			if app and app.get("house") and app.house.view:
				for k: String in app.house.view.drawn:
					if k.begins_with("room "):
						drawn_rooms.append(k.trim_prefix("room "))
			var hpos := (app.head as Node3D).global_position if (app and app.get("head")) else Vector3.ZERO
			var ev := (" event=" + _recent_event) if (_session_t - _recent_event_t <= 1.5 and _recent_event != "") else ""
			# Not flushed here: this frame is already late, and a burst of late frames would wait on the
			# storage every time. The next PERF line flushes it, within FLUSH_INTERVAL_S.
			_write_log("SPIKE t=%.2fs frame_ms=%.1f room=%s head=(%.2f,%.2f,%.2f) draws=%d rooms=[%s]%s\n" % [
				_session_t, frame_ms, rname, hpos.x, hpos.y, hpos.z, draws, ",".join(drawn_rooms), ev
			])

	if _sec_accum >= 1.0:
		var avg_ms := (_sec_sum_dt / float(maxi(_sec_frames, 1))) * 1000.0
		var max_ms := _sec_max_dt * 1000.0
		var fps := float(_sec_frames) / maxf(_sec_accum, 0.001)
		var rname := _current_room_name()
		_last_room = rname
		if _logging_enabled:
			var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var n_rooms := 0
			var n_lod := 0
			var n_awake := 0
			if app and app.get("house"):
				if app.house.view:
					for k: String in app.house.view.drawn:
						if k.begins_with("room "):
							n_rooms += 1
					n_lod = app.house.view.impostor_rooms.size()
					n_awake = app.house.view.awake.size()
			var gpu_ms := gpu_time_ms()
			var gpu_part := (" gpu_ms=%.1f" % gpu_ms) if gpu_ms >= 0.0 else ""
			var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
			var flush_now := _flush_accum >= FLUSH_INTERVAL_S
			if flush_now:
				_flush_accum = 0.0
			var rt := _xr.get_render_target_size() if _xr and _xr.is_initialized() else Vector2.ZERO
			var menu: String = app.panel.current.replace(" ", "_") if app.menu and app.menu.visible else "off"
			var view_info := "clock=%s rt=%dx%d menu=%s weather=%s late=%d" % [
				Time.get_time_string_from_system(), rt.x, rt.y, menu, app.weather.mode, spike_count - _spikes_at_start]
			if Settings.pc_detail:
				var hz := _xr.display_refresh_rate if _xr and _xr.is_initialized() else 0.0
				view_info += " pc_hz=%.2f physics_hz=%d over_11_11_ms=%d over_13_89_ms=%d" % [
					hz, Engine.physics_ticks_per_second, _over_90_budget, _over_72_budget]
			if spike_count > _spikes_at_start:
				view_info += " late72=%d worst_t=%.3f" % [_sec_misses, _sec_worst_t]
				if not _sec_event.is_empty():
					view_info += " near=" + _sec_event
			_write_log("PERF t=%.1fs room=%s fps=%.1f avg_ms=%.2f max_ms=%.2f phys_ms=%.2f%s draws=%d prims=%d rooms=%d lod=%d awake=%d sound_us=%d spikes=%d mem_mb=%.1f %s\n" % [
				_session_t, rname, fps, avg_ms, max_ms, phys_ms, gpu_part, draws, prims, n_rooms, n_lod, n_awake, _sec_sound_us, spike_count, mem_mb, view_info
			], flush_now)
		_spikes_at_start = spike_count
		_sec_accum = 0.0
		_sec_frames = 0
		_over_90_budget = 0
		_over_72_budget = 0
		_sec_sum_dt = 0.0
		_sec_max_dt = 0.0
		_sec_sound_us = 0
		_sec_misses = 0

	if _hud_accum >= REFRESH_INTERVAL_S:
		var peak_dt := _hud_max_dt
		var avg_dt := _hud_accum / maxi(_hud_frames, 1)
		_hud_frames = 0
		_hud_accum = 0.0
		_hud_max_dt = 0.0
		if mode == "off":
			return
		_refresh_labels(maxf(dt, peak_dt), avg_dt)
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _refresh_labels(peak_dt: float, avg_dt := 1.0 / 72.0) -> void:
	var fps := roundi(1.0 / maxf(avg_dt, 0.001))
	var phys_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var peak_ms := peak_dt * 1000.0
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var gpu_ms := gpu_time_ms()

	var status_col := Color("#66E866") if fps >= 71 else (Color("#FED90F") if fps >= 60 else Color("#FF5959"))
	if Settings.pc_detail:
		status_col = Color("#66E866") if fps >= 89 else (Color("#FED90F") if fps >= 72 else Color("#FF5959"))
	_accent_style.border_color = status_col
	_line1.add_theme_color_override("font_color", status_col)
	_line1.text = "%d FPS  %.1f ms (max %.1f)" % [fps, avg_dt * 1000.0, peak_ms]

	if gpu_ms >= 0.0:
		_line2.text = "GPU %.1f  Phys %.1f  Draws %d" % [gpu_ms, phys_ms, draws]
	else:
		_line2.text = "Draws %d  Phys %.1f ms" % [draws, phys_ms]

	var rname := _current_room_name()
	_last_room = rname
	var n_rooms := 0
	var n_lod := 0
	var n_awake := 0
	if app and app.get("house") and app.house.view:
		for k: String in app.house.view.drawn:
			if k.begins_with("room "):
				n_rooms += 1
		n_lod = app.house.view.impostor_rooms.size()
		n_awake = app.house.view.awake.size()
	_line3.text = "%s · %d rms%s" % [rname, n_rooms, (" +%d lod" % n_lod) if n_lod > 0 else ""]

	if mode == "detailed":
		var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
		_line4.text = "Tris %dk  Awake %d  Mem %.0fM" % [roundi(float(prims) / 1000.0), n_awake, mem_mb]
		_line5.text = "Spikes: %d  Log: %s" % [spike_count, "ON" if _logging_enabled else "OFF"]


func _exit_tree() -> void:
	if _active_instance == self:
		_active_instance = null
	if _file_latest != null:
		_file_latest.flush()
		_file_latest = null
	if _file_session != null:
		_file_session.flush()
		_file_session = null
