# The power plant's administrative wing: street-facing front plus two stepped
# upper storeys (sides, rear and roof included). Sheer sky-blue curtain-wall
# grids in black steel mullions, blue trim, a bronze rounded portico with a
# graphic atom, rooftop equipment, and legible original signage. The two bays
# beside the door are true glass into the lobby; the unbuilt upper storeys
# carry lit recess rooms behind their grids instead of painted panes.
# Frame convention: x right from the door's centre, y up from the floor,
# z out toward the street. The doorway x -1..1, y 0..2.30 stays unobstructed.
# The separate gateway uses the lot fixture batch, in the same local axes.
extends RefCounted

const C_WALL := Color("467c9c")
const C_WALL2 := Color("316a8a")
const C_TRIM := Color("b1d5da")
const C_TRIM_INK := Color("203052")
const C_PLINTH := Color("384e72")
const C_GLASS: Color = Color(0.451, 0.792, 0.929)
const C_GLASS2: Color = Color(0.361, 0.710, 0.890)
const C_GLINT: Color = Color(0.839, 0.949, 0.980)
const C_MULL: Color = Color(0.125, 0.115, 0.105)
const C_PORT: Color = Color(0.808, 0.455, 0.153)
const C_PORT2: Color = Color(0.722, 0.400, 0.141)
const C_PORT_D: Color = Color(0.478, 0.235, 0.071)
const C_SIGN_BG := Color("ffde42")
const C_SIGN_INK := Color("b51d28")
const C_BOARD_G: Color = Color(0.180, 0.361, 0.251)
const C_CREAM_LT: Color = Color(0.949, 0.890, 0.761)
const C_BRONZE: Color = Color(0.541, 0.349, 0.141)
const C_ROOF: Color = Color(0.729, 0.698, 0.600)
const C_SAGE: Color = Color(0.600, 0.639, 0.561)
const C_GALV: Color = Color(0.722, 0.749, 0.741)
const C_DARK: Color = Color(0.157, 0.149, 0.141)
const C_ORANGE: Color = Color(0.898, 0.471, 0.122)
const C_TERRA: Color = Color(0.761, 0.361, 0.200)
const C_TERRA_D: Color = Color(0.600, 0.259, 0.122)
const C_HEDGE_D: Color = Color(0.251, 0.451, 0.200)
const C_HEDGE: Color = Color(0.369, 0.600, 0.259)
const C_HEDGE_L: Color = Color(0.471, 0.702, 0.341)
const C_LAMP: Color = Color(0.969, 0.898, 0.631)

# What fills the bays of a curtain-wall grid.
const PANES_GLOW := 0      # opaque glass sheet with a night-glow plate
const PANES_RECESS := 1    # true pane over a lit, furnished recess room
const PANES_NONE := 2      # no pane: the louvres behind show through


# Outer entrance, centred over the 7.28 m opening between the existing posts.
# Its lower corners clear 4.4 m. Both service drives remain outside the sign.
func gateway(b: RefCounted, fine: RefCounted) -> void:
	for s: int in [-1, 1]:
		var x := s*3.64
		b.box(Vector3(x, 4.56, 8.04), Vector3(.18, 3.28, .18), C_TRIM_INK)
		b.box(Vector3(x, 6.21, 8.04), Vector3(.225, .075, .22), C_GALV)
		for h: float in [4.69, 5.87]:
			b.box(Vector3(x, h, 8.04), Vector3(.224, .145, .214), C_PLINTH)
			fine.box(Vector3(x, h, 8.164), Vector3(.063, .063, .043), C_GALV)
	# A closed bent steel fascia with a rolled, dark edge and a painted face.
	for i in 36:
		var a := arch((i-18)*.2)
		var d := arch((i-17)*.2)
		var top := Vector3.UP*1.74
		var back := Vector3.FORWARD*.16
		b.face(a, d, d+top, C_TRIM_INK, a+top)
		b.face(d+back, a+back, a+top+back, C_TRIM_INK, d+top+back)
		b.face(a+top, d+top, d+top+back, C_WALL, a+top+back)
		b.face(d, a, a+back, C_PLINTH, d+back)
		var edge := Vector3(0, .064, .012)
		var paint := Vector3.UP*1.612
		b.face(a+edge, d+edge, d+edge+paint, C_SIGN_BG, a+edge+paint)
		var rear := Vector3(0, .064, -.172)
		b.face(d+rear, a+rear, a+rear+paint, C_SIGN_BG, d+rear+paint)
	for direction: int in [-1, 1]:
		_curved_type(b, "SPRINGFIELD", 4.86, 1.245, .605, direction)
		_curved_type(b, "NUCLEAR POWER PLANT", 6.52, .49, .447, direction)

	# Same street bays as Grounds._works. Leave gaps at the drain and booth.
	for bay: Vector2 in [Vector2(-22.28, -16.49), Vector2(-14.61, -3.91),
			Vector2(3.91, 5.13), Vector2(8.87, 19.43), Vector2(29.32, 32.48)]:
		_chain_link(fine, bay.x, bay.y)


