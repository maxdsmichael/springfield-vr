extends RefCounted
## Burns's hilltop manor, street front. Replaces the default facade entirely.
## Palatial golden stone, slate-green and verdigris metal, dark iron glazing.
## x is right from the doorway centre, y up from the floor, +z toward the street.
## The doorway x -1..1 up to y 2.30 stays open; nothing below 2.30 projects
## past 0.55 m, and the centre walkway x -1.3..1.3 keeps its floor clear.

const STONE: Color = Color(0.906, 0.769, 0.471)
const STONE_LIGHT: Color = Color(0.965, 0.878, 0.639)
const STONE_SHADE: Color = Color(0.788, 0.627, 0.333)
const STONE_DEEP: Color = Color(0.620, 0.471, 0.243)
const PLINTH: Color = Color(0.729, 0.561, 0.302)
const PLINTH_DARK: Color = Color(0.557, 0.408, 0.212)
const SLATE: Color = Color(0.337, 0.494, 0.408)
const SLATE_DARK: Color = Color(0.255, 0.388, 0.318)
const VERDIGRIS: Color = Color(0.420, 0.712, 0.616)
const IRON: Color = Color(0.173, 0.161, 0.188)
const INK: Color = Color(0.102, 0.063, 0.063)
const CLEAR := Color(.55,.79,.9,.12)
# The wall is 60 mm thick, with the shell 5 mm outside its outer face.
const PANE := -.035
const BAYS := [-6.9,-3.1,3.1,6.9]
const GOLD: Color = Color(0.949, 0.788, 0.298)
const CARTOUCHE: Color = Color(0.153, 0.271, 0.216)
const SHADOW: Color = Color(0.471, 0.345, 0.180)
var _holes: Array[Rect2] = []


func build(shell: RefCounted, detail: RefCounted, lights: Node, w: float, h: float) -> void:
	var hw: float = w * 0.5
	_base_wall(shell, detail, hw, h)
	_entrance(shell, detail, lights, h)
	_portico(shell, detail, lights)
	for cx: float in BAYS:
		_french_window(shell, detail, lights, cx)
		_upper_window(shell, detail, lights, cx)
	_oculus(shell, detail, lights, -2.05)
	_oculus(shell, detail, lights, 2.05)
	_relief(shell, detail, -5.6)
	_relief(shell, detail, 5.6)
	_cornice(shell, detail, hw, h)
	_balustrade(shell, detail)
	_turret(shell, detail, -9.3)
	_turret(shell, detail, 9.3)
	_quoins(detail, hw)


# The window cuts follow the spec. Both hall bays clear the partitions,
# and the outer pair clear the china rack and the library wall grille.
func _base_wall(shell: RefCounted, detail: RefCounted, hw: float, h: float) -> void:
	_holes = [Rect2(-1,0,2,2.3), Rect2(-.8,2.41,1.6,.8)]
	for x: float in BAYS:
		_holes.append(Rect2(x-.60,.56,1.20,2.94))
		_holes.append(Rect2(x-.42,3.90,.84,1.12))
	for x: float in [-2.05,2.05]:
		_holes.append(Rect2(x-.24,4.61,.48,.48))
	shell.pierced(0,h*.5,0,hw*2,h,STONE,_holes)
	# Rusticated plinth with a lighter cap, in bays between the French
	# windows so the band never crosses their glass.
	var bays: Array[float] = [1.39, 2.30, 3.90, 6.10, 7.70, hw]
	for s: float in [-1.0, 1.0]:
		for b: int in 3:
			var bx0: float = bays[b * 2]
			var bx1: float = bays[b * 2 + 1]
			var px: float = s * (bx0 + bx1) * 0.5
			shell.box(Vector3(px, 0.42, 0.005), Vector3(bx1 - bx0, 0.84, 0.09), PLINTH)
			shell.box(Vector3(px, 0.895, 0.018), Vector3(bx1 - bx0, 0.11, 0.124), STONE_LIGHT)
			# Drafted masonry joints: two dark courses and one vertical a bay.
			var j0: float = minf(s * (bx0 + 0.08), s * (bx1 - 0.08))
			var j1: float = maxf(s * (bx0 + 0.08), s * (bx1 - 0.08))
			_flat(detail, j0, 0.27, j1, 0.30, 0.058, PLINTH_DARK)
			_flat(detail, j0, 0.55, j1, 0.58, 0.058, PLINTH_DARK)
			var vx: float = s * (bx0 + bx1) * 0.5
			_flat(detail, vx - 0.015, 0.02, vx + 0.015, 0.27, 0.058, PLINTH_DARK)
			var seam := vx + (bx1-bx0)*.27
			_flat(detail, seam-.015, .58, seam+.015, .82, .058, PLINTH_DARK)
		# Faint ashlar courses up the main wall keep the stone from reading flat.
		var x0: float = minf(s * 1.4, s * (hw - 0.2))
		var x1: float = maxf(s * 1.4, s * (hw - 0.2))
		for j: int in 3:
			var jy: float = 1.45 + 0.80 * float(j)
			detail.pierced((x0+x1)*.5,jy+.0125,.008,x1-x0-.2,.025,STONE_SHADE,_holes)
	# String course dividing the storeys, with its painted shade line.
	shell.box(Vector3(0.0, 3.625, 0.0), Vector3(hw * 2.0, 0.15, 0.24), STONE_LIGHT)
	for side: int in [-1,1]:
		detail.pierced(side*(hw+2)*.5,3.505,.008,hw-2.2,.07,SHADOW,_holes)


