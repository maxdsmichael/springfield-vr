# The power plant's administrative wing: street-facing front plus two stepped
# upper storeys (sides, rear and roof included). Sheer sky-blue curtain-wall
# grids in black steel mullions, cream trim, a bronze rounded portico with a
# graphic atom, rooftop equipment, and legible original signage.
# Frame convention: x right from the door's centre, y up from the floor,
# z out toward the street. The doorway x -1..1, y 0..2.30 stays unobstructed,
# nothing protrudes lower than y 2.5 over it, and nothing stands past z 1.2.
extends RefCounted

const C_WALL: Color = Color(0.937, 0.878, 0.737)
const C_WALL2: Color = Color(0.906, 0.839, 0.690)
const C_TRIM: Color = Color(0.851, 0.761, 0.580)
const C_TRIM_INK: Color = Color(0.420, 0.341, 0.220)
const C_PLINTH: Color = Color(0.561, 0.502, 0.420)
const C_GLASS: Color = Color(0.451, 0.792, 0.929)
const C_GLASS2: Color = Color(0.361, 0.710, 0.890)
const C_GLINT: Color = Color(0.839, 0.949, 0.980)
const C_MULL: Color = Color(0.125, 0.115, 0.105)
const C_PORT: Color = Color(0.808, 0.455, 0.153)
const C_PORT2: Color = Color(0.722, 0.400, 0.141)
const C_PORT_D: Color = Color(0.478, 0.235, 0.071)
const C_SIGN_BG: Color = Color(0.961, 0.925, 0.820)
const C_SIGN_INK: Color = Color(0.129, 0.302, 0.192)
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


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var half: float = w * 0.5
	_ground(shell, detail, lights, half, h)
	_portico(shell, detail, lights)
	_signs(shell, detail, lights)
	_upper(shell, detail, lights, h)
	_rooftop(shell, detail)


# ---------------------------------------------------------------- ground floor