func arch(x: float) -> Vector3:
	return Vector3(x, 5.62-.092*x*x, 8.12)


# Shape whole lines first to keep the font's spacing, then bend their vertices.
func _curved_type(b: RefCounted, words: String, width: float, y: float, height: float, direction: int) -> void:
	var text := TextMesh.new()
	text.font = ThemeDB.fallback_font
	text.font_size = 64
	text.depth = 0
	text.curve_step = 1.5
	text.text = words
	var bounds := text.get_aabb()
	var points := text.get_faces()
	for i in points.size():
		var offset := points[i] - bounds.get_center()
		var p := arch(direction*offset.x*width/bounds.size.x)
		p.y += y + offset.y*height/bounds.size.y
		p.z += direction*.107-.08
		points[i] = p
	for i in range(0, points.size(), 3):
		b.face(points[i], points[i+2], points[i+1], C_SIGN_INK)


# Long clipped diagonals instead of a separate mesh for every opening.
func _chain_link(b: RefCounted, start: float, end: float) -> void:
	var steps := ceili((end-start+1.45)/.236)
	for i in steps:
		var x := start-1.45+i*.236
		var a := maxf(x, start)
		var d := minf(x+1.45, end)
		if d <= a:
			continue
		for s: int in [-1, 1]:
			var y := .21 if s > 0 else 2.31
			var z := 8.264+s*.006
			var rise := s*2.1/1.45
			_strand(b, Vector3(a, y+(a-x)*rise, z), Vector3(d, y+(d-x)*rise, z), .011)
	# Coil tilted along the run so its loops read from the street as well as
	# along the fence. Stagger the twisted ends on alternating turns.
	var loops := maxi(2, roundi((end-start)/.5))
	var previous := Vector3(start, 2.515, 8.22)
	for i in range(1, loops*12+1):
		var t := i*TAU/12
		var here := Vector3(lerpf(start, end, i/(loops*12.0))+.163*sin(t),
				2.759-.244*cos(t), 8.22+.206*sin(t))
		_strand(b, previous, here, .022)
		if i%12 == 6:
			var tip := Vector3(.045, .062, .014 if i%24 == 6 else -.014)
			_strand(b, here-tip, here+tip, .019)
			tip.x = -tip.x
			_strand(b, here-tip, here+tip, .019)
		previous = here


func _strand(b: RefCounted, a: Vector3, d: Vector3, width: float) -> void:
	var r := (d-a).cross(Vector3.BACK).normalized()*width*.5
	b.face(a+r, d+r, d-r, C_TRIM_INK, a-r)
	b.face(a-r, d-r, d+r, C_PLINTH, a+r)


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half: float = w * 0.5
	_ground(shell, detail, lights, half, h)
	_portico(shell, detail, lights)
	_upper(shell, detail, lights, h)
	_rooftop(shell, detail)


# ---------------------------------------------------------------- ground floor

