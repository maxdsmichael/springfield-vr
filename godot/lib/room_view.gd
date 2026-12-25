# Draw only the rooms that can be seen, and let the rooms nobody is near rest. This is what games call
# rooms and portals.
#
# The house is rooms joined by openings: arches, doorways, and the holes over flights of stairs. Each
# frame this finds the room the eye is in, then looks through each opening of that room that is in
# view. The room beyond is drawn, and the view through that opening is narrowed to it, and so on,
# room after room. A room that can't be seen through any chain of openings is not drawn at all. A
# shut door stops the view: of the room beyond it, only what is in the doorway is drawn (the door, its
# frame, the walls round it), since that is all that shows.
#
# Windows look out. Where the house bends round, another room's outside wall can be seen through a
# window. So when a window is in view, every room whose box is in the view through that window, and
# out beyond its wall, is drawn too. Only the part of the box past the wall is measured. The view does not go on into those rooms through their own
# windows: each window has a sky panel just outside it, so you can't see in.
#
# From a yard (the front porch) you do see in: the house's windows there are clear holes. Each window
# that opens on the yard the eye is in, and is in view, draws its room, and the view goes on from
# there narrowed to the window, as through a doorway. Windows out of view draw nothing. The game does
# this up close. Past a few metres, the window tiers stop at the window's own room.
# Further off, through high windows and at steep slants, the glass paints a stand-in room.
#
# A room with something in it that must be seen as it is from outside (a TV that is on: its picture and
# its light on the room) is "live" (set_live), and tells where its screen is. Drawing a whole room from far
# off costs a few hundred draws, so it is only done where the screen can be seen: through a window that is
# in front of the screen, from an eye in front of it too. There the window draws the room past the distance
# tier, and its glass stops fading to a painted room with distance. The slant and high-sill tiers still
# apply, since a screen can't be made out through them either. Windows behind the screen (the rumpus room's
# back window: its set faces away) are as ever. From further than window_arch_dist, a live room next to the
# room a window looks into is drawn too when its opening shows through the window and is in front of its
# screen (the TV room behind the living room).
#
# When the view changes, what comes into view is drawn that same frame. What goes out of view stays
# drawn for half a second, then is put away a few hundred things a frame. So one big change does not
# make one slow frame, and a head moving back and forth at the edge of a doorway costs nothing: a room
# that comes back within the half second was never put away, so nothing is touched. Near an open
# doorway the eye also looks ahead, as if it were through it already, and what it would see from there
# is switched on a few hundred things a frame (_look_ahead), so stepping through is not one slow frame
# either. In the same way, a room wakes the moment it is drawn or the eye or a hand is in it, but rooms
# go to rest one a frame, half a second after nothing wants them, and a room wanted only because it is
# next to the one you are in wakes one a frame too.
#
# The eye is looked from again only when it has moved or turned a little, or a door has opened or shut:
# a head held still costs nothing. What it may have moved is far less than the margins the look keeps
# for the two eyes (BEHIND, STEREO_MARGIN), so nothing in view is missed.
#
# Not drawn means only that: the room is still there. Its things still work, its collision is the
# same, and what is hidden is the same frame it was. Nothing is unloaded or changed.
#
# A room that is not drawn and that no part of the player (eye, hands) is in or next to also rests:
# its holdables and buttons stop their work each frame, and start again the moment the player comes
# near or the room comes into view. A thing in flight wakes the room it is in, and the one it is about
# to fly into. Behaviours keep running everywhere, because some keep time: a record playing, a tap left
# running, a clock. One that only waits for a hand (a telephone's keys) joins the group RESTS and rests too.
#
# Things that can leave their room (Holdable.roams: a loose thing, a rag) are kept apart. Each is drawn
# with the room it lies in now, not the room it started in, and is always drawn while it is in a hand
# or on the move. One that has been moved never rests with a room.
#
# The rooms and openings come from generated/house.json ("layout"), written by tools/build.py from the
# room specs. A house built before that has no layout: then everything is drawn and nothing rests.
class_name RoomView
extends Node

const RESTS := "rests_with_room"
const NEAR := 0.25          # metres: a point this near a room counts as in it, so a head in a doorway is in both
const BEHIND := 0.1         # metres: the view is worked out from this far behind the eye, so it covers both eyes
const STEREO_MARGIN := 0.04 # metres: half-IPD + frame-turn slack around portal/window jambs
const XR_TAN := Vector2(1.48, 1.15)   # Quest 3 ~112x98 deg tangents (combined with BEHIND + STEREO_MARGIN, covers 110x96 lenses without behind-shoulder leaks)
const ROOMS_DEEP := 8       # the most openings looked through, one behind another
const SHUT := 0.02          # radians: a door nearer shut than this hides what is behind it
const WALLS := 0.35         # metres: a room's outside walls stand this far out from its box, at most
const INDOOR_WALL := 0.12   # metres: exterior wall thickness of an indoor room horizontally (0 vertically for coplanar storeys)
const EYES := 0.06          # metres: a window's opening counts this much bigger all round, for either eye (3 cm to the side) and a head moving during the frame
const HIDE_PER_FRAME := 350 # things put away each frame, at most, after they go out of view
const HIDE_AFTER := 36      # frames (half a second) a room or doorway stays drawn after it goes out of
                            # view: a head moving back and forth at the edge of a doorway costs nothing
const EARLY_NEAR := 0.6     # metres: this near an open doorway, the eye looks ahead as if it were through it (_look_ahead)
const EARLY_EVERY := 4      # frames between those looks ahead
const EARLY_PER_FRAME := 250   # things switched on ahead of time each frame, at most
const LOOK_MOVE := 0.003    # metres the eye may move before it is looked from again: far less than STEREO_MARGIN's slack
const LOOK_TURN := 0.999992 # the eye may turn about a quarter of a degree (this is its cosine) before it is looked from again
const SETTLE_EVERY := 9     # frames between looks at whether a thing on the move has come to rest
const STILL := 0.01         # metres: a thing that moved less than this between two looks, and says it lies still, has come to rest
const AHEAD := 0.15         # seconds: a thing in flight wakes the room it will be in this soon, as well as the one it is in
const SCREEN_AHEAD := 0.05  # metres: a window this far in front of a live room's screen shows it (set_live)
const SCREEN_MOVE := 0.05   # metres: a live screen moved less than this along its facing...
const SCREEN_TURN := 0.996  # ...and turned less than this (a cosine: about 5 degrees) changes nothing (set_live)
const WINDOW_GLASS := preload("res://shaders/window_glass.gdshader")

var on := false             # false: everything is drawn and nothing rests (no layout, or the test room)
var app: Node               # main.gd: the head and hands
var rooms := {}             # room name -> AABB, from its floor to the floor above
var portals := []           # {rooms: [a, b], box: AABB, corners: [8 points], door: Door or null, shutter: a behaviour or null}
var _also := {}             # room name -> more boxes an eye there is in (a yard's driveway: "also" in the layout)
var windows := []           # {room, corners: [8 points], axis: 0 x or 2 z, out: +1 or -1, face: where its wall's outside face is,
                            #  across: the other two axes, low and high: the opening's corners along them}
var drawn := {}             # what was drawn last frame: room name -> true for a whole room, and "door <i> <room>" for a doorway
var awake := {}             # room name -> true while its things are working
var impostor_rooms := {}    # room name -> true when in view through a distant/2nd-storey window and rendered by 1-quad 3D interior mapping
var live := {}              # room name -> the plane of its screen (facing out) while it must be seen as itself from outside (set_live)
var _glass_of := {}         # live room name -> its window glass materials, found the first time it goes live
# The window tiers seen from a yard (_look_in), with window_glass.gdshader's fades that match them (fade_start,
# fade_end, graze_start, high_start). The lawn and treehouse can see many windows at once.
# Keep the nearby room and any visible live TV. Fade other distant rooms before culling.
# The benchmark can still request "full" for the cost of each room at any distance.
const WINDOW_TIERS := {
	# Keep the real furniture in view across the width of Evergreen Terrace.
	"street": {"arch": 3.6, "cull": 16.5, "high": 5.5, "graze": 10.8, "fade_start": 13.0, "fade_end": 16.0, "graze_start": 9.7, "high_start": 5.0},
	# The opening film sees the front of the house from across the street: the real rooms, and what lies behind them.
	"film": {"arch": 24.0, "cull": 26.0, "high": 5.5, "graze": 24.0, "fade_start": 24.0, "fade_end": 25.0, "graze_start": 24.0, "high_start": 5.0},
	"full": {"arch": 1000.0, "cull": 1000.0, "high": 1000.0, "graze": 1000.0, "fade_start": 1000.0, "fade_end": 1001.0, "graze_start": 1000.0, "high_start": 1000.0},
	"tiers": {"arch": 2.8, "cull": 6.8, "high": 1.38, "graze": 4.6, "fade_start": 5.0, "fade_end": 6.6, "graze_start": 3.8, "high_start": 0.9},
	"first": {"arch": 4.6, "cull": 8.5, "high": 1000.0, "graze": 5.7, "fade_start": 6.2, "fade_end": 8.3, "graze_start": 4.2, "high_start": 1000.0},
}
const GAME_TIERS := "tiers"   # the shader's own defaults for the fades are this one's too (tests/rooms/front-porch.gd checks)
var window_tiers := GAME_TIERS   # which WINDOW_TIERS is on; the four below are its distances
var window_arch_dist: float = WINDOW_TIERS[GAME_TIERS].arch   # metres: closer, peering into an exterior window draws interior arches behind it too
var window_cull_dist: float = WINDOW_TIERS[GAME_TIERS].cull   # metres: further, the 3D room is culled and the glass's painted room stands in
var window_high_sill: float = WINDOW_TIERS[GAME_TIERS].high   # metres: a window whose sill is this far over the eye shows its painted room
var window_graze: float = WINDOW_TIERS[GAME_TIERS].graze      # metres: further, a window seen at a steep slant (cos < 0.18) shows its painted room
var _yards := {}            # yard room name -> true
var _town_boxes := {}
var _in_town := false
# The town's sun reaches 110 m in four steps, and whatever casts a shadow is drawn again for each. For the things in
# the rooms of the school that was more than half of all that the street corner beside it drew, and nobody sees the shadow
# of a chair on the floor inside from there. So the things of a town room cast only while the eye is near it. Its walls,
# its floor and what is fixed to them are one mesh (StaticBatch), and that one always casts.
const SHADE_NEAR := 10.0       # metres from the room: closer, its things cast again
const SHADE_FAR := 12.5        # ... further, they stop
const SHADE_PER_FRAME := 40
# Most things in a room stand in the shade of its walls, and what stands in the shade adds nothing to a shadow. So these
# draw on a layer of their own that the sun's shadow maps leave out, and on one more for each part of the day in which a
# sunbeam may reach them through a window or a door. Eyes, lamps and lightning see them as ever. A thing that was moved
# casts again at every hour.
const INDOORS := 1 << 2
const DAY_PARTS := 11          # no more: the next layer is taken (town/home/home.gd, SUNLESS)
const SUNNY := (1 << DAY_PARTS) - 1 << 3     # the layers of the parts of the day
const SWING := .5              # metres a drawer may move out of its place, and a beam between two looks
var _unshaded := {}         # town room -> indices of its things that cast no shadow because the eye is far
var _shading := {}          # town room -> while that changes: how many of its things have been looked at, or -1 on the way back
var _yard_passages := {}     # outdoor room -> overlapping walkable strips leading to another yard
var _of := {}               # room name -> indices of its portals
var _windows_of := {}       # room name -> indices of its windows
var _windows_into := {}     # yard name -> indices of the other rooms' windows that open on it: from the yard you see in through them
var _outer_boxes := {}      # room name -> Array[AABB] (unmerged yard/also boxes or horizontally-grown indoor wall boxes)
var _nodes: Array[VisualInstance3D] = []   # everything a room draws, each switched on and off by its render layers
var _layers := PackedInt32Array()          # each one's own layers, to give back when it is drawn
# In Forward+ setting a lit mesh's last layer to zero leaves stale light pairs
# in the renderer, even after the mesh is freed. Reserve layer 20 out of view.
const PARKED := 1 << 19
var hidden_layer := PARKED if Settings.pc_detail else 0
# Yard batches draw on layer 1. Their second bit is only for the porch and
# patio lights. Keep that bit even when the camera parks a batch, or the
# renderer can lose the pairing before a lantern goes out.
var camera_exclusions := (PARKED | House.YARD_SURFACE) if Settings.pc_detail else 0
var _wants := PackedInt32Array()           # how many of the things being drawn now (rooms, doorways) want it
var _shown := PackedByteArray()            # 1 while it is on its layers: it may still be, a little after nothing wants it
var _to_hide := PackedInt32Array()         # what nothing wants any more, to put away a few hundred a frame
var _hide_at := 0                          # how far along _to_hide the putting away has got
var _groups := {}           # "room <name>" or "door <i> <room>" -> indices into _nodes
var _held := {}             # a group drawn though this frame's look did not find it -> the frame it is let go. It went
                            # out of view a moment ago, or is shown early, ahead of the eye (_look_ahead)