# Arched fanlight entrance: pilasters, a voussoir ring, keystone and a
# radiating iron sunburst over clear glass. The opening itself stays empty.
func _entrance(shell: RefCounted, detail: RefCounted, lights: Node, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		shell.box(Vector3(s * 1.205, 0.475, 0.055), Vector3(0.37, 0.95, 0.15), PLINTH)
		shell.box(Vector3(s * 1.18, 1.67, 0.045), Vector3(0.32, 1.44, 0.13), STONE_LIGHT)
		shell.box(Vector3(s * 1.19, 2.32, 0.055), Vector3(0.38, 0.24, 0.17), STONE_LIGHT)
		_flat(detail, s * 1.18 - 0.14, 1.0, s * 1.18 + 0.14, 1.04, 0.118, STONE_SHADE)
		_flat(detail, s * 1.18 - 0.14, 1.62, s * 1.18 + 0.14, 1.66, 0.118, STONE_SHADE)
	_arch(shell,lights,0,2.41,.8)
	shell.box(Vector3(0,2.36,.018),Vector3(1.72,.094,.116),STONE_LIGHT)
	_ring(shell, 0.0, 2.41, 0.78, 1.04, deg_to_rad(15.0), deg_to_rad(165.0), 9, -0.02, 0.12, STONE_LIGHT, STONE)
	shell.box(Vector3(0.0, 3.40, 0.075), Vector3(0.30, 0.40, 0.19), STONE_LIGHT)
	# Iron sunburst: hub and six spokes riding clear of the glass plane.
	detail.box(Vector3(0.0, 2.463, 0.085), Vector3(0.30, 0.12, 0.014), IRON)
	var saved: Transform3D = detail.frame
	for i: int in 6:
		var ang: float = deg_to_rad(22.5 + 27.0 * float(i))
		detail.frame = saved * Transform3D(Basis(Vector3(0, 0, 1), ang - PI * 0.5), Vector3(0.0, 2.41, 0.0))
		detail.box(Vector3(0.0, 0.436, 0.077), Vector3(0.035, 0.728, 0.014), IRON)
	detail.frame = saved
	# Spring blocks tie the ring onto the pilaster capitals, above the opening.
	for s: float in [-1.0, 1.0]:
		shell.box(Vector3(s * 1.0, 2.468, 0.051), Vector3(0.30, 0.312, 0.13), STONE)
	_flat(detail, -1.0, h - 0.62, 1.0, h - 0.58, 0.008, STONE_SHADE)


# Free-standing round-pedimented portico: octagonal columns held within
# 0.55 m of the wall below head height, a dressed entablature, and the
# stepped half-round crown carrying the gilded B cartouche.
func _portico(shell: RefCounted, detail: RefCounted, lights: Node) -> void:
	for s: float in [-1.0, 1.0]:
		var cx: float = s * 1.62
		shell.box(Vector3(cx, 0.06, 0.30), Vector3(0.40, 0.12, 0.40), PLINTH)
		shell.box(Vector3(cx, 0.17, 0.30), Vector3(0.34, 0.10, 0.34), STONE_LIGHT)
		_oct(shell, cx, 0.22, 3.34, 0.34, 0.29, STONE_LIGHT)
		shell.box(Vector3(cx, 3.40, 0.32), Vector3(0.34, 0.12, 0.34), STONE_LIGHT)
		shell.box(Vector3(cx, 3.51, 0.30), Vector3(0.42, 0.10, 0.42), STONE)
	shell.box(Vector3(0.0, 3.74, 0.28), Vector3(4.10, 0.36, 0.64), STONE_LIGHT)
	shell.box(Vector3(0.0, 3.90, 0.33), Vector3(4.30, 0.12, 0.70), STONE)
	_flat(detail, -2.0, 3.60, 2.0, 3.625, 0.608, INK)
	for i: int in 5:
		detail.box(Vector3(-1.6 + 0.8 * float(i), 3.74, 0.62), Vector3(0.16, 0.16, 0.045), GOLD)
	# Stepped half-round pediment, slate shoulders and a verdigris cap.
	var steps: Array[Vector3] = [
		Vector3(1.95, 3.96, 4.16), Vector3(1.70, 4.16, 4.36), Vector3(1.42, 4.36, 4.54),
		Vector3(1.06, 4.54, 4.68), Vector3(0.62, 4.68, 4.78)]
	for st: Vector3 in steps:
		shell.box(Vector3(0.0, (st.y + st.z) * 0.5, 0.27), Vector3(st.x * 2.0, st.z - st.y, 0.62), STONE_LIGHT)
		_flat(detail, -st.x, st.y, st.x, st.y + 0.03, 0.588, STONE_SHADE)
	shell.box(Vector3(0.0, 4.84, 0.23), Vector3(0.68, 0.12, 0.54), VERDIGRIS)
	shell.box(Vector3(0.0, 4.96, 0.21), Vector3(0.24, 0.12, 0.30), VERDIGRIS)
	# The only sign: a stylised gilded B on a dark green cartouche.
	shell.box(Vector3(0.0, 4.28, 0.30), Vector3(0.856, 0.60, 0.71), CARTOUCHE)
	detail.box(Vector3(0.0, 4.585, 0.315), Vector3(0.84, 0.05, 0.705), GOLD)
	detail.box(Vector3(0.0, 3.975, 0.315), Vector3(0.84, 0.05, 0.705), GOLD)
	detail.box(Vector3(-0.445, 4.28, 0.315), Vector3(0.05, 0.66, 0.705), GOLD)
	detail.box(Vector3(0.445, 4.28, 0.315), Vector3(0.05, 0.66, 0.705), GOLD)
	shell.lettering("B", Vector3(0.0, 4.28, 0.666), 0.46, 0.50, GOLD)
	lights.luminous(shell.frame, "B", Vector3(0, 4.28, .671), .46, .50, GOLD)


# Deep arched French window: recessed glass, iron glazing bars, stone jambs,
# a voussoir arch with keystone and a projecting sill over painted shade.
func _french_window(shell: RefCounted, detail: RefCounted, lights: Node, cx: float) -> void:
	lights.clear(shell.frame,cx,1.73,1.20,2.34,PANE)
	_arch(shell,lights,cx,2.90,.60)
	detail.box(Vector3(cx, 1.725, 0.084), Vector3(0.06, 2.35, 0.014), IRON)
	detail.box(Vector3(cx, 1.35, 0.076), Vector3(1.20, 0.05, 0.014), IRON)
	detail.box(Vector3(cx, 2.10, 0.076), Vector3(1.20, 0.05, 0.014), IRON)
	var saved: Transform3D = detail.frame
	for i: int in 3:
		var ang: float = deg_to_rad(45.0 + 45.0 * float(i))
		detail.frame = saved * Transform3D(Basis(Vector3(0, 0, 1), ang - PI * 0.5), Vector3(cx, 2.90, 0.0))
		detail.box(Vector3(0.0, 0.32, 0.076), Vector3(0.05, 0.56, 0.014), IRON)
	detail.frame = saved
	_flat(detail, cx - 0.63, 0.55, cx - 0.57, 2.90, 0.062, INK)
	_flat(detail, cx + 0.57, 0.55, cx + 0.63, 2.90, 0.062, INK)
	shell.box(Vector3(cx - 0.68, 1.69, 0.04), Vector3(0.24, 2.46, 0.12), STONE_LIGHT)
	shell.box(Vector3(cx + 0.68, 1.69, 0.04), Vector3(0.24, 2.46, 0.12), STONE_LIGHT)
	_ring(shell, cx, 2.90, 0.56, 0.84, deg_to_rad(15.0), deg_to_rad(165.0), 7, -0.02, 0.14, STONE_LIGHT, STONE)
	shell.box(Vector3(cx, 3.72, 0.075), Vector3(0.22, 0.36, 0.19), STONE_LIGHT)
	# The sill laps over the room's .56 m reveal. Vary the back depths
	# of these stones so their junctions stay clean at grazing angles.
	shell.box(Vector3(cx, 0.464, 0.064), Vector3(1.56, 0.208, 0.152), STONE_LIGHT)
	# Solid apron carries the sill down to the ground between plinth bays.
	shell.box(Vector3(cx, 0.19, 0.03), Vector3(1.60, 0.38, 0.12), PLINTH)
	_flat(detail, cx - 0.70, 0.26, cx + 0.70, 0.33, 0.098, PLINTH_DARK)


# Upper-storey arched window in the same language, smaller and higher,
# giving the second floor its rhythm under the dentilled cornice.
func _upper_window(shell: RefCounted, detail: RefCounted, lights: Node, cx: float) -> void:
	lights.clear(shell.frame,cx,4.25,.84,.70,PANE)
	_arch(shell,lights,cx,4.60,.42)
	detail.box(Vector3(cx, 4.28, 0.084), Vector3(0.05, 0.76, 0.014), IRON)
	detail.box(Vector3(cx, 4.26, 0.076), Vector3(0.84, 0.045, 0.014), IRON)
	var saved: Transform3D = detail.frame
	for i: int in 3:
		var ang: float = deg_to_rad(45.0 + 45.0 * float(i))
		detail.frame = saved * Transform3D(Basis(Vector3(0, 0, 1), ang - PI * 0.5), Vector3(cx, 4.60, 0.0))
		detail.box(Vector3(0.0, 0.22, 0.076), Vector3(0.045, 0.40, 0.014), IRON)
	detail.frame = saved
	shell.box(Vector3(cx - 0.47, 4.22, 0.035), Vector3(0.18, 0.80, 0.11), STONE_LIGHT)
	shell.box(Vector3(cx + 0.47, 4.22, 0.035), Vector3(0.18, 0.80, 0.11), STONE_LIGHT)
	_ring(shell, cx, 4.60, 0.38, 0.54, deg_to_rad(15.0), deg_to_rad(165.0), 7, -0.02, 0.10, STONE_LIGHT, STONE)
	detail.box(Vector3(cx, 5.136, 0.062), Vector3(0.18, 0.248, 0.136), STONE_LIGHT)
	shell.box(Vector3(cx, 3.834, 0.054), Vector3(1.16, 0.148, 0.132), STONE_LIGHT)
	_flat(detail, cx - 0.52, 3.72, cx + 0.52, 3.77, 0.008, SHADOW)


# Round oeil-de-boeuf flanking the pediment, with an iron cross.
func _oculus(shell: RefCounted, detail: RefCounted, lights: Node, cx: float) -> void:
	_arch(shell,lights,cx,4.85,.24)
	_arch(shell,lights,cx,4.85,.24,true)
	_ring(detail, cx, 4.85, 0.21, 0.38, 0.0, TAU, 8, -0.02, 0.09, STONE_LIGHT, STONE)
	detail.box(Vector3(cx, 4.85, 0.070), Vector3(0.46, 0.045, 0.014), IRON)
	detail.box(Vector3(cx, 4.85, 0.078), Vector3(0.045, 0.46, 0.014), IRON)


# Carved relief panel between the upper windows: recessed field, raised
# diamond and a verdigris boss, framed in dressed stone.
func _relief(shell: RefCounted, detail: RefCounted, cx: float) -> void:
	_flat(detail, cx - 0.40, 3.98, cx + 0.40, 4.72, 0.012, STONE_DEEP)
	detail.box(Vector3(cx, 4.74, 0.02), Vector3(0.94, 0.07, 0.06), STONE_LIGHT)
	detail.box(Vector3(cx, 3.96, 0.02), Vector3(0.94, 0.07, 0.06), STONE_LIGHT)
	detail.box(Vector3(cx - 0.44, 4.35, 0.02), Vector3(0.07, 0.71, 0.06), STONE_LIGHT)
	detail.box(Vector3(cx + 0.44, 4.35, 0.02), Vector3(0.07, 0.71, 0.06), STONE_LIGHT)
	var saved: Transform3D = detail.frame
	detail.frame = saved * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.25), Vector3(cx, 4.35, 0.0))
	detail.box(Vector3(0.0, 0.0, 0.04), Vector3(0.40, 0.40, 0.04), STONE)
	detail.frame = saved
	detail.box(Vector3(cx, 4.35, 0.077), Vector3(0.16, 0.16, 0.034), VERDIGRIS)