func _ground(shell: RefCounted, detail: RefCounted, lights: Node, half: float, h: float) -> void:
	# Base wall with the clear door cutout, and a true lobby window cut through
	# every layer on each side: the two bays nearest the door, from the 1.0 m
	# sill rail up to the 3.19 mid rail, matching the room spec's window cuts.
	var bw: float = (half - 0.78 - 2.55) / 8.0
	var win0 := 2.55
	var win1: float = 2.55 + bw * 2.0
	for s: float in [-1.0, 1.0]:
		_wall_col(shell, s * half, s * win1, 0.0, h)
		_wall_col(shell, s * win1, s * win0, 0.0, 1.0)
		_wall_col(shell, s * win1, s * win0, 3.12, h)
		_wall_col(shell, s * win0, s * 1.0, 0.0, h)
	_slab(shell, Vector3(-1.0, 2.309, -0.058), Vector3(1.0, h, 0.02), C_WALL)
	# Blue corner pilasters, full height. They stop short of z 0.115 so the
	# scene's gutter downpipe at x -15.615, z 0.185 keeps its clearance.
	_slab(shell, Vector3(-half, 0.0, -0.04), Vector3(-half + 0.78, h, 0.10), C_WALL2)
	_slab(shell, Vector3(half - 0.78, 0.0, -0.04), Vector3(half, h, 0.10), C_WALL2)
	# Plinth, broken at the entrance, and the trim band with its ink shadow line.
	_slab(shell, Vector3(-half + 0.78, 0.0, -0.04), Vector3(-1.30, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(1.30, 0.0, -0.04), Vector3(half - 0.78, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(-half + 0.78, h - 0.30, -0.04), Vector3(half - 0.78, h, 0.10), C_TRIM)
	_slab(detail, Vector3(-half + 0.78, h - 0.36, -0.04), Vector3(half - 0.78, h - 0.30, 0.085), C_TRIM_INK)
	# Curtain-wall grids either side of the entrance bay, one mid rail each.
	# The bays over the lobby window cuts carry clear glass, not glow plates.
	var mids: PackedFloat32Array = PackedFloat32Array([3.19])
	_grid(shell, detail, lights, -half + 0.78, -2.55, 1.00, h - 0.50, 8, mids, C_GLASS, PANES_GLOW, Vector2(-win1, -win0))
	_grid(shell, detail, lights, 2.55, half - 0.78, 1.00, h - 0.50, 8, mids, C_GLASS, PANES_GLOW, Vector2(win0, win1))
	for s: float in [-1.0, 1.0]:
		_lobby_window(shell, detail, lights, s, win0, win1, bw)
	# Wall sconces between the pylons and the glass; the planters moved out
	# past the true glass so neither hedge stands in a lobby view.
	for s: float in [-1.0, 1.0]:
		_slab(detail, Vector3(s * 2.32 - 0.12, 2.62, 0.0), Vector3(s * 2.32 + 0.12, 3.10, 0.14), C_BRONZE)
		detail.panel(s * 2.32, 2.86, 0.147, 0.16, 0.40, C_LAMP)
		_planter(detail, s * (win1 + 0.78))
	# A small security camera housing high over the entrance (above 2.5 m).
	_slab(detail, Vector3(-0.11, 4.25, 0.0), Vector3(0.11, 4.45, 0.18), C_DARK)
	detail.panel(0.0, 4.35, 0.187, 0.12, 0.12, C_MULL)


func _wall_col(shell: RefCounted, xa: float, xb: float, y0: float, y1: float) -> void:
	_slab(shell, Vector3(minf(xa, xb), y0, -0.058), Vector3(maxf(xa, xb), y1, 0.02), C_WALL)


# One true lobby window: a dark lining runs from just shy of the room's own
# cut out past the glass line, so the reveal has depth from both sides. The
# grid's rails and mullions stay as the outside trim; the lining shows inside.
func _lobby_window(shell: RefCounted, detail: RefCounted, lights: Node, s: float, win0: float, win1: float, bw: float) -> void:
	var xa: float = minf(s * win0, s * win1)
	var xb: float = maxf(s * win0, s * win1)
	_slab(detail, Vector3(xa - 0.002, 0.998, -0.055), Vector3(xb + 0.002, 1.053, 0.09), C_MULL)
	_slab(detail, Vector3(xa - 0.002, 3.067, -0.055), Vector3(xb + 0.002, 3.122, 0.09), C_MULL)
	_slab(detail, Vector3(xa - 0.002, 1.053, -0.055), Vector3(xa + 0.053, 3.067, 0.09), C_MULL)
	_slab(detail, Vector3(xb - 0.053, 1.053, -0.055), Vector3(xb + 0.002, 3.067, 0.09), C_MULL)
	for i in 2:
		lights.clear(shell.frame, s * (win0 + bw * (float(i) + 0.5)), 2.06, bw, 2.12, 0.055)


func _planter(detail: RefCounted, cx: float) -> void:
	# Tactile prop at hand height, inside the 1.2 m apron, clear of x -1..1.
	_slab(detail, Vector3(cx - 0.50, 0.0, 0.22), Vector3(cx + 0.50, 0.50, 1.06), C_TERRA)
	_slab(detail, Vector3(cx - 0.54, 0.50, 0.18), Vector3(cx + 0.54, 0.60, 1.10), C_TERRA_D)
	_slab(detail, Vector3(cx - 0.42, 0.60, 0.30), Vector3(cx + 0.42, 0.95, 0.98), C_HEDGE_D)
	_slab(detail, Vector3(cx - 0.30, 0.95, 0.42), Vector3(cx + 0.30, 1.22, 0.86), C_HEDGE)
	_slab(detail, Vector3(cx - 0.15, 1.22, 0.50), Vector3(cx + 0.15, 1.34, 0.74), C_HEDGE_L)


# ------------------------------------------------------------------- portico

func _portico(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	# Bronze jambs and pylons flank the doorway; nothing enters x -1..1.
	for s: float in [-1.0, 1.0]:
		_slab(shell, Vector3(s * 1.15 - 0.13, 0.0, -0.018), Vector3(s * 1.15 + 0.13, 2.62, 0.30), C_PORT2)
		_slab(detail, Vector3(s * 1.17 - 0.17, 0.006, -0.013), Vector3(s * 1.17 + 0.17, 0.38, 0.33), C_PORT_D)
		_slab(shell, Vector3(s * 1.725 - 0.375, 0.0, -0.018), Vector3(s * 1.725 + 0.375, 3.10, 0.75), C_PORT2)
		_slab(detail, Vector3(s * 1.725 - 0.43, 0.006, -0.013), Vector3(s * 1.725 + 0.43, 0.34, 0.79), C_PORT_D)
	# Rounded crown over the door, stepped slabs lightening upward. The dark
	# strip's underside is 2.56, keeping the 2.5 m clearance over the doorway.
	_slab(detail, Vector3(-2.2, 2.56, -0.018), Vector3(2.2, 2.62, 0.74), C_PORT_D)
	_slab(shell, Vector3(-2.2, 2.62, -0.018), Vector3(2.2, 3.12, 0.78), C_PORT)
	_slab(shell, Vector3(-2.02, 3.12, -0.018), Vector3(2.02, 3.38, 0.745), Color(0.839, 0.494, 0.184))
	_slab(shell, Vector3(-1.78, 3.38, -0.018), Vector3(1.78, 3.60, 0.71), Color(0.871, 0.533, 0.220))
	_slab(shell, Vector3(-1.46, 3.60, -0.018), Vector3(1.46, 3.77, 0.675), Color(0.902, 0.573, 0.255))
	_slab(shell, Vector3(-1.02, 3.77, -0.018), Vector3(1.02, 3.88, 0.64), Color(0.933, 0.612, 0.290))
	detail.lettering("ADMINISTRATION", Vector3(0.0, 2.87, 0.792), 2.70, 0.26, C_CREAM_LT)
	detail.lettering("100", Vector3(0.0, 3.49, 0.722), 0.42, 0.16, C_CREAM_LT)
	# Wayfinding on the left pylon, a dark sign so its letters glow at night.
	_slab(detail, Vector3(-2.04, 1.90, 0.75), Vector3(-1.41, 2.52, 0.79), C_BOARD_G)
	detail.lettering("SECTOR", Vector3(-1.725, 2.36, 0.802), 0.50, 0.15, C_CREAM_LT)
	detail.lettering("7G", Vector3(-1.725, 2.14, 0.802), 0.26, 0.20, C_CREAM_LT)
	detail.lettering("VIA LOBBY", Vector3(-1.725, 1.97, 0.802), 0.50, 0.09, C_CREAM_LT)
	lights.luminous(detail.frame, "SECTOR", Vector3(-1.725, 2.36, .807), .50, .15, C_CREAM_LT)
	lights.luminous(detail.frame, "7G", Vector3(-1.725, 2.14, .807), .26, .20, C_CREAM_LT)
	lights.luminous(detail.frame, "VIA LOBBY", Vector3(-1.725, 1.97, .807), .50, .09, C_CREAM_LT)
	# Bronze visitors' plaque on the right pylon, at hand height.
	_slab(detail, Vector3(1.41, 1.25, 0.75), Vector3(2.04, 1.78, 0.785), C_BRONZE)
	detail.lettering("VISITORS", Vector3(1.725, 1.62, 0.797), 0.50, 0.11, C_CREAM_LT)
	detail.lettering("REPORT TO", Vector3(1.725, 1.47, 0.797), 0.44, 0.08, C_CREAM_LT)
	detail.lettering("LOBBY", Vector3(1.725, 1.345, 0.797), 0.30, 0.08, C_CREAM_LT)


func _upper(shell: RefCounted, detail: RefCounted, lights: Node, h: float) -> void:
	var s2y0: float = h + .012           # Seat in the slab above the room ceiling.
	var s2y1: float = h + 3.35        # 9.15
	var s3y1: float = 12.0
	# Storey 2 shell: front, sides, rear, roof slab. The block is hollow, so
	# the existing lower roof and its vents sit untouched inside it. Each wall
	# is slotted open behind its glass line, where the lit recess rooms sit.
	_slotted(shell, Vector3(-15.1, s2y0, -0.67), Vector3(15.1, s2y1, -0.42), 6.35, 8.62, -14.2, 14.2)
	_slotted(shell, Vector3(-15.1, s2y0, -30.0), Vector3(-14.85, s2y1, -0.42), 6.9, 8.4, -29.1, -1.1)
	_slotted(shell, Vector3(14.85, s2y0, -30.0), Vector3(15.1, s2y1, -0.42), 6.9, 8.4, -29.32, -1.32)
	_slotted(shell, Vector3(-14.85, s2y0, -30.0), Vector3(14.85, s2y1, -29.75), 6.9, 8.4, -14.0, 14.0)
	_slab(shell, Vector3(-15.1, s2y1, -30.0), Vector3(15.1, s2y1 + 0.15, -0.42), C_ROOF)
	# Storey 2 parapet with coping, pieces trimmed so no coplanar tops meet.
	_slab(shell, Vector3(-15.1, 9.30, -0.72), Vector3(15.1, 9.66, -0.42), C_WALL2)
	_slab(detail, Vector3(-15.16, 9.66, -0.78), Vector3(15.16, 9.74, -0.36), C_TRIM)
	for s: float in [-1.0, 1.0]:
		_slab(shell, Vector3(s * 14.95 - 0.15, 9.30, -30.0), Vector3(s * 14.95 + 0.15, 9.66, -0.80), C_WALL2)
		_slab(detail, Vector3(s * 14.95 - 0.21, 9.66, -30.06), Vector3(s * 14.95 + 0.21, 9.74, -0.80), C_TRIM)
	_slab(shell, Vector3(-14.74, 9.30, -30.0), Vector3(14.74, 9.66, -29.70), C_WALL2)
	_slab(detail, Vector3(-14.70, 9.66, -30.06), Vector3(14.70, 9.74, -29.64), C_TRIM)
	# Storey 3 shell, stepped back and in, standing on the storey 2 roof slab.
	# Its front stays solid behind the louvre band; the other walls are slotted.
	_slab(shell, Vector3(-13.5, s2y1, -1.40), Vector3(13.5, s3y1, -1.15), C_WALL2)
	_slotted(shell, Vector3(-13.5, s2y1, -28.6), Vector3(-13.25, s3y1, -1.40), 9.95, 11.3, -27.7, -2.1)
	_slotted(shell, Vector3(13.25, s2y1, -28.6), Vector3(13.5, s3y1, -1.40), 9.95, 11.3, -27.65, -2.05)
	_slotted(shell, Vector3(-13.25, s2y1, -28.6), Vector3(13.25, s3y1, -28.35), 9.95, 11.3, -12.4, 12.4)
	_slab(shell, Vector3(-13.5, s3y1, -28.6), Vector3(13.5, s3y1 + 0.15, -1.15), C_ROOF)
	_slab(shell, Vector3(-13.5, 12.15, -1.45), Vector3(13.5, 12.48, -1.15), C_WALL2)
	_slab(detail, Vector3(-13.56, 12.48, -1.51), Vector3(13.56, 12.56, -1.09), C_TRIM)
	for s: float in [-1.0, 1.0]:
		_slab(shell, Vector3(s * 13.35 - 0.15, 12.15, -28.6), Vector3(s * 13.35 + 0.15, 12.48, -1.53), C_WALL2)
		_slab(detail, Vector3(s * 13.35 - 0.21, 12.48, -28.66), Vector3(s * 13.35 + 0.21, 12.56, -1.53), C_TRIM)
	_slab(shell, Vector3(-13.14, 12.15, -28.6), Vector3(13.14, 12.48, -28.30), C_WALL2)
	_slab(detail, Vector3(-13.10, 12.48, -28.66), Vector3(13.10, 12.56, -28.24), C_TRIM)
	# Small vents on the visible front strip of the storey 2 roof.
	for s: float in [-1.0, 1.0]:
		_slab(detail, Vector3(s * 6.0 - 0.25, 9.30, -0.98), Vector3(s * 6.0 + 0.25, 9.72, -0.56), C_SAGE)
		_slab(detail, Vector3(s * 6.0 - 0.31, 9.72, -1.04), Vector3(s * 6.0 + 0.31, 9.80, -0.50), C_DARK)
	# Storey 2 street front: full curtain-wall grid of true recess rooms with
	# the big graphic atom riding in front of the glass.
	_face_front(shell, detail, lights, -0.42, 15.1, 14.2, 6.35, 8.62, 14, s2y0, s2y1, PANES_RECESS)
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	shell.frame = ss * Transform3D(Basis(), Vector3(0.0, 0.0, -0.42))
	detail.frame = sd * Transform3D(Basis(), Vector3(0.0, 0.0, -0.42))
	_atom(detail, Vector3(0.0, 7.55, 0.125), 1.05, Color(0.078, 0.231, 0.290), C_ORANGE)
	shell.frame = ss
	detail.frame = sd
	# High ventilation band: bare mullions over the dark louvres, no glazing.
	_face_front(shell, detail, lights, -1.15, 13.5, 12.6, 9.72, 10.78, 12, s2y1, s3y1, PANES_NONE)
	shell.frame = ss * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	detail.frame = sd * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	for bay in 12:
		var x := (bay-5.5)*2.1
		shell.panel(x, 11.25, .022, 1.79, .53, C_TRIM_INK)
		for slat in 4:
			detail.box(Vector3(x, 11.05+slat*.13, .068), Vector3(1.79, .056, .12), C_WALL)
	shell.frame = ss
	detail.frame = sd
	# Ribbon windows along both sides and the rear of each added storey.
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(15.1, 0.0, -0.42)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-15.1, 0.0, -30.0)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -30.0)), -14.0, 14.0, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(13.5, 0.0, -1.15)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-13.5, 0.0, -28.6)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -28.6)), -12.4, 12.4, 9.95, 11.3, 8)