var _early := {}            # a group shown early and not yet all switched on -> how far along it that has got
var _changed: Array[String] = []   # the groups that came into view or went out of it this frame
var _key_of := {}           # room name -> "room <name>", made once rather than every frame
var _names := PackedStringArray()   # the rooms in order: _rest keeps what it knows of each by its number in this
var _number := {}           # room name -> its number in _names
var _number_of_key := {}    # "room <name>" or "door <i> <room>" -> the number of the room it draws
var _near_boxes := {}       # room name -> its box and its "also" boxes, grown by NEAR: an eye in one is in the room
var _inner: Array = []      # the rooms the last look started from: the ones the eye is in
var _ahead_at := 0          # the frame the eye may next look ahead
var _woken: Array[AABB] = []   # by number: each room's box grown by NEAR: a hand in it wakes the room and the rooms next to it
var _next_doors: Array[PackedInt32Array] = []   # by number: for each opening of the room, the portal's index and the room beyond's number
var _shutter_of: Array[Node] = []   # by portal: its roll-up door, or null
var _loose := []            # things that can leave their room: {thing, nodes, home, at, key, moved, doors, shown, flying, last}. They are drawn by where they are now
var _loose_by := {}         # a group's key -> the loose things whose drawing hangs on it, so only those are looked at when it changes
var _entry_of := {}         # such a thing -> its entry in _loose
var _flying := []           # the entries of things in a hand or on the move: they wake the rooms they are in
var _workers := {}          # room name -> its holdables and buttons, which rest with it
var _looks_of := {}         # a car of the town (own_room) -> what is drawn of it: indices into _nodes
var _scenes := {}           # room name -> the nodes it draws (its scene, its outlines, its behaviours)
var _seen := {}             # this frame's look: room -> true
var _seen_portal := {}      # rooms reached directly or through open portals (not merely glimpsed through a closed exterior window)
var _doorways := {}         # this frame's look: "door <i> <room>" -> true
var _explored := {}         # room (or "window <i>") -> the views already looked through into it (or out of it) this frame
var film: Camera3D          # a film shown on a screen in the world: the rooms follow its camera, not the player's
var staged_shutter: Node    # an opening whose visible panels move independently of the sleeping motor
var _eye := Vector3.ZERO    # this frame's eye
var _looked_from := Transform3D()      # where the eye was at the last look
var _looked_with := Vector2.ZERO       # and how wide the view was
var _looked_camera := 0               # and from which camera (its instance id: a freed camera's place may be reused)
var _looked_shut := PackedByteArray()  # and which openings were shut then, one to a portal
var _barriers := PackedInt32Array()   # arches and stairwells never change
var _new_look := false
var _next_drawn := {}
var _release_at := 1 << 62
var _wanted := PackedByteArray()       # by number, this frame: 2 must be awake, 1 is next to a room a hand or the eye is in, 0 neither
var _awake := PackedByteArray()        # by number: 1 while awake (`awake` says the same by name)
var _unwanted := PackedInt32Array()    # first physics tick with nobody nearby, or -1


# A room's nodes, as House loads it: everything under them that draws belongs to the room.
func add_room(room: String, nodes: Array) -> void:
	_scenes[room] = nodes


# The rooms the eye was in at the last look: one, or two in a doorway; none outside every room. Kept by the look
# itself, so asking costs nothing (weather.gd asks every frame of a lightning flash). Not to be changed.
func eye_rooms() -> Array:
	return _inner


# Something in `room` must be seen as it is from outside (a TV switched on), or no longer. `screen` is the plane
# of its screen, facing the way the picture does: it is seen only from in front of that. A plane with no facing
# (Plane()) is seen from everywhere. The eye looks again at once, so a set switched on from the yard shows without
# a turn of the head. A set carried about while on tells it again as it goes: a move too small to change which
# windows show the screen is let be, so carrying costs no look and no glass every frame.
func set_live(room: String, yes: bool, screen := Plane()) -> void:
	if not yes:
		if not live.has(room):
			return
		live.erase(room)
	else:
		if live.has(room):
			var was: Plane = live[room]
			if was.normal.dot(screen.normal) > SCREEN_TURN and absf(was.d - screen.d) < SCREEN_MOVE:
				return
		live[room] = screen
	_looked_camera = 0
	if on:
		_glass(room)


# Whether a live room's screen can be seen through an opening at `at`: the opening is in front of the screen,
# and so is the eye. Only then is the room drawn past the distance tier for it.
func _shows_screen(room: String, at: Vector3) -> bool:
	var screen: Plane = live[room]
	if screen.normal == Vector3.ZERO:
		return true
	return screen.distance_to(at) > SCREEN_AHEAD and screen.distance_to(_eye) > 0.0


# The glass of a live room's windows in front of its screen keeps no distance fade to its painted room
# (window_glass.gdshader's screen_plane), since the room behind it is drawn from there; behind the screen, or with
# the room no longer live, the glass is as ever. Called when a room goes live, its screen moves, or it stops, and
# at begin() for any live already. Its glass is found once.
func _glass(room: String) -> void:
	if not _glass_of.has(room):
		var found: Array[ShaderMaterial] = []
		for top: Node in _scenes.get(room, []):
			for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
				var m := mi.material_override as ShaderMaterial
				if m != null and m.shader == WINDOW_GLASS and not m in found:
					found.append(m)
		_glass_of[room] = found
	var screen: Plane = live.get(room, Plane())
	for m: ShaderMaterial in _glass_of[room]:
		var plane := Vector4.ZERO
		if live.has(room) and screen.normal != Vector3.ZERO and screen.distance_to(m.get_shader_parameter("pane_center")) > SCREEN_AHEAD:
			plane = Vector4(screen.normal.x, screen.normal.y, screen.normal.z, screen.d)
		m.set_shader_parameter("screen_plane", plane)


# Puts one of WINDOW_TIERS on: its distances here, and its fades on every window glass in the house (the panes,
# the back door's porthole). Not for play: it walks every room's nodes. The next frame looks again with it.
func set_window_tiers(tiers: String) -> void:
	var w: Dictionary = WINDOW_TIERS[tiers]
	window_tiers = tiers
	window_arch_dist = w.arch
	window_cull_dist = w.cull
	window_high_sill = w.high
	window_graze = w.graze
	for nodes: Array in _scenes.values():
		for top: Node in nodes:
			for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
				var m := mi.material_override as ShaderMaterial
				if m != null and m.shader == WINDOW_GLASS:
					for key: String in ["fade_start", "fade_end", "graze_start", "high_start"]:
						m.set_shader_parameter(key, w[key])
	_looked_camera = 0   # as if from another camera: the eye may not have moved, but what it sees has