func _ground(shell: RefCounted, detail: RefCounted, lights: Node, half: float, h: float) -> void:
	# Base wall with the clear door cutout: two full-height slabs and a header.
	_slab(shell, Vector3(-half, 0.0, -0.10), Vector3(-1.0, h, 0.02), C_WALL)
	_slab(shell, Vector3(1.0, 0.0, -0.10), Vector3(half, h, 0.02), C_WALL)
	_slab(shell, Vector3(-1.0, 2.30, -0.10), Vector3(1.0, h, 0.02), C_WALL)
	# Cream corner pilasters, full height. They stop short of z 0.115 so the
	# scene's gutter downpipe at x -15.615, z 0.185 keeps its clearance.
	_slab(shell, Vector3(-half, 0.0, -0.04), Vector3(-half + 0.78, h, 0.10), C_WALL2)
	_slab(shell, Vector3(half - 0.78, 0.0, -0.04), Vector3(half, h, 0.10), C_WALL2)
	# Plinth, broken at the entrance, and the trim band with its ink shadow line.
	_slab(shell, Vector3(-half + 0.78, 0.0, -0.04), Vector3(-1.30, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(1.30, 0.0, -0.04), Vector3(half - 0.78, 0.92, 0.10), C_PLINTH)
	_slab(shell, Vector3(-half + 0.78, h - 0.30, -0.04), Vector3(half - 0.78, h, 0.10), C_TRIM)
	_slab(detail, Vector3(-half + 0.78, h - 0.36, -0.04), Vector3(half - 0.78, h - 0.30, 0.085), C_TRIM_INK)
	# Curtain-wall grids either side of the entrance bay, one mid rail each.
	var mids: PackedFloat32Array = PackedFloat32Array([3.19])
	_grid(shell, detail, lights, -half + 0.78, -2.55, 1.00, h - 0.50, 8, mids, C_GLASS, true)
	_grid(shell, detail, lights, 2.55, half - 0.78, 1.00, h - 0.50, 8, mids, C_GLASS, true)
	# Wall sconces on the cream strip between the pylons and the glass.
	for s: float in [-1.0, 1.0]:
		_slab(detail, Vector3(s * 2.32 - 0.12, 2.62, 0.0), Vector3(s * 2.32 + 0.12, 3.10, 0.14), C_BRONZE)
		detail.panel(s * 2.32, 2.86, 0.147, 0.16, 0.40, C_LAMP)
		_planter(detail, s * 3.12)
	# A small security camera housing high over the entrance (above 2.5 m).
	_slab(detail, Vector3(-0.11, 4.25, 0.0), Vector3(0.11, 4.45, 0.18), C_DARK)
	detail.panel(0.0, 4.35, 0.187, 0.12, 0.12, C_MULL)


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
		_slab(shell, Vector3(s * 1.15 - 0.13, 0.0, -0.10), Vector3(s * 1.15 + 0.13, 2.62, 0.30), C_PORT2)
		_slab(detail, Vector3(s * 1.17 - 0.17, 0.0, -0.10), Vector3(s * 1.17 + 0.17, 0.38, 0.33), C_PORT_D)
		_slab(shell, Vector3(s * 1.725 - 0.375, 0.0, -0.10), Vector3(s * 1.725 + 0.375, 3.10, 0.75), C_PORT2)
		_slab(detail, Vector3(s * 1.725 - 0.43, 0.0, -0.10), Vector3(s * 1.725 + 0.43, 0.34, 0.79), C_PORT_D)
	# Rounded crown over the door, stepped slabs lightening upward. The dark
	# strip's underside is 2.56, keeping the 2.5 m clearance over the doorway.
	_slab(detail, Vector3(-2.2, 2.56, -0.10), Vector3(2.2, 2.62, 0.74), C_PORT_D)
	_slab(shell, Vector3(-2.2, 2.62, -0.10), Vector3(2.2, 3.12, 0.78), C_PORT)
	_slab(shell, Vector3(-2.02, 3.12, -0.10), Vector3(2.02, 3.38, 0.745), Color(0.839, 0.494, 0.184))
	_slab(shell, Vector3(-1.78, 3.38, -0.10), Vector3(1.78, 3.60, 0.71), Color(0.871, 0.533, 0.220))
	_slab(shell, Vector3(-1.46, 3.60, -0.10), Vector3(1.46, 3.77, 0.675), Color(0.902, 0.573, 0.255))
	_slab(shell, Vector3(-1.02, 3.77, -0.10), Vector3(1.02, 3.88, 0.64), Color(0.933, 0.612, 0.290))
	detail.lettering("ADMINISTRATION", Vector3(0.0, 2.87, 0.792), 2.70, 0.26, C_CREAM_LT)
	detail.lettering("100", Vector3(0.0, 3.49, 0.722), 0.42, 0.16, C_CREAM_LT)
	# Wayfinding on the left pylon, a dark sign so its letters glow at night.
	_slab(detail, Vector3(-2.04, 1.90, 0.75), Vector3(-1.41, 2.52, 0.79), C_BOARD_G)
	detail.lettering("SECTOR", Vector3(-1.725, 2.36, 0.802), 0.50, 0.15, C_CREAM_LT)
	detail.lettering("7G", Vector3(-1.725, 2.14, 0.802), 0.26, 0.20, C_CREAM_LT)
	detail.lettering("VIA LOBBY", Vector3(-1.725, 1.97, 0.802), 0.50, 0.09, C_CREAM_LT)
	lights.signboard(detail.frame, "SECTOR 7G", -1.725, 2.21, 0.63, 0.62, C_BOARD_G, C_CREAM_LT, 0.79)
	# Bronze visitors' plaque on the right pylon, at hand height.
	_slab(detail, Vector3(1.41, 1.25, 0.75), Vector3(2.04, 1.78, 0.785), C_BRONZE)
	detail.lettering("VISITORS", Vector3(1.725, 1.62, 0.797), 0.50, 0.11, C_CREAM_LT)
	detail.lettering("REPORT TO", Vector3(1.725, 1.47, 0.797), 0.44, 0.08, C_CREAM_LT)
	detail.lettering("LOBBY", Vector3(1.725, 1.345, 0.797), 0.30, 0.08, C_CREAM_LT)


# --------------------------------------------------------------------- signs

func _signs(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	# Main pedestrian-scale board above the portico crown.
	_slab(shell, Vector3(-8.1, 4.62, 0.0), Vector3(8.1, 5.62, 0.12), C_SIGN_BG)
	shell.lettering("SPRINGFIELD NUCLEAR POWER PLANT", Vector3(0.9, 5.12, 0.132), 13.4, 0.52, C_SIGN_INK)
	_atom(detail, Vector3(-7.0, 5.12, 0.132), 0.42, C_SIGN_INK, C_ORANGE)
	lights.signboard(shell.frame, "SPRINGFIELD NUCLEAR POWER PLANT", 0.0, 5.12, 16.2, 1.0, C_SIGN_BG, C_SIGN_INK, 0.12)
	# Dark green border strips keep the board graphic up close.
	_slab(detail, Vector3(-8.1, 4.62, 0.12), Vector3(8.1, 4.70, 0.127), C_SIGN_INK)
	_slab(detail, Vector3(-8.1, 5.54, 0.12), Vector3(8.1, 5.62, 0.127), C_SIGN_INK)
	_slab(detail, Vector3(-8.1, 4.70, 0.12), Vector3(-8.02, 5.54, 0.127), C_SIGN_INK)
	_slab(detail, Vector3(8.02, 4.70, 0.12), Vector3(8.1, 5.54, 0.127), C_SIGN_INK)


# ------------------------------------------------------------- upper storeys

func _upper(shell: RefCounted, detail: RefCounted, lights: Node, h: float) -> void:
	var s2y0: float = h               # 5.8, walls rest on the first-storey ledge
	var s2y1: float = h + 3.35        # 9.15
	var s3y1: float = 12.0
	# Storey 2 shell: front, sides, rear, roof slab. The block is hollow, so
	# the existing lower roof and its vents sit untouched inside it.
	_slab(shell, Vector3(-15.1, s2y0, -0.67), Vector3(15.1, s2y1, -0.42), C_WALL2)
	_slab(shell, Vector3(-15.1, s2y0, -30.0), Vector3(-14.85, s2y1, -0.42), C_WALL2)
	_slab(shell, Vector3(14.85, s2y0, -30.0), Vector3(15.1, s2y1, -0.42), C_WALL2)
	_slab(shell, Vector3(-14.85, s2y0, -30.0), Vector3(14.85, s2y1, -29.75), C_WALL2)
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
	_slab(shell, Vector3(-13.5, s2y1, -1.40), Vector3(13.5, s3y1, -1.15), C_WALL2)
	_slab(shell, Vector3(-13.5, s2y1, -28.6), Vector3(-13.25, s3y1, -1.40), C_WALL2)
	_slab(shell, Vector3(13.25, s2y1, -28.6), Vector3(13.5, s3y1, -1.40), C_WALL2)
	_slab(shell, Vector3(-13.25, s2y1, -28.6), Vector3(13.25, s3y1, -28.35), C_WALL2)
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
	# Storey 2 street front: full curtain-wall grid with the big graphic atom.
	_face_front(shell, detail, lights, -0.42, 15.1, 14.2, 6.35, 8.62, 14, s2y0, s2y1)
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	shell.frame = ss * Transform3D(Basis(), Vector3(0.0, 0.0, -0.42))
	detail.frame = sd * Transform3D(Basis(), Vector3(0.0, 0.0, -0.42))
	_atom(detail, Vector3(0.0, 7.55, 0.125), 1.05, Color(0.078, 0.231, 0.290), C_ORANGE)
	shell.frame = ss
	detail.frame = sd
	# Storey 3 street front: ribbon glass under the skyline fascia sign.
	_face_front(shell, detail, lights, -1.15, 13.5, 12.6, 9.72, 10.78, 12, s2y1, s3y1)
	shell.frame = ss * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	detail.frame = sd * Transform3D(Basis(), Vector3(0.0, 0.0, -1.15))
	_slab(shell, Vector3(-12.9, 10.95, 0.0), Vector3(12.9, 11.62, 0.13), C_SIGN_BG)
	shell.lettering("SPRINGFIELD NUCLEAR POWER PLANT", Vector3(0.0, 11.285, 0.142), 22.5, 0.46, C_SIGN_INK)
	lights.signboard(shell.frame, "SPRINGFIELD NUCLEAR POWER PLANT", 0.0, 11.285, 25.8, 0.67, C_SIGN_BG, C_SIGN_INK, 0.13)
	_slab(detail, Vector3(-12.9, 10.89, 0.0), Vector3(12.9, 10.95, 0.124), C_TRIM_INK)
	shell.frame = ss
	detail.frame = sd
	# Ribbon windows along both sides and the rear of each added storey.
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(15.1, 0.0, -0.42)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-15.1, 0.0, -30.0)), 0.9, 28.9, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -30.0)), -14.0, 14.0, 6.9, 8.4, 9)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(13.5, 0.0, -1.15)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-13.5, 0.0, -28.6)), 0.9, 26.5, 9.95, 11.3, 8)
	_ribbon(shell, detail, lights, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -28.6)), -12.4, 12.4, 9.95, 11.3, 8)