func _face_front(shell: RefCounted, detail: RefCounted, lights: Node, zf: float, hw: float, gw: float, gy0: float, gy1: float, bays: int, by0: float, by1: float, mode: int) -> void:
	# One upper-storey street face: base and head bands, corner piers, grid.
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	var t: Transform3D = Transform3D(Basis(), Vector3(0.0, 0.0, zf))
	shell.frame = ss * t
	detail.frame = sd * t
	_slab(shell, Vector3(-hw, by0, -0.04), Vector3(hw, by0 + 0.55, 0.07), C_TRIM)
	_slab(shell, Vector3(-hw, by1 - 0.33, -0.04), Vector3(hw, by1, 0.07), C_TRIM)
	_slab(detail, Vector3(-gw, by1 - 0.39, -0.04), Vector3(gw, by1 - 0.33, 0.074), C_TRIM_INK)
	_slab(shell, Vector3(-hw, by0, -0.04), Vector3(-gw, by1, 0.078), C_WALL2)
	_slab(shell, Vector3(gw, by0, -0.04), Vector3(hw, by1, 0.078), C_WALL2)
	_grid(shell, detail, lights, -gw, gw, gy0, gy1, bays, PackedFloat32Array(), C_GLASS2, mode)
	shell.frame = ss
	detail.frame = sd