# Crowning entablature: dentil course, bed mould and the deep top cornice
# the balustrade stands on, with a painted shadow beneath.
func _cornice(shell: RefCounted, detail: RefCounted, hw: float, h: float) -> void:
	shell.box(Vector3(0.0, 5.31, -0.005), Vector3(hw * 2.0, 0.10, 0.23), STONE)
	shell.box(Vector3(0.0, h - 0.11, 0.025), Vector3(hw * 2.0, 0.26, 0.29), STONE_LIGHT)
	var nd: int = 12
	for i: int in nd:
		var dx: float = 2.35 + (8.3 - 2.35) * float(i) / float(nd - 1)
		detail.box(Vector3(-dx, 5.21, 0.03), Vector3(0.18, 0.10, 0.10), STONE_LIGHT)
		detail.box(Vector3(dx, 5.21, 0.03), Vector3(0.18, 0.10, 0.10), STONE_LIGHT)
	for side: int in [-1,1]:
		detail.pierced(side*5.25,5.08,.008,6.30,.08,SHADOW,_holes)


# Stone balustrade along the parapet between the turrets, broken by the
# portico pediment: pedestals, rails and turned balusters.
func _balustrade(shell: RefCounted, detail: RefCounted) -> void:
	var peds: Array[float] = [2.4, 4.55, 6.7, 8.35]
	for s: float in [-1.0, 1.0]:
		shell.box(Vector3(s * 5.375, 5.68, 0.05), Vector3(6.15, 0.12, 0.22), STONE_LIGHT)
		shell.box(Vector3(s * 5.375, 6.13, 0.05), Vector3(6.35, 0.14, 0.26), STONE_LIGHT)
		for px: float in peds:
			shell.box(Vector3(s * px, 5.925, 0.066), Vector3(0.34, 0.63, 0.28), STONE)
		for b: int in 3:
			var x0: float = peds[b] + 0.17
			var x1: float = peds[b + 1] - 0.17
			var n: int = 4
			for i: int in n:
				var bx: float = s * (x0 + (x1 - x0) * (float(i) + 0.5) / float(n))
				detail.box(Vector3(bx, 5.90, 0.05), Vector3(0.09, 0.32, 0.14), STONE)
				detail.box(Vector3(bx, 5.88, 0.05), Vector3(0.15, 0.10, 0.17), STONE)