func _face_front(shell: RefCounted, detail: RefCounted, lights: Node, zf: float, hw: float, gw: float, gy0: float, gy1: float, bays: int, by0: float, by1: float) -> void:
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
	_grid(shell, detail, lights, -gw, gw, gy0, gy1, bays, PackedFloat32Array(), C_GLASS2, true)
	shell.frame = ss
	detail.frame = sd


func _ribbon(shell: RefCounted, detail: RefCounted, lights: Node, t: Transform3D, a0: float, a1: float, y0: float, y1: float, bays: int) -> void:
	var ss: Transform3D = shell.frame
	var sd: Transform3D = detail.frame
	shell.frame = ss * t
	detail.frame = sd * t
	_slab(detail, Vector3(a0 - 0.3, y0 - 0.42, 0.0), Vector3(a1 + 0.3, y0 - 0.14, 0.05), C_TRIM)
	_grid(shell, detail, lights, a0, a1, y0, y1, bays, PackedFloat32Array(), C_GLASS2, false)
	shell.frame = ss
	detail.frame = sd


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


func _grid(shell: RefCounted, detail: RefCounted, lights: Node, x0: float, x1: float, y0: float, y1: float, bays: int, mids: PackedFloat32Array, pane: Color, glow: bool) -> void:
	# A curtain-wall bay grid in the current frame: glass sheets at z 0.055
	# (the plane the night-glow helper expects), mullions and rails in front
	# at z 0.088 so no layer sits closer than 0.007 m to another.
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
			shell.panel(cx, cy, 0.055, bw, ry1 - ry0, pane)
			if glow:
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