func _ribbon(shell: RefCounted, detail: RefCounted, lights: Node, t: Transform3D, a0: float, a1: float, y0: float, y1: float, bays: int) -> void:
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	shell.frame = ss * t
	detail.frame = sd * t
	_slab(detail, Vector3(a0 - 0.3, y0 - 0.42, 0.0), Vector3(a1 + 0.3, y0 - 0.14, 0.05), C_TRIM)
	_grid(shell, detail, lights, a0, a1, y0, y1, bays, PackedFloat32Array(), C_GLASS2, PANES_RECESS)
	shell.frame = ss
	detail.frame = sd


# A storey wall with its glass slot cut out: a band below, a band above, and
# the two solid ends past the first and last bay. a0..a1 runs along whichever
# of x or z is the wall's long axis.
func _slotted(shell: RefCounted, lo: Vector3, hi: Vector3, y0: float, y1: float, a0: float, a1: float) -> void:
	_slab(shell, lo, Vector3(hi.x, y0, hi.z), C_WALL2)
	_slab(shell, Vector3(lo.x, y1, lo.z), hi, C_WALL2)
	if hi.x - lo.x > hi.z - lo.z:
		_slab(shell, Vector3(lo.x, y0, lo.z), Vector3(a0, y1, hi.z), C_WALL2)
		_slab(shell, Vector3(a1, y0, lo.z), Vector3(hi.x, y1, hi.z), C_WALL2)
	else:
		_slab(shell, Vector3(lo.x, y0, lo.z), Vector3(hi.x, y1, a0), C_WALL2)
		_slab(shell, Vector3(lo.x, y0, a1), Vector3(hi.x, y1, hi.z), C_WALL2)