# After every room is loaded. `layout` is house.json's, or empty.
func begin(layout: Dictionary, main: Node) -> void:
	app = main
	_in_town = layout.has("town_rooms")
	if layout.is_empty() or not layout.has("rooms"):
		return
	for yard_name: String in layout.get("yards", {}):
		_yards[yard_name] = true
	for room: String in layout.rooms:
		if not _scenes.has(room):
			continue
		var b: Array = layout.rooms[room]
		rooms[room] = AABB(_point(b[0]), _point(b[1]) - _point(b[0]))
		if room in layout.get("town_rooms", []):
			# Admit the group before individual props come into range.
			# Only actual proximity or an open passage wakes interactions.
			_town_boxes[room] = rooms[room].grow(46.0)
		_of[room] = []
		_windows_of[room] = []
		_also[room] = layout.get("also", {}).get(room, []).map(func(a: Array) -> AABB: return AABB(_point(a[0]), _point(a[1]) - _point(a[0])))
		_key_of[room] = "room " + room
		_number[room] = _names.size()
		_number_of_key["room " + room] = _names.size()
		_names.append(room)
		_woken.append(rooms[room].grow(NEAR))
		var near: Array[AABB] = [rooms[room].grow(NEAR)]
		for ab: AABB in _also[room]:
			near.append(ab.grow(NEAR))
		_near_boxes[room] = near
		if _yards.has(room):
			var yard_outer: Array[AABB] = [rooms[room].grow(WALLS)]
			for ab: AABB in _also[room]:
				yard_outer.append(ab.grow(WALLS))
			_outer_boxes[room] = yard_outer
		else:
			_outer_boxes[room] = [AABB(rooms[room].position - Vector3(INDOOR_WALL, 0.0, INDOOR_WALL), rooms[room].size + Vector3(INDOOR_WALL * 2.0, 0.0, INDOOR_WALL * 2.0))]
	_join_yards()
	var all_doors: Array = get_tree().get_nodes_in_group(Holdable.GROUP).filter(func(h: Node) -> bool: return h is Door)
	for p: Dictionary in layout.portals:
		if not (rooms.has(p.rooms[0]) and rooms.has(p.rooms[1])):
			continue
		var box := AABB(_point(p.box[0]), _point(p.box[1]) - _point(p.box[0]))
		var door: Door = _portal_leaf(p.door, box, false) if p.has("door") else null
		var shutter: Node = _portal_leaf(p.shutter, box, true) if p.has("shutter") else null
		var missing := (p.has("door") and door == null) or (p.has("shutter") and shutter == null)
		if missing:
			push_error("Missing occlusion barrier for portal between %s" % str(p.rooms))
		if door == null and shutter == null:
			door = _standing_door_across(all_doors, box)
		var p_axis := 1 if box.size.y < 0.5 else (0 if box.size.x < box.size.z else 2)
		var r0: String = p.rooms[0]
		var r1: String = p.rooms[1]
		var c0: float = rooms[r0].get_center()[p_axis]
		var c1: float = rooms[r1].get_center()[p_axis]
		var dir01: float = 1.0 if c1 >= c0 else -1.0
		var face0: float = box.position[p_axis] if dir01 > 0.0 else box.end[p_axis]
		var face1: float = box.end[p_axis] if dir01 > 0.0 else box.position[p_axis]
		var porthole_corners := PackedVector3Array(_porthole_corners(door))
		var frame_corners := PackedVector3Array()
		if door != null and box.size.y < 0.5:
			frame_corners = PackedVector3Array(_corners((door._rest * door._box).grow(STEREO_MARGIN)))
		var i := portals.size()
		_of[r0].append(i)
		_of[r1].append(i)
		# Corners are packed arrays, so each look moves them into the eye's frame in one call (_through).
		# The doorway groups' keys are made here once, not every frame.
		portals.append({
			"rooms": p.rooms, "box": box, "corners": PackedVector3Array(_corners(box.grow(STEREO_MARGIN))),
			"door": door, "shutter": shutter, "missing_barrier": missing,
			"axis": p_axis, "dir": {r0: dir01, r1: -dir01},
			"face": {r0: face0, r1: face1},
			"jamb": {r0: PackedVector3Array(_face_corners(box, p_axis, face0, STEREO_MARGIN)), r1: PackedVector3Array(_face_corners(box, p_axis, face1, STEREO_MARGIN))},
			"porthole": porthole_corners, "frame": frame_corners,
			"key": {r0: "door %d %s" % [i, r0], r1: "door %d %s" % [i, r1]},   # the doorway group of each side
		})
		_number_of_key["door %d %s" % [i, r0]] = _number[r0]
		_number_of_key["door %d %s" % [i, r1]] = _number[r1]
		_shutter_of.append(shutter)
		if door or shutter:
			_barriers.append(i)
	_looked_shut.resize(portals.size())
	for room: String in _names:
		var next := PackedInt32Array()
		for i: int in _of[room]:
			next.append(i)
			next.append(_number[portals[i].rooms[1] if portals[i].rooms[0] == room else portals[i].rooms[0]])
		_next_doors.append(next)
	_wanted.resize(_names.size())
	_awake.resize(_names.size())
	_awake.fill(1)   # at first every room is awake (_sort_nodes)
	_unwanted.resize(_names.size())
	_unwanted.fill(-1)
	for w: Dictionary in layout.get("windows", []):
		if not rooms.has(w.room):
			continue
		var box := AABB(_point(w.box[0]), _point(w.box[1]) - _point(w.box[0]))
		var axis := 0 if box.size.x < box.size.z else 2   # the thin way: through the wall
		var out := 1 if box.get_center()[axis] > rooms[w.room].get_center()[axis] else -1
		var face: float = box.end[axis] if out > 0 else box.position[axis]
		var across := Vector2i(1, 2) if axis == 0 else Vector2i(0, 1)
		var low := Vector2(box.position[across.x], box.position[across.y]) - Vector2.ONE * EYES
		var high := Vector2(box.end[across.x], box.end[across.y]) + Vector2.ONE * EYES
		_windows_of[w.room].append(windows.size())
		windows.append({"room": w.room, "box": box, "center": box.get_center(), "corners": _corners(box), "axis": axis, "out": out, "face": face, "across": across, "low": low, "high": high,
				"points": PackedVector3Array(_corners(box)), "key": "window %d" % windows.size(), "outside": _outside_of(w.room, axis, out, face)})
		var outside := box.get_center()   # the middle of its outside face: in a yard's box, or a wall's thickness short of it
		outside[axis] = face
		for yard: String in layout.get("yards", {}):
			if yard != w.room and rooms.has(yard):
				var in_yard: bool = rooms[yard].grow(WALLS).has_point(outside)
				if not in_yard:
					for ab: AABB in _also.get(yard, []):
						if ab.grow(WALLS).has_point(outside):
							in_yard = true
							break
				if in_yard:
					_windows_into[yard] = _windows_into.get(yard, []) + [windows.size() - 1]
	_sort_nodes(layout.get("roofs", []))
	on = true
	for room: String in live:   # switched on while the house was loading (a TV's autostart)
		_glass(room)


# Weather also installs indoor effects after the room lists are built. Keep
# one slot for a returning pool, even across Tidy or complete evaporation.
func add_room_effect(room: String, visual: VisualInstance3D, previous := -1) -> int:
	if not on or not _key_of.has(room):
		return -1
	if visual.has_meta("room_view"):
		return visual.get_meta("room_view")
	if previous >= 0 and (not is_instance_valid(_nodes[previous]) or _nodes[previous].is_queued_for_deletion()):
		_nodes[previous] = visual
		_layers[previous] = visual.layers
		visual.set_meta("room_view", previous)
		if not _shown[previous]:
			visual.layers = hidden_layer
		return previous
	var n := _index(visual)
	_wants.append(0)
	_shown.append(1)
	_join_room(room, n)
	return n


func _join_room(room: String, n: int) -> void:
	var key: String = _key_of[room]
	_groups[key].append(n)
	if drawn.has(key) or (_held.has(key) and not _early.has(key)):
		_wants[n] += 1
		if not _shown[n]:
			_nodes[n].layers = _layers[n]
			_shown[n] = 1
	elif _wants[n] == 0:
		_nodes[n].layers = hidden_layer
		_shown[n] = 0


# This part is drawn on other layers from now on, also when its room comes back into view.
func relayer(visual: VisualInstance3D, layers: int) -> void:
	visual.layers = layers
	if on and visual.has_meta("room_view"):
		var n: int = visual.get_meta("room_view")
		_layers[n] = layers
		if not _shown[n]:
			visual.layers = hidden_layer


# ---------- the cars of the town ----------

# A car of the town is a small room of its own: what works in it sleeps and wakes by its box, wherever it stands. What
# is drawn of it stays with the room that `behaviour` belongs to, also what was made since the rooms were listed.
func own_room(key: String, top: Node, behaviour: Node, box: AABB) -> void:
	if not on:
		return
	var home := String(behaviour.get_meta("room").name)
	var looks := PackedInt32Array()
	for vi: VisualInstance3D in _visuals(top) + _visuals(behaviour):
		looks.append(add_room_effect(home, vi))
	_looks_of[key] = looks
	var inside := func(w: Node) -> bool: return top.is_ancestor_of(w) or behaviour.is_ancestor_of(w)
	_workers[key] = _workers[home].filter(inside)
	_workers[home] = _workers[home].filter(func(w: Node) -> bool: return not inside.call(w))
	_number[key] = _names.size()
	_names.append(key)
	_woken.append(box)
	_next_doors.append(PackedInt32Array())
	_wanted.append(0)
	_awake.append(1)
	_unwanted.append(-1)
	move_room(key, box)
	_wake(key, true)


# It stands here now. Three metres round it are near enough to wake it.
func move_room(key: String, box: AABB) -> void:
	if on:
		_woken[_number[key]] = box.grow(3.0)


# Away from the room it is listed in it is always drawn.
func keep_drawn(key: String, always: bool) -> void:
	if on:
		_want(_looks_of[key], 1 if always else -1)


# This thing has left its room without a hand: a car takes it along. It is drawn wherever it is, in every room it passes
# through, until the car lets it out or a hand takes it.
func adrift(thing: Holdable, rides := true) -> void:
	if _entry_of.has(thing):
		_entry_of[thing].adrift = rides
		if rides:
			_loose_at(_entry_of[thing], "", true)


# A wet pane belongs to the same two views as the glass itself. In
# particular a yard still needs the rain on an impostor window.
func add_window_effect(i: int, visual: VisualInstance3D) -> void:
	var n := add_room_effect(windows[i].room, visual)
	if n < 0:
		return
	for yard: String in _windows_into:
		if _key_of.has(yard) and _windows_into[yard].has(i):
			_join_room(yard, n)


# Weather builds its batches after begin(), before the first view. A leaf
# can travel from one yard to the other, so either yard can show the batch.
func add_yard_visual(visual: VisualInstance3D) -> void:
	if not on or visual.has_meta("room_view"):
		return
	var n := _index(visual)
	_wants.append(0)
	_shown.append(1)
	for room: String in _yards:
		if _key_of.has(room):
			_groups[_key_of[room]].append(n)
			_wants[n] += 1


# Only the walkable extra strips can join yards. Their much larger sky/view
# boxes can overlap through walls. Keep both ends of the approach so a look
# from the middle of the street cannot go diagonally through the house.
func _join_yards() -> void:
	for room: String in _yards:
		for other: String in _yards:
			if room == other or not rooms.has(room) or not rooms.has(other):
				continue
			for path: AABB in _also[room]:
				for destination: AABB in _also[other]:
					if not path.intersects(destination):
						continue
					var seam := path.intersection(destination)
					var axis := 0 if seam.size.x < seam.size.z else 2
					var home: AABB = rooms[room]
					var way := signf(seam.get_center()[axis] - home.get_center()[axis])
					var entry := minf(path.end[axis], home.position[axis]) if way < 0.0 else maxf(path.position[axis], home.end[axis])
					var exit_at := seam.end[axis] if way < 0.0 else seam.position[axis]
					if not _yard_passages.has(room):
						_yard_passages[room] = []
					_yard_passages[room].append({
						"other": other, "axis": axis, "way": way, "entry": entry,
						"near": PackedVector3Array(_face_corners(seam, axis, entry, STEREO_MARGIN)),
						"far": PackedVector3Array(_face_corners(seam, axis, exit_at, STEREO_MARGIN)),
					})