# Flanking turret: corbelled base, octagonal shaft with banded courses,
# a carved shield, and a striped slate cone with verdigris finial.
func _turret(shell: RefCounted, detail: RefCounted, cx: float) -> void:
	shell.box(Vector3(cx, 1.09, 0.12), Vector3(1.25, 2.18, 0.36), STONE)
	_flat(detail, cx - 0.56, 0.30, cx + 0.56, 0.34, 0.308, STONE_SHADE)
	_flat(detail, cx - 0.56, 1.20, cx + 0.56, 1.24, 0.308, STONE_SHADE)
	shell.box(Vector3(cx, 2.27, 0.176), Vector3(1.05, 0.18, 0.428), STONE_SHADE)
	shell.box(Vector3(cx, 2.45, 0.191), Vector3(1.18, 0.18, 0.458), STONE_LIGHT)
	shell.box(Vector3(cx, 2.61, 0.201), Vector3(1.32, 0.14, 0.478), STONE)
	_oct(shell, cx, 2.68, 6.12, 0.05, 1.00, STONE)
	_oct(shell, cx, 3.30, 3.44, 0.05, 1.08, STONE_LIGHT)
	_oct(shell, cx, 4.90, 5.04, 0.05, 1.08, STONE_LIGHT)
	_oct(shell, cx, 6.12, 6.30, 0.05, 1.16, STONE_LIGHT)
	# The solid buttress carries a shield instead of a painted window.
	var base := Vector3(cx,4.12,.556)
	for i in 2:
		var p := base+Vector3.BACK*.009*i
		var x := Vector3.RIGHT*(.195-.028*i)
		var y := Vector3.UP*(.327-.043*i)
		var tint := GOLD if i == 0 else CARTOUCHE
		detail.face(p-x-y*.45,p+x-y*.45,p+x+y,tint,p-x+y)
		detail.face(p-x-y*.45,p-y*1.17,p+x-y*.45,tint)
	detail.lettering("B",base+Vector3.BACK*.019,.237,.307,GOLD)
	_cone(shell, cx, 0.05, 6.30, 7.75, 0.85, SLATE, SLATE_DARK)
	detail.box(Vector3(cx, 7.76, 0.05), Vector3(0.10, 0.42, 0.10), VERDIGRIS)
	detail.box(Vector3(cx, 8.05, 0.05), Vector3(0.18, 0.18, 0.18), VERDIGRIS)
	detail.box(Vector3(cx, 8.22, 0.05), Vector3(0.07, 0.16, 0.07), VERDIGRIS)