# ------------------------------------------------------------------- rooftop

func _rooftop(shell: RefCounted, detail: RefCounted) -> void:
	# Equipment stands well back from the parapets but shows over them from
	# the street, which sells the "big works" silhouette.
	_slab(shell, Vector3(-3.6, 12.15, -6.0), Vector3(-0.8, 13.7, -3.2), C_WALL2)
	_slab(detail, Vector3(-3.7, 13.7, -6.1), Vector3(-0.7, 13.85, -3.1), C_TRIM)
	detail.panel(-2.2, 12.85, -3.193, 0.85, 1.40, C_DARK)
	_slab(shell, Vector3(2.2, 12.15, -5.2), Vector3(4.9, 13.3, -3.3), C_SAGE)
	_slab(detail, Vector3(2.35, 13.3, -5.05), Vector3(4.75, 13.34, -3.45), C_DARK)
	detail.panel(3.55, 12.70, -3.293, 2.20, 0.75, C_DARK)
	_slab(shell, Vector3(5.8, 12.15, -5.0), Vector3(7.6, 13.0, -3.5), C_SAGE)
	_slab(detail, Vector3(5.95, 13.0, -4.85), Vector3(7.45, 13.04, -3.65), C_DARK)
	_slab(detail, Vector3(-0.8, 12.45, -4.6), Vector3(2.2, 12.95, -4.0), C_GALV)
	for s: float in [0.0, 0.9]:
		_slab(shell, Vector3(9.15 + s, 12.15, -4.45), Vector3(9.65 + s, 14.2, -3.95), C_GALV)
		_slab(detail, Vector3(9.13 + s, 13.55, -4.47), Vector3(9.67 + s, 13.8, -3.93), C_ORANGE)
		_slab(detail, Vector3(9.07 + s, 14.2, -4.53), Vector3(9.73 + s, 14.32, -3.87), C_DARK)