# This is a sight line, not another starting room. Do not wake distant
# props or open new views into the house through all of the other windows.
func _look_along_path(room: String, whole: PackedVector2Array, to_view: Transform3D) -> void:
	for path: Dictionary in _yard_passages[room]:
		if _seen.has(path.other):
			continue
		var patch := whole
		if (path.entry - _eye[path.axis]) * path.way > STEREO_MARGIN:
			patch = _through(path.near, whole, to_view)
		if not patch.is_empty() and not _through(path.far, patch, to_view).is_empty():
			_seen[path.other] = true


# The manifest references a spec ID, independent of Godot's display names.
# Older imports have no ID. Bind their closed geometry at the passage instead.
func _portal_leaf(reference: Array, box: AABB, shutter: bool) -> Node:
	var room: Node3D = _scenes[reference[0]][0]
	var candidates: Array = _scenes[reference[0]] if shutter else get_tree().get_nodes_in_group(Holdable.GROUP)
	var closest: Node
	var distance := INF
	for node: Node in candidates:
		var part: Node3D
		var center: Vector3
		if shutter and node.has_method("shut") and node.has_method("closed_center"):
			part = node.prop
			center = node.closed_center()
		elif not shutter and node is Door and room.is_ancestor_of(node.part):
			part = node.part
			center = node._rest * node._box.get_center()
		else:
			continue
		var info := House.extras(part)
		if info.has("portal_key"):
			if info.portal_key == reference[1]:
				return node
		elif box.grow(0.25).has_point(center):
			var separation := center.distance_squared_to(box.get_center())
			if separation < distance:
				closest = node
				distance = separation
	return closest


static func _standing_door_across(all_doors: Array, box: AABB) -> Door:
	var best: Door = null
	var best_d := INF
	var center := box.get_center()
	for d: Door in all_doors:
		if d.entrance or Doorways.hung_in_wall(d):
			continue
		if Doorways.stands_across(d, box):
			var dist := (d.body.global_transform * d._box.get_center()).distance_squared_to(center)
			if dist < best_d:
				best_d = dist
				best = d
	return best


static func _porthole_corners(door: Door) -> Array:
	if door == null or door.part == null:
		return []
	var glass_box := AABB()
	var found := false
	for mi: MeshInstance3D in door.part.find_children("*", "MeshInstance3D", true, false):
		if "glass" in String(mi.name).to_lower() and mi.mesh != null:
			var gb := mi.global_transform * mi.mesh.get_aabb()
			glass_box = gb if not found else glass_box.merge(gb)
			found = true
	if not found:
		return []
	return _corners(glass_box.grow(STEREO_MARGIN))


static func _face_corners(box: AABB, axis: int, face_val: float, margin: float) -> Array:
	var b := box.grow(margin)
	var a1 := (axis + 1) % 3
	var a2 := (axis + 2) % 3
	var pts: Array = []
	for s1 in [b.position[a1], b.end[a1]]:
		for s2 in [b.position[a2], b.end[a2]]:
			var v := Vector3.ZERO
			v[axis] = face_val
			v[a1] = s1
			v[a2] = s2
			pts.append(v)
	return pts


static func _point(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])


static func _corners(box: AABB) -> Array:
	var corners := []
	for i in 8:
		corners.append(box.get_endpoint(i))
	return corners


# Who draws what. Each room draws what is under its nodes. A door is drawn with either room it opens
# into. A doorway (one room's side of a portal) draws that room's things that reach into it. Things
# that can leave their room (Holdable.roams: loose things, rags) are kept apart (_loose). Those a room
# put there are drawn with the room they lie in now; those a behaviour made (a record, a torn piece of
# paper) are always drawn.
func _sort_nodes(roofs: Array) -> void:
	var roaming := {}   # instance id of each thing that draws a roaming thing -> true
	var all_looks := {}   # what is seen of each roaming thing -> true
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h.roams():
			all_looks[h.seen()] = true
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if not h.roams():
			continue
		var looks: Node3D = h.seen()
		var home := ""
		for room: String in rooms:
			for top: Node in _scenes[room]:
				if top == looks or top.is_ancestor_of(looks):
					home = room
					break
			if home != "":
				break
		var entry := {"thing": h, "nodes": PackedInt32Array(), "home": home, "at": home, "key": _key_of.get(home, ""), "moved": false, "doors": [], "shown": true, "flying": false, "adrift": false, "last": Vector3.ZERO}
		for vi in _visuals(looks):
			roaming[vi.get_instance_id()] = true
			if home:   # a behaviour's own things are always drawn, so they need no list
				# A loose thing that rides on this one hangs under it in the tree (the coffee pot in its
				# maker, the lid on the barbecue). It is switched by its own entry alone: or carried off,
				# it would go out with the room the thing it rode on was left in.
				var owner: Node = vi
				while owner != looks and not all_looks.has(owner):
					owner = owner.get_parent()
				if owner == looks:
					entry.nodes.append(_index(vi))
		_loose.append(entry)
		_entry_of[h] = entry
		h.taken.connect(_carried_off.bind(entry))
		h.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _carried_off(null, entry))
		if h is Carried:   # a loose thing's body says when it falls asleep or wakes
			h.body.sleeping_state_changed.connect(_carried_rests.bind(entry))
	for room: String in rooms:
		var mine := PackedInt32Array()
		for top: Node in _scenes[room]:
			for vi in _visuals(top):
				# One combined floor, walls and fixed furniture mesh per
				# walkable shop. Keep it with the facade behind the glazing.
				if roaming.has(vi.get_instance_id()):
					continue
				if _town_boxes.has(room):
					if vi.name == &"StaticBatch":
						continue
					if vi is MeshInstance3D and not vi.has_meta("batched") and vi.visibility_range_end == 0:
						_town_detail(vi)
				mine.append(_index(vi))
		_groups["room " + room] = mine
		var workers := []
		for h in get_tree().get_nodes_in_group(Holdable.GROUP) + get_tree().get_nodes_in_group(PushButton.GROUP) + get_tree().get_nodes_in_group(RESTS):
			var anchor: Node = h.seen() if h is Holdable and h.roams() else h   # a loose thing's body lives outside its room; what you see of it is in it
			if _scenes[room].any(func(top: Node) -> bool: return top == anchor or top.is_ancestor_of(anchor)):
				workers.append(h)
		_workers[room] = workers
		awake[room] = true
	for i in portals.size():
		var p: Dictionary = portals[i]
		var near: AABB = p.box.grow(0.1)
		if p.door or p.shutter:   # the door, with its knobs and outlines, belongs to both rooms
			var leaf := PackedInt32Array()
			for vi in _visuals(p.door.part if p.door else p.shutter.prop):
				leaf.append(_index(vi))
			for room: String in p.rooms:
				_groups["room " + room] += leaf
		for room: String in p.rooms:
			var side := PackedInt32Array()
			for n in _groups["room " + room]:
				if _nodes[n].get_aabb().size != Vector3.ZERO and near.intersects(_nodes[n].global_transform * _nodes[n].get_aabb()):
					for vi in _visuals(_nodes[n]):   # with what hangs on it
						# but not a loose thing that hangs on it (the phone's handset, a rack's magazines):
						# its own entry switches it. In a doorway's group too, it would be put away with
						# the doorway, though its room is in full view.
						if not roaming.has(vi.get_instance_id()):
							side.append(_index(vi))
			_groups[p.key[room]] = side
			for entry: Dictionary in _loose:
				if entry.home == room and entry.nodes.size() > 0 and near.intersects(_nodes[entry.nodes[0]].global_transform * _nodes[entry.nodes[0]].get_aabb()):
					entry.doors.append(p.key[room])
	# Exterior window panes belong to BOTH their indoor room and the outdoor yard they face so that when
	# a distant building's interior room is culled (> window_cull_dist), its 2-triangle 3D interior-mapping
	# window quad stays visible on the building facade.
	for yard: String in _windows_into:
		if not _groups.has("room " + yard):
			continue
		var yard_panes := PackedInt32Array()
		for wi: int in _windows_into[yard]:
			var w: Dictionary = windows[wi]
			if not _scenes.has(w.room):
				continue
			var hole: AABB = (w.box as AABB).grow(WALLS)
			var room_root: Node3D = _scenes[w.room][0]
			for vi in _visuals(room_root):
				if vi.get_meta("window_pane", false) and hole.has_point(vi.get_meta("window_anchor", vi.global_position)):
					var idx := _index(vi)
					if not (idx in yard_panes):
						yard_panes.append(idx)
		if not yard_panes.is_empty():
			_groups["room " + yard] += yard_panes
	if Settings.pc_detail:
		_lend_shells(roofs)
	# Each thing once in a group. A doorway takes what hangs on each thing near it, and a door's leaf is
	# in its own room already, so the same thing could be found twice: then it would be walked over twice
	# every time the group comes into view or goes.
	var mark := PackedByteArray()
	mark.resize(_nodes.size())
	for g: String in _groups.keys():
		var once := PackedInt32Array()
		for n in _groups[g]:
			# A merged source keeps its bounds for doorway membership and
			# collision, but has no rendering base. Only switch the batch.
			if mark[n] == 0 and not _nodes[n].has_meta("batched"):
				mark[n] = 1
				once.append(n)
		for n in once:
			mark[n] = 0
		_groups[g] = once
	for entry: Dictionary in _loose:
		_file_loose(entry, true)
	_wants.resize(_nodes.size())
	_wants.fill(0)
	_shown.resize(_nodes.size())
	_shown.fill(1)
	# Keep the source bounds indexed for doorways and later attachments,
	# but park the empty instances once for the lifetime of their batch.
	for n in _nodes.size():
		if _nodes[n].has_meta("batched"):
			_nodes[n].layers = hidden_layer
			_shown[n] = 0
	for g: String in _groups:   # at first every room is drawn
		if g.begins_with("room "):
			drawn[g] = true
			for n in _groups[g]:
				_wants[n] += 1