# Alternating quoin blocks up both outer corners of the front.
func _quoins(detail: RefCounted, hw: float) -> void:
	for s: float in [-1.0, 1.0]:
		for i: int in 10:
			var wd: float = 0.62 if i % 2 == 0 else 0.44
			var qx: float = s * (hw - wd * 0.5)
			detail.box(Vector3(qx, 1.20 + 0.43 * float(i), 0.02), Vector3(wd, 0.38, 0.08), STONE_LIGHT if i % 2 == 0 else STONE)


# A +Z-facing quad mounted flush on a surface behind it.
func _flat(b: RefCounted, x0: float, y0: float, x1: float, y1: float, z: float, tint: Color) -> void:
	b.face(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), tint, Vector3(x0, y1, z))


# The builder cuts a rectangle. Fill just the two corners on both faces,
# connect them with a curved soffit and put a single sheet at the pane collider.
func _arch(shell: RefCounted, lights: Node, cx: float, cy: float, r: float, lower := false) -> void:
	var mid := Vector3(cx,cy,0)
	var back := Vector3.FORWARD*.067
	var pane := Vector3.BACK*PANE
	var edge := cy-r if lower else cy+r
	for i in 16:
		var t := (PI if lower else 0.0)+PI*i/16
		var a := mid+Vector3(cos(t),sin(t),0)*r
		var b := mid+Vector3(cos(t+PI/16),sin(t+PI/16),0)*r
		lights.facet(shell.frame,mid+pane,a+pane,b+pane,CLEAR)
		var u := Vector3(a.x,edge,0)
		var v := Vector3(b.x,edge,0)
		if i != 8:
			shell.face(a,u,v,STONE)
			shell.face(a+back,v+back,u+back,STONE_SHADE)
		if i != 7:
			shell.face(a,v,b,STONE)
			shell.face(a+back,b+back,v+back,STONE_SHADE)
		shell.face(a,b,b+back,STONE_LIGHT,a+back)
		# Gilded inner bead, visible to someone standing in the hall.
		var inset := Vector3.FORWARD*.084
		var ratio := (r-.026)/r
		var left := mid.lerp(a,ratio)
		var right := mid.lerp(b,ratio)
		shell.face(a+inset,left+inset,right+inset,GOLD,b+inset)
		shell.face(left+back,right+back,right+inset,GOLD,left+inset)
		shell.face(a+back,a+inset,b+inset,STONE_DEEP,b+back)
		shell.face(left+back,a+back,b+back,STONE_DEEP,right+back)