# ------------------------------------------------------------------- helpers

func _slab(b: RefCounted, lo: Vector3, hi: Vector3, tint: Color) -> void:
	b.box((lo + hi) * 0.5, hi - lo, tint)


func _grid(shell: RefCounted, detail: RefCounted, lights: Node, x0: float, x1: float, y0: float, y1: float, bays: int, mids: PackedFloat32Array, pane: Color, mode: int, cut := Vector2(1.0, -1.0)) -> void:
	# A curtain-wall bay grid in the current frame: glass sheets at z 0.055
	# (the plane the night-glow helper expects), mullions and rails in front
	# at z 0.088 so no layer sits closer than 0.007 m to another. Panes whose
	# centre falls in cut.x..cut.y on the lowest course are clear glass over
	# the room's matching window cut; PANES_RECESS swaps every pane for a lit
	# recess room; PANES_NONE leaves only the mullions and rails.
	var bw: float = (x1 - x0) / float(bays)
	_slab(detail, Vector3(x0 - 0.07, y0 - 0.14, -0.06), Vector3(x1 + 0.07, y0, 0.088), C_MULL)
	_slab(detail, Vector3(x0 - 0.07, y1, -0.06), Vector3(x1 + 0.07, y1 + 0.14, 0.088), C_MULL)
	for m: float in mids:
		_slab(detail, Vector3(x0, m - 0.07, -0.06), Vector3(x1, m + 0.07, 0.088), C_MULL)
	for i: int in range(bays + 1):
		var vx: float = x0 + bw * float(i)
		_slab(detail, Vector3(vx - 0.07, y0 - 0.14, -0.06), Vector3(vx + 0.07, y1 + 0.14, 0.088), C_MULL)
	var edges: Array[float] = [y0]
	for m: float in mids:
		edges.append(m - 0.07)
		edges.append(m + 0.07)
	edges.append(y1)
	for i: int in range(bays):
		var cx: float = x0 + bw * (float(i) + 0.5)
		for r: int in range(0, edges.size(), 2):
			var ry0: float = edges[r]
			var ry1: float = edges[r + 1]
			var cy: float = (ry0 + ry1) * 0.5
			if mode == PANES_NONE:
				continue
			if mode == PANES_RECESS:
				lights.recess(shell.frame, cx, cy, bw, ry1 - ry0, 0.055, 0.85)
				continue
			if r == 0 and cx > cut.x and cx < cut.y:
				continue    # the clear pane and its lining come with the window
			shell.panel(cx, cy, 0.055, bw, ry1 - ry0, pane)
			if mode == PANES_GLOW:
				lights.glass(shell.frame, cx, cy, bw - 0.2, ry1 - ry0 - 0.1)
			if i % 3 == 1 and r == edges.size() - 2:
				_glint(detail, cx, cy, 0.062, bw, ry1 - ry0)