# Half of the house stands in the front yard's scene and half in the back yard's. From one yard you see the
# other half over the roof and past the corner, also while the side path is out of view (_look_along_path): its
# walls, its gable, its chimney. So two yards that a path joins lend each other what stands on the house: the
# merged walls and the roofs over the rooms, five surfaces. The car, the porch and the bushes stay with their yard.
# The headset's light look goes without: nobody has measured there what it costs.
func _lend_shells(roofs: Array) -> void:
	for yard: String in _yard_passages:
		for path: Dictionary in _yard_passages[yard]:
			var other: Node = _scenes[path.other][0]
			var shell: Array[Node] = [other.get_node_or_null(^"StaticBatch"), other.get_node_or_null(^"Lines"),
					_scenes[path.other][1].get_node_or_null(^"Ink")]   # the last two only draw with the outlines on
			for roof: Dictionary in roofs:
				if roof.room == path.other and _over_a_room(AABB(_point(roof.box[0]), _point(roof.box[1]) - _point(roof.box[0]))):
					shell.append(other.get_node_or_null(NodePath(String(roof.name))))
			for part: Node in shell:
				if part:
					for vi in _visuals(part):
						_groups[_key_of[yard]].append(_index(vi))


func _over_a_room(roof: AABB) -> bool:
	for room: String in rooms:
		if not _yards.has(room) and not _town_boxes.has(room) and rooms[room].get_center().y < roof.position.y \
				and Rect2(roof.position.x, roof.position.z, roof.size.x, roof.size.z).intersects(
						Rect2(rooms[room].position.x, rooms[room].position.z, rooms[room].size.x, rooms[room].size.z)):
			return true
	return false


# Unbatched fittings (doors, drawers, their ink) used to appear together
# with the room. Fade by each piece's bounds on the way across the street.
# Leave loose props and meshes with their own distance settings alone.
func _town_detail(part: MeshInstance3D) -> void:
	var radius := minf(6.0, part.get_aabb().size.length() * .5)
	part.visibility_range_end = 34.0 + radius
	part.visibility_range_end_margin = 7.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		# Same depth rule as the movable props in House.set_distance_lod.
		if part.mesh and part.mesh.get_surface_count() > 1:
			part.visibility_range_end = maxf(34.0 + radius, part.get_aabb().size.length() * 128.0)
			part.visibility_range_end_margin = 2.0
		else:
			part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _visuals(top: Node) -> Array:
	var found := top.find_children("*", "VisualInstance3D", true, false)
	if top is VisualInstance3D:
		found.push_front(top)
	return found


func _index(vi: VisualInstance3D) -> int:
	if vi.has_meta("room_view"):
		return vi.get_meta("room_view")
	vi.set_meta("room_view", _nodes.size())
	_nodes.append(vi)
	_layers.append(vi.layers)
	return _nodes.size() - 1


# The rooms a point is in or next to.
func rooms_at(point: Vector3) -> Array:
	var found := []
	for room: String in rooms:
		for box: AABB in _near_boxes[room]:
			if box.has_point(point):
				found.append(room)
				break
	return found


# Signed depth in the physical room, including its extra yard volumes.
func depth_in(room: String, point: Vector3) -> float:
	var depth := _box_depth(rooms[room], point)
	for box: AABB in _also[room]:
		depth = maxf(depth, _box_depth(box, point))
	return depth


static func _box_depth(box: AABB, point: Vector3) -> float:
	var inside := (point - box.position).min(box.end - point)
	return minf(inside.x, minf(inside.y, inside.z))


# The rooms that share an opening with this one, whether its door is open or shut.
func neighbours(room: String) -> Array:
	var found := []
	for i in _of.get(room, []):
		var p: Dictionary = portals[i]
		found.append(p.rooms[1] if p.rooms[0] == room else p.rooms[0])
	return found


func _camera() -> Camera3D:
	return film if film else get_viewport().get_camera_3d()


func _process(_dt: float) -> void:
	if not on:
		return
	var camera := _camera()
	if camera == null:
		return
	if _moved(camera):   # a head held still sees what it saw: no need to look again
		look(camera)
		if Engine.get_process_frames() >= _ahead_at:
			_look_ahead()
	_draw()
	_settle_flying()
	_rest(camera)


# Whether the view may have changed since the last look: the eye moved or turned more than a little,
# the view is another camera's or a different width, or an opening was shut or opened. The eye may
# move LOOK_MOVE and turn LOOK_TURN from where it last looked from, not from the last frame, so small
# moves never add up. The look keeps far wider margins than that for the two eyes.
func _moved(camera: Camera3D) -> bool:
	# Walking already requires a look. Let it read the doors once.
	if camera.get_instance_id() != _looked_camera:
		return true
	var from := camera.global_transform
	if from.origin.distance_squared_to(_looked_from.origin) > LOOK_MOVE * LOOK_MOVE \
			or from.basis.z.dot(_looked_from.basis.z) < LOOK_TURN or from.basis.y.dot(_looked_from.basis.y) < LOOK_TURN:
		return true
	for i in _barriers:
		if (1 if _shut(portals[i]) else 0) != _looked_shut[i]:
			return true
	return _view_size(camera) != _looked_with


# A door nearer shut than SHUT, or a shut roll-up door: what is behind it is hidden.
func _shut(p: Dictionary) -> bool:
	return (p.door and absf(p.door.angle()) < SHUT) or (
			p.shutter and p.shutter != staged_shutter and p.shutter.shut())


# How wide the view is, as tangents to each side and up and down.
func _view_size(camera: Camera3D) -> Vector2:
	if camera is XRCamera3D and get_viewport().use_xr:
		return XR_TAN
	# A flat camera: the dev shot, the desktop window, a film in a picture of its own.
	var size := camera.get_viewport().get_visible_rect().size
	var up := tan(deg_to_rad(camera.fov) * 0.5) * 1.1
	return Vector2(up * size.x / maxf(size.y, 1.0), up) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(up, up * size.y / maxf(size.x, 1.0))


# What can be seen from this camera: fills _seen (whole rooms) and _doorways (shut doors in view).
# From outside every room, everything is drawn.
func look(camera: Camera3D) -> void:
	if hidden_layer and camera.get_instance_id() != _looked_camera:
		camera.cull_mask &= ~camera_exclusions
	var eye := camera.global_transform
	_looked_from = eye
	_looked_with = _view_size(camera)
	_looked_camera = camera.get_instance_id()
	for i in _barriers:
		_looked_shut[i] = 1 if _shut(portals[i]) else 0
	var start := rooms_at(eye.origin)
	_inner.clear()
	for room: String in start:
		if depth_in(room, eye.origin) >= -STEREO_MARGIN:
			_inner.append(room)
	if _inner.is_empty():
		_inner.append_array(start)
	_look_from(eye, _looked_with, _inner)
	_new_look = true
	if hidden_layer and _in_town:
		_shade_rooms(eye.origin)


# Finds out when the things in the rooms can stand in the sun. `suns` says where it is in each part of the day: the way
# to it, a few times. Every opening counts, also a shut door, and one into the next room too: the sun may come in
# through that room's window.
func find_shade(suns: Array) -> void:
	if not on or not hidden_layer:
		return
	var hung := {}   # what hangs on a hinge swings as far as it is long
	for h: Node in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Hinge:
			for vi in _visuals(h.part):
				hung[vi] = true
	for room: String in rooms:
		if _yards.has(room) or room == "garage":   # the garage door lets the sun in as far as the car, which drives away
			continue
		var inside: AABB = rooms[room]
		var holes := []
		for i: int in _of[room]:
			holes.append([portals[i].box, portals[i].axis])
		if _town_boxes.has(room):   # its street door and shop window are in no list: take the whole wall to the south
			holes.append([AABB(inside.position + Vector3(0, 0, inside.size.z), Vector3(inside.size.x, inside.size.y, .06)), 2])
		for i: int in _windows_of[room]:
			if windows[i].axis == 0 or not _town_boxes.has(room):
				holes.append([windows[i].box, windows[i].axis])
		inside = inside.grow(.03)
		var beams := suns.map(func(part: Array) -> Array:
			var found := []
			for sun: Vector3 in part:
				for hole: Array in holes:
					if _in_beam(hole[0], hole[1], sun, inside):
						found.append(hole + [sun])
			return found)
		var group: PackedInt32Array = _groups["room " + room].duplicate()
		for entry: Dictionary in _loose:
			if entry.home == room:
				group.append_array(entry.nodes)
		for n in group:
			var thing := _nodes[n] as GeometryInstance3D
			if thing == null or thing is SoftBody3D or _layers[n] != 1:
				continue
			var box := thing.global_transform * thing.get_aabb()
			if not inside.encloses(box):   # a wall, or what lies out on the lawn
				continue
			box = box.grow(maxf(SWING, box.get_longest_axis_size()) if hung.has(thing) else SWING)
			var layers := INDOORS
			for i in beams.size():
				if beams[i].any(func(beam: Array) -> bool: return _in_beam(beam[0], beam[1], beam[2], box)):
					layers |= 1 << 3 + i
			relayer(thing, layers)


# Whether a beam from this sun can reach anything in `box` through an opening.
func _in_beam(hole: AABB, axis: int, sun: Vector3, box: AABB) -> bool:
	if absf(sun[axis]) < .01:
		return false
	var half := box.size * .5
	var at := box.position + half
	var way := hole.get_center()[axis] - at[axis]
	if way * signf(sun[axis]) < -half[axis]:
		return false   # the opening lies behind it
	# Where the box shows on the opening, seen from the sun.
	var along := sun / sun[axis]
	at += along * way - hole.get_center()
	for other in 3:
		if other != axis and absf(at[other]) > hole.size[other] * .5 + half[other] + absf(along[other]) * half[axis]:
			return false
	return true


func _shade_rooms(eye: Vector3) -> void:
	for room: String in _town_boxes:
		var box: AABB = rooms[room]
		var far := eye.distance_to(eye.clamp(box.position, box.end))
		if _unshaded.has(room):
			if far < SHADE_NEAR:
				_shading[room] = -1
			elif far > SHADE_FAR and _shading.get(room, 0) < 0:
				_shading[room] = 0
		elif far > SHADE_FAR:
			_unshaded[room] = []
			_shading[room] = 0