# Voussoir ring: rotated blocks around a centre in the wall plane, with
# alternating stone tints for the cartoon arch rhythm.
func _ring(b: RefCounted, cx: float, cy: float, r_in: float, r_out: float, a0: float, a1: float, segs: int, z0: float, z1: float, t_a: Color, t_b: Color) -> void:
	var saved: Transform3D = b.frame
	var rm: float = (r_in + r_out) * 0.5
	var seg_w: float = rm * (a1 - a0) / float(segs) * 1.04
	for i: int in segs:
		var ang: float = a0 + (a1 - a0) * (float(i) + 0.5) / float(segs)
		b.frame = saved * Transform3D(Basis(Vector3(0, 0, 1), ang - PI * 0.5), Vector3(cx, cy, 0.0))
		# The inner ends overlap slightly. Alternate the dressed faces in relief
		# and bury the backs clear of the window jambs.
		var relief := .007 if i % 2 else 0.0
		b.box(Vector3(0.0, rm, (z0 + z1) * .5 + .003 + relief),
				Vector3(seg_w, r_out - r_in, z1 - z0 - .006), t_a if i % 2 == 0 else t_b)
	b.frame = saved


# Flat-fronted columns. The turret returns stop inside the masonry so
# their backs cannot intrude on the upper room panelling.
func _oct(b: RefCounted, cx: float, y0: float, y1: float, cz: float, side: float, tint: Color) -> void:
	var radius := side*.5/cos(PI/8)
	# Wider stone bands return farther into the wall than the shaft.
	var back := -.041 - clampf((side - 1.0)*.15, 0, .019)
	var origin := Vector3(cx,y0,cz)
	var up := Vector3.UP*(y1-y0)
	var prev := Vector3.ZERO
	for i in 9:
		var t := (i-.5)*PI/4
		var p := Vector3(cx+radius*sin(t),y0,maxf(cz+radius*cos(t),back))
		if i > 0:
			b.face(prev,p,p+up,tint,prev+up)
			b.face(origin,p,prev,tint)
			b.face(origin+up,prev+up,p+up,tint)
		prev = p


# Closed cone: striped slate flanks and a downward rim disc so the
# overhang never shows an open back.
func _cone(b: RefCounted, cx: float, cz: float, y_base: float, y_apex: float, r: float, t_a: Color, t_b: Color) -> void:
	var apex: Vector3 = Vector3(cx, y_apex, cz)
	var base: Vector3 = Vector3(cx, y_base, cz)
	for i: int in 16:
		var t0: float = TAU * float(i) / 16.0
		var t1: float = TAU * float(i + 1) / 16.0
		var p0: Vector3 = Vector3(cx + r * sin(t0), y_base, cz + r * cos(t0))
		var p1: Vector3 = Vector3(cx + r * sin(t1), y_base, cz + r * cos(t1))
		b.face(p0, p1, apex, t_a if i % 2 == 0 else t_b)
		b.face(p1, p0, base, SLATE_DARK)