func _glint(b: RefCounted, cx: float, cy: float, z: float, w: float, h: float) -> void:
	# Two diagonal cartoon highlight stripes laid over a pane.
	for k: int in range(2):
		var sw: float = w * (0.13 if k == 0 else 0.065)
		var run: float = w * 0.30
		var xb: float = cx - w * 0.18 + float(k) * w * 0.26
		var a: Vector3 = Vector3(xb, cy - h * 0.42, z)
		var bb: Vector3 = Vector3(xb + sw, cy - h * 0.42, z)
		var c: Vector3 = Vector3(xb + sw - run, cy + h * 0.42, z)
		var d: Vector3 = Vector3(xb - run, cy + h * 0.42, z)
		b.face(a, bb, c, C_GLINT, d)


func _atom(b: RefCounted, c: Vector3, r: float, ink: Color, core: Color) -> void:
	# Graphic atom: three tilted elliptical orbits, a nucleus, three electrons.
	for k: int in range(3):
		_ring(b, c, r, r * 0.38, PI * float(k) / 3.0, r * 0.085, ink)
	b.box(c, Vector3(r * 0.34, r * 0.34, r * 0.10), core)
	for k: int in range(3):
		var rot: float = PI * float(k) / 3.0
		var a: float = 0.8 + 2.1 * float(k)
		var ex: float = r * cos(a)
		var ey: float = r * 0.38 * sin(a)
		var p: Vector3 = c + Vector3(cos(rot) * ex - sin(rot) * ey, sin(rot) * ex + cos(rot) * ey, 0.0)
		b.box(p, Vector3(r * 0.14, r * 0.14, r * 0.08), core)


func _ring(b: RefCounted, c: Vector3, rx: float, ry: float, rot: float, thick: float, tint: Color) -> void:
	var segs: int = 20
	var co: float = cos(rot)
	var si: float = sin(rot)
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var o0: Vector3 = _epoint(c, rx, ry, a0, thick * 0.5, co, si)
		var o1: Vector3 = _epoint(c, rx, ry, a1, thick * 0.5, co, si)
		var i1: Vector3 = _epoint(c, rx, ry, a1, -thick * 0.5, co, si)
		var i0: Vector3 = _epoint(c, rx, ry, a0, -thick * 0.5, co, si)
		b.face(o0, o1, i1, tint, i0)


func _epoint(c: Vector3, rx: float, ry: float, a: float, off: float, co: float, si: float) -> Vector3:
	var ex: float = (rx + off) * cos(a)
	var ey: float = (ry + off) * sin(a)
	return c + Vector3(co * ex - si * ey, si * ex + co * ey, 0.0)