# At most `most` things a frame, so that walking up to a shop is not one slow frame.
func _shade_more(most: int) -> void:
	for room: String in _shading.keys():
		var quiet: Array = _unshaded[room]
		var group: PackedInt32Array = _groups[_key_of[room]]
		var k: int = _shading[room]
		while most > 0 and k < 0 and not quiet.is_empty():
			var back: VisualInstance3D = _nodes[quiet.pop_back()]
			if is_instance_valid(back):
				(back as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			most -= 1
		while most > 0 and k >= 0 and k < group.size():
			if is_instance_valid(_nodes[group[k]]):
				var thing := _nodes[group[k]] as GeometryInstance3D
				if thing and thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					quiet.append(group[k])
					most -= 1
			k += 1
		if k >= 0:
			_shading[room] = k
		if k >= group.size() or (k < 0 and quiet.is_empty()):
			_shading.erase(room)
			if k < 0:
				_unshaded.erase(room)
		if most <= 0:
			return


# The look itself, from the eye at `eye` in the rooms `from`: fills _seen, _seen_portal, _doorways and
# impostor_rooms. In no room, everything is drawn.
func _look_from(eye: Transform3D, tan_half: Vector2, from: Array) -> void:
	_seen.clear()
	_seen_portal.clear()
	impostor_rooms.clear()
	_doorways.clear()
	_explored.clear()
	_eye = eye.origin
	if _in_town:
		# A doorway onto the street has no second room. Keep its interior
		# within sight of the sidewalk, and leave distant fixtures asleep.
		for room: String in _town_boxes:
			if _town_boxes[room].has_point(_eye):
				_seen[room] = true
		if from.is_empty() or _town_boxes.has(from[0]):
			_seen["front-porch"] = true
			_seen["back-yard"] = true
			if from.is_empty():
				# The street can only see inside 742 through a yard opening.
				# Reuse the same portal test as someone standing on the lawn.
				if absf(_eye.x - 7.0) > 20.0 or absf(_eye.z) > 27.0:
					return
				from = ["front-porch" if _eye.z > 0 else "back-yard"]
	if from.is_empty():
		for room: String in rooms:
			_seen[room] = true
			_seen_portal[room] = true
		return
	var to_view := eye.translated_local(Vector3(0, 0, BEHIND)).affine_inverse()
	var whole := PackedVector2Array([
		Vector2(-tan_half.x, -tan_half.y),
		Vector2(tan_half.x, -tan_half.y),
		Vector2(tan_half.x, tan_half.y),
		Vector2(-tan_half.x, tan_half.y),
	])
	for room: String in from:
		_seen[room] = true
		_seen_portal[room] = true
	for room: String in from:
		if _yard_passages.has(room):
			_look_along_path(room, whole, to_view)
		_look_through(room, whole, -1, 0, to_view, false)
		for i: int in _windows_into.get(room, []):
			_look_in(i, whole, to_view)


# Within EARLY_NEAR of an open doorway, look as if the eye were already in the room beyond it, and
# switch on what that finds a few hundred things a frame (_show_early). By the time the eye is in that
# room, what it sees from there is drawn already, so stepping through is not one slow frame. What is
# shown early and never seen is put away HIDE_AFTER frames later. A shut door is not looked past: what
# is behind it stays put away until it opens.
func _look_ahead() -> void:
	var origin := _looked_from.origin
	var from: Array = []
	for room: String in _inner:
		for i: int in _of[room]:
			var p: Dictionary = portals[i]
			var beyond: String = p.rooms[1] if p.rooms[0] == room else p.rooms[0]
			if _looked_shut[i] == 0 and not _inner.has(beyond) and not from.has(beyond) and (p.box as AABB).grow(EARLY_NEAR).has_point(origin):
				from.append(beyond)
	if from.is_empty():   # near no open doorway
		return
	_ahead_at = Engine.get_process_frames() + EARLY_EVERY
	var kept := [_seen, _seen_portal, _doorways, impostor_rooms, _explored]   # this frame's own look
	_seen = {}
	_seen_portal = {}
	_doorways = {}
	impostor_rooms = {}
	_explored = {}
	_look_from(_looked_from, _looked_with, from)
	var ahead := _seen
	var ahead_doorways := _doorways
	_seen = kept[0]
	_seen_portal = kept[1]
	_doorways = kept[2]
	impostor_rooms = kept[3]
	_explored = kept[4]
	for room: String in ahead:
		_show_early(_key_of[room])
	for d: String in ahead_doorways:
		_show_early(d)


func _look_through(room: String, view: PackedVector2Array, came: int, deep: int, to_view: Transform3D, via_window := false) -> void:
	if deep >= ROOMS_DEEP or view.size() < 3:
		return
	for i: int in _of[room]:
		if i == came:
			continue
		var p: Dictionary = portals[i]
		var beyond: String = p.rooms[1] if p.rooms[0] == room else p.rooms[0]
		var axis: int = p.axis
		var dir_to: float = p.dir[room]
		var face_beyond: float = p.face[beyond]
		# Reject impossible 180-degree U-turn portals when the eye is already past the far jamb on `beyond`'s side.
		if (face_beyond - _eye[axis]) * dir_to < -STEREO_MARGIN:
			continue
		var through := _through(p.corners, view, to_view)
		if through.is_empty():   # not in view
			continue
		if _looked_shut[i] == 1:   # a shut door: only its doorway shows, and through a glass pane in it, the room
			_doorways[p.key[beyond]] = true
			if p.door and not p.porthole.is_empty():
				# Only the inside of the front viewer is clear. A tiny
				# sightline needn't keep the yard awake across the hall.
				if p.door.entrance and (not _yards.has(beyond) or _eye.distance_squared_to(p.porthole[0]) > 0.64):
					continue
				var port_poly := _through(p.porthole, through, to_view)
				if port_poly.size() >= 3 and not (via_window and _yards.has(beyond)):
					var pbox: AABB = p.box
					var dist := _eye.distance_to(_eye.clamp(pbox.position, pbox.end))
					if dist <= window_cull_dist or (live.has(beyond) and _shows_screen(beyond, pbox.get_center())):
						_seen[beyond] = true
						_seen_portal[beyond] = true
						if dist <= window_arch_dist and _first_view(beyond, port_poly):
							_look_through(beyond, port_poly, i, maxi(deep + 1, ROOMS_DEEP - 1), to_view, via_window)
			continue
		if via_window and _yards.has(beyond):   # peering in through an exterior window never chains back out into another outdoor yard
			continue
		_seen[beyond] = true
		if not via_window:
			_seen_portal[beyond] = true
		var deep_poly := _through(p.jamb[room], through, to_view)
		if not deep_poly.is_empty():
			deep_poly = _through(p.jamb[beyond], deep_poly, to_view)
		if not deep_poly.is_empty() and not p.frame.is_empty() and not p.box.grow(0.35).has_point(_eye):
			deep_poly = _through(p.frame, deep_poly, to_view)
		if deep_poly.is_empty() or not _first_view(beyond, deep_poly):   # nothing more, or seen through as much already
			continue
		_look_through(beyond, deep_poly, i, deep + 1, to_view, via_window)
	if not via_window and deep <= 1:
		for i: int in _windows_of[room]:
			var w: Dictionary = windows[i]
			var through := _through(w.points, view, to_view)
			if through.size() >= 3:
				_look_out(i, through, to_view)


# Whether `poly` shows more of a room (or out of a window) than the views already looked through into it
# this frame. If it does, it is kept with them, and the caller looks on through it.
func _first_view(key: String, poly: PackedVector2Array) -> bool:
	var tried: Array = _explored.get(key, [])
	for seen: PackedVector2Array in tried:
		if _poly_encloses(seen, poly):
			return false
	tried.append(poly)
	_explored[key] = tried
	return true


# In through a window, from the yard it opens on:
# - Close (<= window_arch_dist): draw the room and up to 2 interior portal hops behind it.
# - Mid (window_arch_dist..window_cull_dist): draw the window's own room without chaining deeper through
#   2nd/3rd-hop interior arches while window_glass.gdshader smoothly cross-fades in (fade_start..fade_end).
# - Far (> window_cull_dist, a high sill or a steep sidewalk grazing angle): skip the 3D interior room
#   completely and let the window's 2-triangle 3D Stereoscopic Interior Mapping shader stand in for it.
func _look_in(i: int, view: PackedVector2Array, to_view: Transform3D) -> void:
	var window: Dictionary = windows[i]
	var perp: float = (_eye[window.axis] - window.face) * window.out
	if perp <= 0.0:   # the eye is not out in front of its wall
		return
	var through := _through(window.points, view, to_view)
	if through.size() < 3:   # not in view
		return
	var wbox: AABB = window.box
	var nearest := _eye.clamp(wbox.position, wbox.end)
	var dist := _eye.distance_to(nearest)
	var center_dist := maxf(_eye.distance_to(window.center), 0.001)
	var cos_inc := perp / center_dist
	var below_sill := wbox.position.y - _eye.y
	var to_screen := live.has(window.room) and _shows_screen(window.room, window.center)   # the distance tier doesn't hide it
	if (dist > window_cull_dist and not to_screen) or below_sill > window_high_sill or (dist > window_graze and cos_inc < 0.18):
		if not _seen.has(window.room):
			impostor_rooms[window.room] = true
		return
	_seen[window.room] = true
	impostor_rooms.erase(window.room)
	if dist > window_arch_dist:   # far: only a live room next door is looked for
		if not live.is_empty():
			_look_live(window.room, through, to_view)
		return
	if not _first_view(window.room, through):   # seen through as much already
		return
	_explored[window.key] = [view]   # the eye is out here already: no looking back out through it
	_look_through(window.room, through, -1, maxi(1, ROOMS_DEEP - 1), to_view, true)


# From far outside, through a window into `room`: a live room next to it is drawn when the opening between
# them shows through the window, is not shut, and is in front of its screen.
func _look_live(room: String, view: PackedVector2Array, to_view: Transform3D) -> void:
	for i: int in _of[room]:
		var p: Dictionary = portals[i]
		var beyond: String = p.rooms[1] if p.rooms[0] == room else p.rooms[0]
		if live.has(beyond) and _looked_shut[i] == 0 and _shows_screen(beyond, (p.box as AABB).get_center()) \
				and not _through(p.corners, view, to_view).is_empty():
			_seen[beyond] = true


# Out through a window: the rooms whose outside walls are in this view, out beyond the window's wall,
# are drawn. Only the part of each room's box beyond the plane of that wall is measured, and only if
# it lines up with the window's opening as the eye sees it (_lines_up). Which parts of which rooms
# stand out beyond the wall does not change, so begin() lists them once (_outside_of).
func _look_out(i: int, view: PackedVector2Array, to_view: Transform3D) -> void:
	var window: Dictionary = windows[i]
	if not _first_view(window.key, view):   # looked out through it as much already
		return
	# A distant interior has a painted stand-in. A yard seen from inside
	# has none, even through the arch between the TV and living rooms.
	var box: AABB = window.box
	var far := _eye.distance_to(_eye.clamp(box.position, box.end)) > window_cull_dist
	for outside: Array in window.outside:
		var room: String = outside[0]
		if _seen.has(room) or (far and not _yards.has(room)):
			continue
		if _lines_up(window, outside[1]) and not _through(outside[2], view, to_view).is_empty():
			_seen[room] = true


# The parts of the other rooms' boxes (with their outside walls) that stand out beyond a window's wall,
# in the order the rooms are listed: [room, the part as a box, its 8 corners].
func _outside_of(window_room: String, axis: int, out: int, face: float) -> Array:
	var found := []
	for room: String in rooms:
		# _look_from already selects the town interiors near the eye.
		# A window at 742 must not bring back fixtures across town.
		if room == window_room or _town_boxes.has(room):
			continue
		for outer_src: AABB in _outer_boxes[room]:
			# Only the part of the room's box out beyond the window's wall can be seen through the window.
			var outer: AABB = outer_src
			var near: float = maxf(outer.position[axis], face) if out > 0 else outer.position[axis]
			var far: float = outer.end[axis] if out > 0 else minf(outer.end[axis], face)
			if far - near <= 0.02:   # none of it stands past the wall's outside face
				continue
			outer.position[axis] = near
			outer.size[axis] = far - near
			found.append([room, outer, PackedVector3Array(_corners(outer))])
	return found


# Whether any of `box` (all of it out beyond the window's wall) can be seen from the eye through the
# window's opening. Each corner is brought straight in toward the eye until it meets the wall's
# outside face; if the patch they cover there misses the opening, none of the box shows through it.
# An eye right in the window opening (leaning out) sees everything.
func _lines_up(window: Dictionary, box: AABB) -> bool:
	var axis: int = window.axis
	var face: float = window.face
	var behind: float = (face - _eye[axis]) * window.out   # how far the eye is inside the wall's outside face
	if behind <= 0.0:
		return (window.box as AABB).grow(NEAR).has_point(_eye)
	var across: Vector2i = window.across
	var low := Vector2(INF, INF)
	var high := -low
	for i in 8:
		var corner := box.get_endpoint(i)
		var at := _eye + (corner - _eye) * ((face - _eye[axis]) / (corner[axis] - _eye[axis]))
		var flat := Vector2(at[across.x], at[across.y])
		low = low.min(flat)
		high = high.max(flat)
	var w_low: Vector2 = window.low
	var w_high: Vector2 = window.high
	return low.x < w_high.x and high.x > w_low.x and low.y < w_high.y and high.y > w_low.y


# Clips the convex 2D tangent polygon `view` against the 2D convex hull of `corners` in camera space.
# Returns an empty PackedVector2Array when invisible. The hull and the clip are Godot's own (C++), many
# times faster than the same in script; both give the polygon counter-clockwise, as _poly_encloses wants.
func _through(corners: PackedVector3Array, view: PackedVector2Array, to_view: Transform3D) -> PackedVector2Array:
	const NEAR_Z := -0.01
	var v := to_view * corners   # every corner into the eye's frame in one call
	var count := v.size()
	var behind := 0
	var pts := PackedVector2Array()
	for c: Vector3 in v:
		if c.z > NEAR_Z:
			behind += 1
		else:
			pts.append(Vector2(c.x, c.y) / -c.z)
	if behind == count:
		return PackedVector2Array()
	if behind > 0:   # cut the edges that cross from in front to behind where they cross
		var edges: Array[int] = BOX_EDGES if count == 8 else FACE_EDGES
		if count == 8 or count == 4:
			for e in range(0, edges.size(), 2):
				var a := v[edges[e]]
				var b := v[edges[e + 1]]
				if (a.z > NEAR_Z) == (b.z > NEAR_Z):
					continue
				var c := a.lerp(b, (NEAR_Z - a.z) / (b.z - a.z))
				pts.append(Vector2(c.x, c.y) / -NEAR_Z)
	if pts.size() < 3:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(pts)   # closed: its first point again at the end
	if hull.size() < 4:   # fewer than three corners: no area
		return PackedVector2Array()
	hull.resize(hull.size() - 1)
	var clipped := Geometry2D.intersect_polygons(view, hull)
	if clipped.is_empty():
		return PackedVector2Array()
	var out: PackedVector2Array = clipped[0]
	var m := out.size()
	if m < 3:
		return PackedVector2Array()
	var area2 := 0.0
	for k in m:
		area2 += out[k].cross(out[(k + 1) % m])
	if absf(area2) < 2e-6:
		return PackedVector2Array()
	return out


# The 12 edges of a box, as pairs of its corners (numbered as AABB.get_endpoint numbers them: an edge
# joins two corners whose numbers differ in one bit), and the 4 edges of a portal's face (_face_corners).
const BOX_EDGES: Array[int] = [0, 1, 0, 2, 0, 4, 1, 3, 1, 5, 2, 3, 2, 6, 3, 7, 4, 5, 4, 6, 5, 7, 6, 7]
const FACE_EDGES: Array[int] = [0, 1, 0, 2, 1, 3, 2, 3]


static func _poly_encloses(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	var on_n := outer.size()
	if on_n < 3 or inner.size() < 3:
		return false
	for p: Vector2 in inner:
		for i in on_n:
			var a := outer[i]
			var b := outer[(i + 1) % on_n]
			if (b - a).cross(p - a) < -1e-5:
				return false
	return true


# Draw what this frame's look found, and stop drawing the rest. Only what changed is touched. What
# comes into view is drawn now. What goes out of view stays drawn for HIDE_AFTER, and if it
# comes back before then nothing is touched at all; after that it is put away a few hundred a frame.
func _draw() -> void:
	_changed.clear()
	var frame := Engine.get_process_frames()
	if _new_look:
		_new_look = false
		_switch_groups(frame)
	# Even a stationary view must finish a crossing already in progress.
	_let_go(frame)
	_show_more(EARLY_PER_FRAME)
	_put_away(HIDE_PER_FRAME)
	if not _shading.is_empty():
		_shade_more(SHADE_PER_FRAME)


func _switch_groups(frame: int) -> void:
	var now := _next_drawn
	now.clear()
	for room: String in _seen:
		now[_key_of[room]] = true
	for d: String in _doorways:
		now[d] = true
	for g: String in now:
		if not drawn.has(g):
			_changed.append(g)
			if _held.erase(g):   # it was going, or was shown early: its things are on already,
				if _early.has(g):   # all but the last few, perhaps
					_want(_groups[g], 1, _early[g])
					_early.erase(g)
			else:
				_want(_groups[g], 1)
	for g: String in drawn:
		if not now.has(g):
			_changed.append(g)
			_held[g] = frame + HIDE_AFTER
			_release_at = mini(_release_at, frame + HIDE_AFTER)
	_next_drawn = drawn
	drawn = now
	for g: String in _changed:   # only the loose things whose drawing hangs on what changed
		var things: Dictionary = _loose_by.get(g, {})
		for thing: Object in things:
			_show_loose(things[thing])


# What is held past the frame `frame` is let go: its things go on the list to be put away. Of a group
# shown early, only as much as was switched on.
func _let_go(frame: int) -> void:
	# An early group can be extended or reclaimed before its deadline.
	# Only make a list of keys when something could actually expire.
	if frame < _release_at:
		return
	_release_at = 1 << 62
	for g: String in _held.keys():
		if _held[g] <= frame:
			_held.erase(g)
			var group: PackedInt32Array = _groups[g]
			_want(group, -1, 0, _early.get(g, group.size()))
			_early.erase(g)
			var things: Dictionary = _loose_by.get(g, {})   # its loose things were held with it
			for thing: Object in things:
				_show_loose(things[thing])
		else:
			_release_at = mini(_release_at, _held[g])


# A film can see across a street in a single cut. Use the normal doorway
# budget to prepare the next view without moving the eye or waking physics.
func prepare_rooms(names: Array) -> void:
	if on:
		for room: String in names:
			if _key_of.has(room):
				_show_early(_key_of[room])


# A group the eye will see in a moment, from the room it is stepping into (_look_ahead): it is held, and
# switched on a few hundred things a frame (_show_more), unless it is drawn or held already.
func _show_early(g: String) -> void:
	if drawn.has(g):
		return
	var until := Engine.get_process_frames() + HIDE_AFTER
	if _held.has(g):   # going, or shown early already: keep it a while longer
		_held[g] = maxi(_held[g], until)
		return
	_held[g] = until
	_release_at = mini(_release_at, until)
	_early[g] = 0


# Switch on more of what is shown early, at most `most` things this frame.
func _show_more(most: int) -> void:
	if _early.is_empty():
		return
	for g: String in _early.keys():
		var group: PackedInt32Array = _groups[g]
		var from: int = _early[g]
		var to := mini(group.size(), from + most)
		_want(group, 1, from, to)
		most -= to - from
		if to == group.size():
			_early.erase(g)
		else:
			_early[g] = to
		if most <= 0:
			return


# One more (or one less) group wants each thing in `group`, from `from` up to `to`.
func _want(group: PackedInt32Array, by: int, from := 0, to := -1) -> void:
	if to < 0:
		to = group.size()
	for k in range(from, to):
		var n := group[k]
		var was := _wants[n]
		_wants[n] = was + by
		if by > 0:
			if was == 0 and _shown[n] == 0:   # not still on from a moment ago
				_shown[n] = 1
				if is_instance_valid(_nodes[n]):
					_nodes[n].layers = _layers[n]
		elif was == 1:
			_to_hide.append(n)


# Put away up to `most` things that nothing wants: on no layer, no camera draws them. A thing wanted
# again before its turn is left as it is, so it costs nothing to draw it again.
func _put_away(most: int) -> void:
	var stop := mini(_hide_at + most, _to_hide.size())
	while _hide_at < stop:
		var n := _to_hide[_hide_at]
		_hide_at += 1
		if _wants[n] == 0 and _shown[n] == 1:
			_shown[n] = 0
			if is_instance_valid(_nodes[n]):   # gone: a cloth made afresh when the room was tidied
				_nodes[n].layers = hidden_layer | (_layers[n] & House.YARD_SURFACE) if hidden_layer else 0
	if _hide_at >= _to_hide.size():
		_to_hide.clear()
		_hide_at = 0
	elif _hide_at > 4096:   # keep the list short while it never quite runs out
		_to_hide = _to_hide.slice(_hide_at)
		_hide_at = 0


# Put away everything that nothing wants now, and rest every room that should, at once. The tests
# use it, to count what is drawn and what rests.
func settle() -> void:
	var camera := _camera()
	if on and camera:
		look(camera)
		_draw()
	_let_go(1 << 62)   # all that is held: gone out of view, or shown early
	_put_away(_to_hide.size())
	_shade_more(_nodes.size())
	if on and camera:
		_rest(camera, rooms.size(), true)


# A thing that can leave its room is drawn with the room it lies in: its own room until it is first
# moved. In a hand, flying or rolling, it is always drawn, and so is anything riding on it. It stays
# drawn as long as its room's own things do, the half second they are held too (_held): or a head at
# the edge of a doorway switched all the loose things of the room beyond off and on at every turn.
func _show_loose(entry: Dictionary) -> void:
	var show: bool = entry.at == "" or drawn.has(entry.key) or _held.has(entry.key) or (not entry.moved and _any_drawn(entry.doors))
	if show == entry.shown:   # as it is already
		return
	entry.shown = show
	for n in entry.nodes:
		if is_instance_valid(_nodes[n]):
			_nodes[n].layers = _layers[n] if show else hidden_layer


func _any_drawn(keys: Array) -> bool:
	for k: String in keys:
		if drawn.has(k) or _held.has(k):
			return true
	return false


# Where a loose thing lies, and whether it has been moved. It is filed under the groups its drawing
# hangs on (_loose_by): the room it lies in, and until it is moved, the doorways it reaches into.
func _lies_in(entry: Dictionary, room: String, moved: bool) -> void:
	_file_loose(entry, false)
	if moved and not entry.moved:   # it may come into the sun
		for n in entry.nodes:
			if _layers[n] & INDOORS:
				_layers[n] = 1
				if entry.shown and is_instance_valid(_nodes[n]):
					_nodes[n].layers = 1
	entry.at = room
	entry.key = _key_of.get(room, "")
	entry.moved = moved
	_file_loose(entry, true)


func _file_loose(entry: Dictionary, add: bool) -> void:
	var keys: Array = entry.doors if not entry.moved else []
	if entry.key != "":
		keys = keys + [entry.key]
	for k: String in keys:
		if add:
			if not _loose_by.has(k):
				_loose_by[k] = {}
			_loose_by[k][entry.thing] = entry
		elif _loose_by.has(k):
			_loose_by[k].erase(entry.thing)


# Taken, or struck: it is on the move.
func _carried_off(hand, entry: Dictionary) -> void:
	if hand:
		entry.adrift = false
	_loose_at(entry, "", true, true)


# A loose thing's body fell asleep, or woke. It wakes when anything sets it moving, even with no hand
# or strike: so a thing in a resting room starts working again the moment it flies (_rest_quietly).
# A thing held still in a hand may fall asleep too: it is still in the hand, so still on the move.
func _carried_rests(entry: Dictionary) -> void:
	var body: RigidBody3D = entry.thing.body
	var still: bool = body.sleeping and entry.thing.holder == null
	_loose_at(entry, _room_of(body.global_position) if still else "", true, not still)


# It lies in `room` now, or in no room (""): in a doorway, or on the move (`flying`), or in a car that drives. There it is
# held still, and its body says that it sleeps, in the garage as in the street.
func _loose_at(entry: Dictionary, room: String, moved: bool, flying := false) -> void:
	if entry.adrift:
		room = ""
	_lies_in(entry, room, entry.moved or moved)
	if flying and not entry.flying:
		entry.last = entry.thing.where()
		_flying.append(entry)
	elif not flying and entry.flying:
		_flying.erase(entry)
	entry.flying = flying
	if entry.moved and entry.thing.process_mode == Node.PROCESS_MODE_DISABLED:   # moved things never rest with a room
		entry.thing.process_mode = Node.PROCESS_MODE_INHERIT
	_show_loose(entry)
	if entry.thing is Carried:
		for rider: Carried in entry.thing.riders:
			if rider.seat == entry.thing and _entry_of.has(rider):
				_loose_at(_entry_of[rider], "" if room == "" else _room_of(rider.body.global_position), moved, flying)


# Things on the move are looked at every few frames: one that has come to rest is drawn with the room
# it lies in from then on. A rag has no body to say it has fallen asleep, so this is how it is known.
func _settle_flying() -> void:
	if _flying.is_empty() or Engine.get_process_frames() % SETTLE_EVERY != 0:
		return
	for entry: Dictionary in _flying.duplicate():
		var thing: Holdable = entry.thing
		var now := thing.where()
		if thing.lies_still() and now.distance_to(entry.last) < STILL:
			_loose_at(entry, _room_of(now), false)
		else:
			entry.last = now


# The room a resting thing lies in: well inside one, not in a doorway. "" for none: then it is always drawn.
# It is measured 15 cm higher than it is, so a thing lying flat on the floor (a rag, a tape measure)
# counts as inside its room, not under it: the room's box is shrunk by 10 cm, and a soft rag can rest a
# hair below the floor, so lifting it by exactly 10 cm left it, now and then, in no room (always drawn).
func _room_of(point: Vector3) -> String:
	for room: String in rooms:
		if rooms[room].grow(-0.1).has_point(point + Vector3(0, 0.15, 0)):
			for p: Dictionary in portals:
				if p.box.grow(0.3).has_point(point):
					return ""
			return room
	return ""


# "Tidy the room" put every thing back where it started.
func tidy() -> void:
	for entry: Dictionary in _loose:
		_lies_in(entry, entry.home, false)
		entry.flying = false
		entry.adrift = false
		_show_loose(entry)
	_flying.clear()
	_adopt.call_deferred()


# What a room made afresh (a cloth is rehung by making it again) is drawn with its room too. A rag
# made afresh is drawn as its entry says, wherever its room is.
func _adopt() -> void:
	for entry: Dictionary in _loose:   # forget what is gone
		var kept := PackedInt32Array()
		for n in entry.nodes:
			if is_instance_valid(_nodes[n]):
				kept.append(n)
		entry.nodes = kept
	for room: String in rooms:
		for vi in _visuals(_scenes[room][0]):
			if vi.has_meta("room_view"):
				continue
			var n := _index(vi)
			_wants.append(0)
			_shown.append(1)
			var owner = vi.get_meta("holdable") if vi.has_meta("holdable") else null
			if owner and _entry_of.has(owner):
				var entry: Dictionary = _entry_of[owner]
				entry.nodes.append(n)
				vi.layers = _layers[n] if entry.shown else hidden_layer
				_shown[n] = 0   # its entry, not its room, switches it
				continue
			_join_room(room, n)


# The rooms that are drawn, that the eye or a hand is in, and those next to them, are awake; and the
# rooms a thing in flight is in or is about to fly into. The rest rest, at most `most_resting` of them
# this frame, once nothing has wanted them for half a second (or `at_once`), so a head or a hand at
# the edge of a room does not wake and rest it over and over. A room wanted only because it is next to
# the one a hand or the eye is in wakes one a frame too: a hand that reaches into it is in it, and that
# wakes it at once. A test's fingertips (PushButton.fake_tips) count as a hand.
func _rest(camera: Camera3D, most_resting := 1, at_once := false) -> void:
	_wanted.fill(0)
	for d: String in drawn:
		var r: int = _number_of_key[d]
		if d.begins_with("door ") or _seen_portal.has(_names[r]):   # seeing a window from across a yard does not wake indoor buttons/holdables
			_wanted[r] = 2
	_near(camera.global_position)
	if app:
		if camera != app.head:
			_near(app.head.global_position)
		for c: XRController3D in app.hands:
			_near(c.global_position)
	for tip: Array in PushButton.fake_tips:
		_near(tip[0])
	for entry: Dictionary in _flying:   # so a button struck by a thrown thing works, in a room nobody is near
		var thing: Holdable = entry.thing
		if thing is Carried and thing.holder != null and (thing as Carried).looks != null and (thing as Carried).looks.has_meta("behaviour") and entry.home != "":
			_wanted[_number[entry.home]] = 2
		for point: Vector3 in [thing.where(), thing.heading(AHEAD)]:
			for room: String in rooms_at(point):
				_wanted[_number[room]] = 2
	var most_waking := most_resting
	# A struck switch needs time to spring back even if its striker bounces
	# into another room. On a fast PC, 36 draws can take less than 0.2 s.
	var tick := Engine.get_physics_frames()
	var grace := ceili(Engine.physics_ticks_per_second * .5)
	for r in _names.size():
		var wanted := _wanted[r]
		var up := false
		var down := false
		if _awake[r] == 1:
			if wanted > 0:
				_unwanted[r] = -1
			else:
				if _unwanted[r] < 0:
					_unwanted[r] = tick
				down = most_resting > 0 and (at_once or tick - _unwanted[r] >= grace)
		else:
			up = wanted == 2 or (wanted == 1 and most_waking > 0)   # all that must be awake wakes now; a room next door, one a frame
		if not (up or down):
			continue
		_wake(_names[r], up)
		if down:
			_unwanted[r] = -1
			most_resting -= 1
		elif wanted == 1:
			most_waking -= 1


# For a room with something to touch on the outside of its wall: it wakes for a head or a hand as far out as
# `to` as well. After begin().
func reach_out(room: String, to: Vector3) -> void:
	_woken[_number[room]] = _woken[_number[room]].expand(to)


# A point of the player (the eye, the head, a hand) is in the rooms whose box grown by NEAR it is in:
# they must be awake. The rooms next to those, through any opening but a shut roll-up door (no handle on
# its far side, nothing there to reach for), should be.
func _near(point: Vector3) -> void:
	for r in _woken.size():
		if not _woken[r].has_point(point):
			continue
		_wanted[r] = 2
		var next := _next_doors[r]
		for k in range(0, next.size(), 2):
			var shutter = _shutter_of[next[k]]   # a roll-up door (its own script) or null
			if _wanted[next[k + 1]] == 0 and (shutter == null or not shutter.shut()):
				_wanted[next[k + 1]] = 1


func _wake(room: String, up: bool) -> void:
	if up:
		awake[room] = true
	else:
		awake.erase(room)
	_awake[_number[room]] = 1 if up else 0
	for worker: Node in _workers[room]:
		# Look up just this room's workers. A thing moved away from home
		# must never go to sleep with its original room.
		if not _entry_of.has(worker) or not _entry_of[worker].moved:
			worker.process_mode = Node.PROCESS_MODE_INHERIT if up else Node.PROCESS_MODE_DISABLED
			if not up and worker is Carried:
				_rest_quietly(worker)


# A loose thing in a resting room does no work, so it can't notice being set moving. Its body is told
# it is asleep (it lies still, frozen where the room put it, so nothing changes). Then anything that
# sets it moving wakes the body, the body says so, and it starts working again (_carried_rests).
func _rest_quietly(thing: Carried) -> void:
	if not thing.body.sleeping and thing.lies_still():
		thing.body.sleeping = true
