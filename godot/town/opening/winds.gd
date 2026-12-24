extends RefCounted
## Wind instruments for the school band, laid out from the real ones: every tube
## that leaves a valve arrives somewhere, and every key cup covers a tone hole.
## Metres throughout, except the saxophone, which is one unit tall.
const Solids := preload("res://town/exteriors/solids.gd")
const INK := Color("292138")
const PAPER := Color("fff2cd")
const BRASS := Color("f4bc54")
const VALVE := Color("e6a141")
const SHINE := Color("ffe486")
const THROAT := Color("844724")
const AQUA := Color("8de1da")
const PALE := Color("b2f1dd")
const KEY := Color("983e80")
const PEARL := Color("f6a1c3")
const TEAL := Color("5bada6")
const REED := Color("ffda80")
const SILVER := Color("b1b3bd")


# A padded cup standing on its tone hole, with an optional finger pearl.
static func _cup(b: Solids, at: Vector3, out: Vector3, r: float, tint: Color, wall: Color,
		sides := 10, pearl := false) -> void:
	var cup := [wall, Vector2(r * .8, -r * .5), Vector2(r * .8, r * .25), tint, Vector2(r, r * .25),
			Vector2(r * 1.04, r * .52)]
	if pearl:
		cup.append_array([Vector2(r * .74, r * .64), PEARL, Vector2(r * .62, r * .80), Vector2(0, r * .92)])
	else:
		cup.append_array([Vector2(r * .62, r * .70), Vector2(0, r * .76)])
	b.turn(at, out, cup, sides)


# A mouthpiece grows along +Y as a stack of ovals, each given as (height, half
# width, front, back). The front of the tip slopes away under the player's lip.
static func _beak(b: Solids, stops: Array, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for stop: Vector4 in stops:
		var ring := PackedVector3Array()
		for i in 12:
			var a := TAU * i / 12
			ring.push_back(Vector3(cos(a) * stop.y, stop.x, lerpf(stop.w, stop.z, .5 - .5 * sin(a))))
		rings.push_back(ring)
		tints.push_back(tint)
	b.skin(rings, tints)


static func _post(b: Solids, foot: Vector3, top: Vector3, r: float, tint: Color) -> void:
	b.strut(foot, top, r * .55, tint, 5)
	b.ball(top, Vector3.ONE * r, tint, 6, 3)


# ---------- Saxophone ----------
# The body runs down +Y to the bow and back up into the bell on +X. The neck
# turns the other way, towards the player. The key stacks face +Z.
const BODY_TOP := .80
const BOW := .080


static func saxophone(keys: Array = []) -> Solids:
	var b := Solids.new()
	var lean := Vector3(.40, .84, .36).normalized()
	var knee := Vector3(BOW * 2, .345, 0)
	var path := Solids.bend([Vector3(0, BODY_TOP, 0), Vector3(0, BOW - .010, 0),
			Vector3(BOW * 2, BOW - .010, 0), knee, knee + lean * .205], [BOW, BOW, .2], .32)
	var end := Solids.length(path)
	var down := BODY_TOP - BOW * 2 + .010
	var up := down + PI * BOW
	# Raised ferrules mark the three pieces a real one is made in. The bell gets
	# more sides, and starts out of sight under the second ferrule.
	b.sweep(path, [PALE, Vector2(.030, -.004), Vector2(.0345, 0), Vector2(.0345, .022), Vector2(.0295, .027),
			AQUA, Vector2(.0275, .028), Vector2(.0535, down - .014), PALE, Vector2(.0615, down - .009),
			Vector2(.0615, down + .013), Vector2(.0550, down + .018), AQUA, Vector2(.0660, up)], 20)
	b.sweep(path, [PALE, Vector2(.0650, up - .014), Vector2(.0730, up - .009), Vector2(.0730, up + .013),
			Vector2(.0665, up + .018), AQUA, Vector2(.0720, end - .19), Vector2(.0775, end - .13),
			Vector2(.0880, end - .08), Vector2(.1040, end - .040), Vector2(.1240, end - .012), Vector2(.1390, end),
			PALE, Vector2(.1470, end + .001), Vector2(.1525, end + .009), Vector2(.1490, end + .018),
			Vector2(.1410, end + .017), KEY, Vector2(.1230, end - .004), Vector2(.1010, end - .034),
			Vector2(.0850, end - .076), INK, Vector2(.0740, end - .13), Vector2(0, end - .14)], 34)
	_sax_neck(b, keys)
	_sax_keys(b, keys)
	_sax_fittings(b)
	return b


static func _sax_neck(b: Solids, keys: Array) -> void:
	var neck := Solids.flow([Vector3(0, BODY_TOP - .012, 0), Vector3(.002, .872, 0),
			Vector3(-.024, .938, 0), Vector3(-.082, .966, 0), Vector3(-.152, .950, 0),
			Vector3(-.212, .912, 0)], 3)
	var end := Solids.length(neck)
	b.sweep(neck, [PALE, Vector2(.0315, .012), Vector2(.0315, .022), Vector2(.0260, .026), AQUA,
			Vector2(.0250, .027), Vector2(.0175, end - .036), PALE, Vector2(.0205, end - .034),
			Vector2(.0205, end - .026), REED, Vector2(.0170, end - .025), Vector2(.0170, end)], 12)
	# The mouthpiece slides over the cork. Its top slopes down to a flat tip
	# while the reed keeps the underside straight.
	var tip := neck[-1].direction_to(Vector3(-.36, .812, 0))
	var top := Vector3(tip.y, -tip.x, 0)
	var start := neck[-1] - tip * .014
	var home := b.frame
	b.frame = Transform3D(Basis(Vector3.FORWARD, tip, top), start)
	_beak(b, [Vector4.ZERO, Vector4(0, .0225, .0225, -.0225), Vector4(.006, .0245, .0245, -.0245),
			Vector4(.062, .0245, .0245, -.0235), Vector4(.092, .0235, .0225, -.0225),
			Vector4(.134, .0200, .0080, -.0215), Vector4(.150, .0170, -.0100, -.0205),
			Vector4(.150, 0, -.0150, -.0150)], INK)
	b.frame = home
	b.turn(start, tip, [BRASS, Vector2(.0240, .030), Vector2(.0275, .031), Vector2(.0275, .040),
			Vector2(.0258, .043), Vector2(.0258, .049), Vector2(.0275, .052), Vector2(.0275, .061),
			Vector2(.0240, .062)], 12)
	for s: float in [.0355, .0565]:
		var screw := start + tip * s - top * .028
		b.strut(screw - Vector3.BACK * .016, screw + Vector3.BACK * .012, .0032, BRASS, 5)
		b.ball(screw + Vector3.BACK * .015, Vector3(.0075, .0075, .0050), BRASS, 7, 3)
		b.ball(screw - Vector3.BACK * .016, Vector3.ONE * .0050, BRASS, 6, 3)
	b.frame = Transform3D(Basis(Vector3.BACK, tip, Vector3.BACK.cross(tip)), start - top * .0228 + tip * .104)
	b.raise(Solids.plate(Vector2(.031, .086), .012, 2), Vector2(-.028, .028),
			[REED, Vector2(0, -.004), Vector2(0, .0015), Vector2(1, .0025)])
	b.frame = home
	# Octave key: a cup on the crest and a lever down to the ring on the tenon.
	var vent: Solids = b if keys.is_empty() else keys[6]
	_sax_pad(b, vent, Vector3(-.074, .986, 0), Vector3(-.12, 1, 0).normalized(), .0115)
	b.rod(OCTAVE_PIN + Vector3.FORWARD * .025, OCTAVE_PIN + Vector3.BACK * .009, .0035, BRASS, 10)
	for z: float in [-.015, .016]:
		_post(b, Vector3(-.015, .932, z * .70), Vector3(.012, .950, z), .005, BRASS)
	vent.pipe(Solids.flow([Vector3(-.074, .990, 0), Vector3(-.030, .986, .004), Vector3(.012, .950, .008),
			Vector3(.0305, .894, .008), Vector3(.0315, .842, .004)], 3), .0050, .0050, KEY, 6)
	b.hoop(Vector3(0, .838, 0), Vector3.UP, .0305, .0050, KEY, 14, 4)


static func _on_body(y: float) -> float:
	return remap(y, BODY_TOP - .028, BOW * 2, .0275, .0535)


# A tone hole stays on the saxophone when its pad rises. Only the
# lid, felt, arm and touch rotate about the post.
static func _sax_pad(body: Solids, cup: Solids, at: Vector3, out: Vector3, r: float,
		pearl := false) -> void:
	body.turn(at, out, [AQUA, Vector2(r * .80, -r * .65), Vector2(r * .80, r * .18),
			BRASS, Vector2(r * .83, r * .235), INK, Vector2(r * .68, r * .235),
			Vector2(0, r * .235)], 14)
	var profile := [INK, Vector2(0, r * .236), Vector2(r * .80, r * .236),
			KEY, Vector2(r, r * .25), Vector2(r * 1.04, r * .52)]
	if pearl:
		profile.append_array([Vector2(r * .74, r * .64), PEARL, Vector2(r * .62, r * .80), Vector2(0, r * .92)])
	else:
		profile.append_array([Vector2(r * .62, r * .70), Vector2(0, r * .76)])
	cup.turn(at, out, profile, 14)


const OCTAVE_PIN := Vector3(.012, .950, .008)
const BACK := Vector3(-.18, 0, -.984)
const G_PIN := Vector3(.052, .505, -.004)
const BODY_PIN := Vector3(-.036, .723, .003)
const THUMB_PIN := Vector3(-.036, .709, .003)


static func palm_pin(i: int) -> Vector3:
	var y := .752 - i * .048
	return Vector3.UP * (y - .023) + BACK * (_on_body(y) + .023)


static func side_axis(i: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, -2.43 if i == 0 else -1.43)


static func side_pin(i: int) -> Vector3:
	var out := side_axis(i)
	return Vector3.UP * (.634 - i * .052) + out * .053 + Vector3.UP.cross(out) * .022


static func _bearing(b: Solids, pin: Vector3, axis: Vector3) -> void:
	b.rod(pin - axis * .009, pin + axis * .009, .0032, BRASS, 8)
	for sign: int in [-1, 1]:
		var end := pin + axis * sign * .008
		_post(b, end * Vector3(.46, 1, .46), end, .0053, BRASS)


static func _sax_keys(b: Solids, keys: Array) -> void:
	# The two hands' stacks. The holes grow with the bore.
	var out := Vector3(.30, 0, .954).normalized()
	var side := Vector3(out.z, 0, -out.x)
	var stack := [Vector2(.738, .0150), Vector2(.694, .0160), Vector2(.646, .0190), Vector2(.596, .0200),
			Vector2(.544, .0210), Vector2(.462, .0235), Vector2(.406, .0245), Vector2(.348, .0255),
			Vector2(.284, .0280), Vector2(.214, .0305)]
	for i in stack.size():
		var y: float = stack[i].x
		var r: float = stack[i].y
		var skin := _on_body(y)
		var pearl := i >= 2 and i <= 7
		var cup: Solids = keys[i - 2] if pearl and not keys.is_empty() else b
		if i == 8 and not keys.is_empty():
			cup = keys[13]
		var rail := _rail(y, out, side)
		_sax_pad(b, cup, Vector3.UP * y + out * skin, out, r, pearl)
		if i == 8:
			var pad := rail + side * .026 + Vector3.UP * .024 + out * .016
			cup.rod(rail, pad, .0043, KEY, 9)
			cup.ball(pad, Vector3(.013, .013, .008), KEY, 10, 5)
		cup.strut(Vector3(0, y, 0) + out * (skin + r * .42) + side * r * .7, rail, .0045, KEY, 5)
	for run: Array in [[.758, .528], [.478, .196]]:
		var top := _rail(run[0], out, side)
		var low := _rail(run[1], out, side)
		b.rod(top, low, .0050, BRASS, 7)
		for t: float in [0., .5, 1.]:
			var at := top.lerp(low, t)
			_post(b, at * Vector3(.55, 1, .55), at, .0092, BRASS)
	# Low B and B flat sit on the bell under a wire guard. Low C, on the bow, has
	# a guard of its own.
	var flank := Vector3(.42, 0, .91).normalized()
	var bell := Vector3(BOW * 2, 0, 0)
	for y: float in [.196, .270]:
		_cup(b, bell + Vector3.UP * y + flank * .066, flank, .0325, KEY, AQUA, 12)
	_guard(b, bell + Vector3.UP * .233 + flank * .064, flank, Vector3.UP, .088, .024, .034)
	var under := Vector3(-.30, -.34, .89).normalized()
	var bow := Vector3(.036, .098, 0)
	_cup(b, bow + under * .058, under, .031, KEY, AQUA, 12)
	_guard(b, bow + under * .050, under, Vector3(.62, -.62, 0), .046, 0, .044)
	# Palm keys rock across a cross-pin. A press below the hinge lifts
	# the lid above it. Stagger the spoons around the player's palm.
	var back := BACK.normalized()
	var over := Vector3.UP.cross(back)
	for i in 3:
		var y := .752 - i * .048
		var at := Vector3.UP * y + back * _on_body(y)
		var palm: Solids = b if keys.is_empty() else keys[7 + i]
		var pin := palm_pin(i)
		var touch := pin + back * .024 - Vector3.UP * .043 + over * (.031 * (1 - i))
		_sax_pad(b, palm, at, back, .0140)
		_bearing(b, pin, over)
		palm.rod(at + back * .006, pin, .0038, KEY, 8)
		palm.rod(pin, touch, .004, KEY, 8)
		palm.ball(touch, Vector3(.0115, .018, .0065), KEY, 10, 5)
	# Each right-hand side key is a single long lever. The mounting
	# posts carry its axle, with pad and touch on opposite sides.
	for i in 2:
		var out_side := side_axis(i)
		var across := Vector3.UP.cross(out_side)
		var pin := side_pin(i)
		var foot := Vector3(pin.x, .437 - i * .057, pin.z)
		var at := Vector3.UP * pin.y + out_side * _on_body(pin.y)
		var touch := foot + across * .025 + out_side * .008
		var side_key: Solids = b if keys.is_empty() else keys[10 + i]
		_sax_pad(b, side_key, at, out_side, .0155)
		_bearing(b, pin, Vector3.UP)
		_bearing(b, foot, Vector3.UP)
		side_key.rod(at + out_side * .007, pin, .0035, KEY, 8)
		side_key.rod(pin, foot, .0036, BRASS, 8)
		side_key.rod(foot, touch, .0038, KEY, 8)
		side_key.ball(touch, Vector3(.010, .025, .009), KEY, 10, 5)
	# The little finger's table between body and bell.
	var home := b.frame
	for i in 3:
		var lever: Solids = keys[12] if i == 0 and not keys.is_empty() else b
		lever.frame = Transform3D(Basis(Vector3.UP, .55), Vector3(.030, .500 - i * .030, -.050))
		lever.raise(Solids.plate(Vector2(.050 if i != 1 else .058, .027), .007, 1), Vector2.ZERO,
				[KEY, Vector2(1, -.004), Vector2(0, -.004), Vector2(0, .002), Vector2(.14, .004), Vector2(1, .005)])
	b.frame = home
	b.strut(Vector3(.028, .520, -.046), Vector3(.041, .225, -.052), .0045, BRASS)


static func _rail(y: float, out: Vector3, side: Vector3) -> Vector3:
	var skin := _on_body(y)
	return Vector3(0, y, 0) + out * (skin * .72 + .010) + side * (skin * .62 + .021)


# A bent wire cage over a cup. A wide one has two hoops tied by a bar.
static func _guard(b: Solids, at: Vector3, out: Vector3, along: Vector3, reach: float, half: float,
		clear: float) -> void:
	along = (along - out * along.dot(out)).normalized()
	var side := along.cross(out) * half
	for s: float in [-1., 1.] if half > 0 else [0.]:
		var foot := at + side * s
		b.pipe(Solids.bend([foot - along * reach - out * .012, foot - along * reach + out * clear,
				foot + along * reach + out * clear, foot + along * reach - out * .012], .022, .53),
				.0052, .0052, BRASS, 6)
	if half > 0:
		b.strut(at + out * clear - side, at + out * clear + side, .0052, BRASS)


static func _sax_fittings(b: Solids) -> void:
	# A ring brace holds the bell off the body.
	var y := .322
	var left := _on_body(y)
	var right := BOW * 2 - .068
	var hub := Vector3((left + right) * .5, y, 0)
	b.hoop(hub, Vector3.BACK, .0165, .0052, BRASS, 12, 6)
	b.strut(Vector3(left - .004, y, 0), hub - Vector3.RIGHT * .0165, .0062, BRASS)
	b.strut(hub + Vector3.RIGHT * .0165, Vector3(right + .008, y, 0), .0062, BRASS)
	# Strap ring and thumb hook on the player's side, lyre screw on the collar.
	b.hoop(Vector3(-_on_body(.53) - .011, .53, 0), Vector3.BACK, .0125, .0038, BRASS, 10)
	b.pipe(Solids.flow([Vector3(-.035, .392, 0), Vector3(-.064, .392, 0), Vector3(-.077, .374, 0),
			Vector3(-.073, .354, 0)], 2), .0072, .0054, BRASS, 7)
	b.strut(Vector3(-.028, BODY_TOP - .011, 0), Vector3(-.052, BODY_TOP - .011, 0), .0042, BRASS, 5)
	b.ball(Vector3(-.057, BODY_TOP - .011, 0), Vector3(.009, .012, .0045), BRASS, 8, 4)


# ---------- Trumpet ----------
# Bell towards +Z, buttons up. The leadpipe passes the valves on -X and the
# bell on +X, as they do from the player's side.
const VALVES := [-.069, -.031, .007]


# The ring is carried by the top leg of the removable third slide.
# Keep its collar, bent arm, socket and shoe in that leg's mesh.
const THIRD_RING := Vector3(.042, .032, .079)
const THIRD_RADIUS := .013


static func third_ring(b: Solids) -> void:
	var sleeve := Vector3(.012, .008, THIRD_RING.z)
	var foot := THIRD_RING - Vector3.UP * THIRD_RADIUS
	b.turn(sleeve, Vector3.BACK, [VALVE, Vector2(.0063, -.009),
			SHINE, Vector2(.0086, -.008), Vector2(.0086, -.006),
			VALVE, Vector2(.009, -.005), Vector2(.009, .005),
			SHINE, Vector2(.0086, .006), Vector2(.0086, .008), Vector2(.0063, .009)], 16)
	var corner := Vector3(foot.x, sleeve.y, sleeve.z)
	# Solder to the collar wall. The receiver needs the entire bore.
	b.pipe(Solids.bend([sleeve + Vector3.RIGHT * .007, corner, foot], .006, .28),
			.0042, .0035, BRASS, 12)
	b.turn(sleeve + Vector3.RIGHT * .009, Vector3.RIGHT, [SHINE, Vector2(.0054, -.002),
			Vector2(.0054, .001), SILVER, Vector2(.0049, .002), Vector2(.0049, .010),
			SHINE, Vector2(.0054, .011), Vector2(.0054, .013), Vector2(.0037, .014)], 12)
	b.ball(foot, Vector3(.0044, .0035, .0064), SHINE, 14, 7)
	b.hoop(THIRD_RING, Vector3.RIGHT, THIRD_RADIUS, .0027, BRASS, 28, 9)


static func trumpet(live := false) -> Solids:
	var b := Solids.new()
	var bell := Solids.bend([Vector3(.010, -.046, -.069), Vector3(.021, -.046, -.212), Vector3(.021, .048, -.212),
			Vector3(.021, .048, .275)], .047, .53)
	var end := Solids.length(bell)
	# The flare needs more sides than the tube that feeds it. A ferrule hides the joint.
	b.sweep(bell, [BRASS, Vector2(.0085, 0), Vector2(.0112, end - .236), SHINE, Vector2(.0132, end - .235),
			Vector2(.0132, end - .226), Vector2(.0110, end - .225)], 9)
	b.sweep(bell, [BRASS, Vector2(.0114, end - .230), Vector2(.0148, end - .145), Vector2(.0215, end - .090),
			Vector2(.0335, end - .046), Vector2(.0510, end - .013), Vector2(.0690, end),
			SHINE, Vector2(.0762, end + .002), Vector2(.0748, end + .0085), Vector2(.0690, end + .006),
			VALVE, Vector2(.0460, end - .014), THROAT, Vector2(.0265, end - .055), Vector2(0, end - .095)], 26)
	var lead := Solids.bend([Vector3(-.022, .044, -.245), Vector3(-.022, .044, .163), Vector3(-.022, -.038, .163),
			Vector3(-.010, -.038, .007)], .041, .53)
	var run := Solids.length(lead)
	var slide := .245 + .058
	b.sweep(lead, [BRASS, Vector2(.0063, -.001), Vector2(.0112, 0), Vector2(.0112, .042), Vector2(.0088, .048), Vector2(.0088, slide),
			SHINE, Vector2(.0108, slide + .001), Vector2(.0108, slide + .010), VALVE, Vector2(.0086, slide + .011),
			Vector2(.0086, run - .118), SHINE, Vector2(.0108, run - .117), Vector2(.0108, run - .108),
			BRASS, Vector2(.0088, run - .107), Vector2(.0088, run)], 7)
	b.turn(Vector3(-.022, .044, -.238), Vector3.FORWARD, [SILVER if live else PAPER, Vector2(.0068, 0), Vector2(.0088, .028),
			Vector2(.0130, .040), Vector2(.0146, .056), Vector2(.0172, .060), Vector2(.0160, .067),
			Vector2(.0120, .065), INK, Vector2(0, .050)], 20 if live else 10)
	for z: float in VALVES:
		var barrel := [BRASS, Vector2(0, 0), Vector2(.0080, .001),
				Vector2(.0174, .011), Vector2(.0174, .024), VALVE, Vector2(.0156, .025), Vector2(.0156, .144),
				BRASS, Vector2(.0178, .145), Vector2(.0172, .160), Vector2(.0050, .167)]
		if live:
			barrel.append(Vector2(0, .167))
		else:
			barrel.append_array([SHINE,
				Vector2(.0046, .187), PAPER, Vector2(.0138, .188), Vector2(.0138, .194), Vector2(0, .197)])
		b.turn(Vector3(0, -.087, z), Vector3.UP, barrel, 20 if live else 9)
	b.strut(Vector3(0, .020, VALVES[0]), Vector3(0, .020, VALVES[2]), .0072, BRASS)
	b.strut(Vector3(0, -.030, VALVES[0]), Vector3(0, -.030, VALVES[2]), .0072, BRASS)
	# First slide back, second to the side, third forward with its finger ring.
	_slide(b, Vector3(-.006, .006, VALVES[0]), Vector3(-.006, .006, -.142), .030)
	_slide(b, Vector3(0, .008, VALVES[1]), Vector3(-.064, .008, VALVES[1]), .030)
	if live:
		# Long receivers keep the third slide supported even on low C sharp.
		for y: float in [.008, -.024]:
			b.turn(Vector3(.012, y, VALVES[2]), Vector3.BACK, [BRASS, Vector2(.0076, 0),
					Vector2(.0076, .046), SHINE, Vector2(.0084, .047), Vector2(.0084, .052),
					SILVER, Vector2(.00565, .053), Vector2(.00565, .088)], 16)
		# The stop rod rides through this guide between the two legs.
		var guide := Vector3(.012, -.008, .054)
		b.rod(guide - Vector3.UP * .004, guide - Vector3.UP * .016, .0028, BRASS, 9)
		b.turn(guide, Vector3.BACK, [BRASS, Vector2(.0029, -.004), Vector2(.0052, -.004),
				Vector2(.0052, .004), Vector2(.0029, .004), Vector2(.0029, -.004)], 14)
		for z: float in VALVES:
			for y: float in [-.071, .063]:
				b.hoop(Vector3(0, y, z), Vector3.UP, .0176, .0014, SILVER, 18, 6)
		# Thumb saddle on the first slide.
		b.rod(Vector3(-.006, .006, -.118), Vector3(.005, .021, -.118), .003, BRASS)
		b.pipe(Solids.flow([Vector3(.005, .033, -.132), Vector3(.005, .021, -.118),
				Vector3(.005, .033, -.104)], 5), .0034, .0034, SHINE, 9)
	else:
		_slide(b, Vector3(.012, .008, VALVES[2]), Vector3(.012, .008, .118), .032)
		third_ring(b)
	b.pipe(Solids.flow([Vector3(-.022, .050, .004), Vector3(-.023, .068, .006), Vector3(-.024, .079, .020),
			Vector3(-.024, .070, .038)], 2), .0040, .0034, BRASS, 6)
	b.strut(Vector3(-.022, .045, -.118), Vector3(.021, .047, -.118), .0040, SHINE)
	b.strut(Vector3(-.022, .045, .046), Vector3(.021, .047, .046), .0040, SHINE)
	b.strut(Vector3(-.022, .044, .078), Vector3(-.021, -.038, .078), .0040, SHINE)
	# Water key under the tuning slide.
	b.rod(Vector3(-.022, -.030, .137), Vector3(-.022, -.049, .137), .0048, BRASS, 9)
	b.rod(Vector3(-.020, -.038, .122), Vector3(-.020, -.050, .122), .0035, BRASS, 8)
	b.rod(Vector3(-.026, -.050, .122), Vector3(-.014, -.050, .122), .0032, SILVER, 8)
	b.ball(Vector3(-.022, -.049, .137), Vector3(.0066, .0050, .0066), SHINE, 6, 3)
	b.strut(Vector3(-.022, -.050, .139), Vector3(-.018, -.0500, .096), .0026, SHINE, 4)
	return b


# A valve slide: out, round a crook and back, with a pull on the bend.
static func _slide(b: Solids, from: Vector3, to: Vector3, gap: float) -> void:
	var drop := Vector3.DOWN * gap
	var path := Solids.bend([from, to, to + drop, from + drop], gap * .5, .8)
	var run := Solids.length(path)
	var half := (from.distance_to(to) - gap * .5) * .5
	b.sweep(path, [BRASS, Vector2(.0070, 0), Vector2(.0070, half), SHINE, Vector2(.0088, half + .001),
			Vector2(.0088, half + .008), VALVE, Vector2(.0066, half + .009), Vector2(.0066, run - half - .009),
			SHINE, Vector2(.0088, run - half - .008), Vector2(.0088, run - half - .001),
			BRASS, Vector2(.0070, run - half), Vector2(.0070, run)], 6)
	b.ball(to + drop * .5 + from.direction_to(to) * .0095, Vector3.ONE * .0060, SHINE, 6, 3)


# ---------- Tuba ----------
# Standing on its bottom bow, front towards +Z. One bore, growing all the way
# from the valves to the bell: down the middle, round the inner bow, over the
# top, down the player's side and round the big bow at the bottom.
static func tuba(live := false) -> Solids:
	var b := Solids.new()
	var lean := Vector3(.07, .99, .13).normalized()
	var outer := Solids.bend([Vector3(-.080, .540, .012), Vector3(-.080, .752, .008), Vector3(-.184, .752, 0),
			Vector3(-.184, .076, 0), Vector3(.166, .076, 0), Vector3(.166, .600, 0),
			Vector3(.166, .600, 0) + lean * .40], [.052, .052, .165, .165, .30], .33)
	var end := Solids.length(outer)
	b.sweep(outer, [BRASS, Vector2(.0380, 0), Vector2(.0445, .42), Vector2(.0560, .90), Vector2(.0680, 1.24),
			Vector2(.0700, end - .392), Vector2(.0775, end - .260)], 14)
	b.sweep(outer, [SHINE, Vector2(.0750, end - .276), Vector2(.0830, end - .271), Vector2(.0830, end - .249),
			Vector2(.0785, end - .244), BRASS, Vector2(.0900, end - .180), Vector2(.1110, end - .108),
			Vector2(.1430, end - .050), Vector2(.1830, end - .014), Vector2(.2190, end), SHINE,
			Vector2(.2320, end + .003), Vector2(.2340, end + .015), Vector2(.2200, end + .019),
			VALVE, Vector2(.1780, end + .002), Vector2(.1370, end - .038), Vector2(.1050, end - .098),
			THROAT, Vector2(.0800, end - .190), Vector2(0, end - .196)], 34)
	var inner := Solids.bend([Vector3(-.080, .560, .012), Vector3(-.080, .226, .014), Vector3(.050, .226, .016),
			Vector3(.050, .660, .018), Vector3(-.022, .660, .034), Vector3(-.022, .520, .062)],
			[.065, .065, .036, .036], .53)
	var run := Solids.length(inner)
	b.sweep(inner, [SHINE, Vector2(.0370, -.001), Vector2(.0425, 0), Vector2(.0425, .018), BRASS, Vector2(.0370, .020),
			Vector2(.0270, run * .60), Vector2(.0190, run)], 10)
	# Three pistons across the front, each with its own loop of tubing.
	var tilt := Basis(Vector3.BACK, -.16)
	for i in 3:
		var at := Vector3((i - 1) * .060, .345 + (1 - i) * .009, .098)
		var barrel := [BRASS, Vector2(0, -.012), Vector2(.0120, -.010), Vector2(.0262, .001),
				Vector2(.0262, .020), VALVE, Vector2(.0236, .021), Vector2(.0236, .190), BRASS, Vector2(.0268, .191),
				Vector2(.0258, .212), Vector2(.0075, .222)]
		if live:
			barrel.append(Vector2(0, .222))
		else:
			barrel.append_array([SHINE, Vector2(.0070, .252),
				PAPER, Vector2(.0215, .253), Vector2(.0215, .262), Vector2(0, .268)])
		b.turn(at, tilt.y, barrel, 18 if live else 10)
		if live:
			for h: float in [.007, .194, .207]:
				b.hoop(at + tilt.y * h, tilt.y, .0266, .0019, SILVER, 18, 5)
	for y: float in [.500, .400]:
		b.strut(Vector3(-.058, y, .098), Vector3(.062, y - .019, .098), .0135, BRASS, 7)
	b.pipe(Solids.bend([Vector3(-.022, .522, .062), Vector3(-.022, .466, .064), Vector3(-.004, .455, .098)],
			.022, .8), .0190, .0180, BRASS, 8)
	_loop(b, [Vector3(-.058, .474, .110), Vector3(-.156, .474, .110), Vector3(-.156, .426, .110),
			Vector3(-.058, .426, .110)])
	_loop(b, [Vector3(-.014, .366, .108), Vector3(-.014, .366, .166), Vector3(.034, .366, .166),
			Vector3(.034, .366, .108)])
	_loop(b, [Vector3(.060, .424, .110), Vector3(.134, .424, .110), Vector3(.134, .190, .110),
			Vector3(.084, .190, .110), Vector3(.084, .345, .110), Vector3(.060, .345, .106)])
	# The leadpipe crosses the front from the first valve and comes round the
	# outer branch to the player behind.
	var lead := Solids.flow([Vector3(-.050, .545, .102), Vector3(-.105, .612, .102), Vector3(-.196, .660, .078),
			Vector3(-.256, .696, .008), Vector3(-.232, .730, -.066), Vector3(-.152, .752, -.114)], 3)
	b.pipe(lead, .0138, .0108, BRASS, 7)
	var blow := lead[-2].direction_to(lead[-1])
	b.turn(lead[-1] - blow * .012, blow, [SHINE, Vector2(.0100, -.001), Vector2(.0140, 0), Vector2(.0140, .020),
			PAPER, Vector2(.0100, .021), Vector2(.0130, .050), Vector2(.0235, .072), Vector2(.0265, .092),
			Vector2(.0310, .098), Vector2(.0270, .109), Vector2(.0205, .105), INK, Vector2(0, .080)], 11)
	# A wear plate wraps the outside of the bottom bow, and three feet hold it level.
	var bow: Array[Vector3] = []
	for p in outer:
		if p.y < .242:
			bow.push_back(p)
	bow.insert(1, bow[0].lerp(bow[1], .5))
	bow.insert(bow.size() - 1, bow[-1].lerp(bow[-2], .5))
	var plate: Array[PackedVector3Array] = []
	var tints := PackedColorArray()
	for p in bow:
		var out := Vector3(clampf(p.x, -.019, .001), .241, 0).direction_to(p)
		var r := remap(p.x, -.184, .166, .0575, .0690)
		# It narrows as it climbs each side, and its tips sink into the brass.
		var wrap := 1.22 * sqrt(maxf(-out.y, 0))
		var face := r + (.0055 if wrap > .1 else -.003)
		var ring := PackedVector3Array()
		for k in 7:
			var a := lerpf(-wrap, wrap, k / 6.)
			ring.push_back(p + (out * cos(a) + Vector3.FORWARD * sin(a)) * face)
		for a: float in [maxf(wrap - .12, 0), minf(.12 - wrap, 0)]:
			ring.push_back(p + (out * cos(a) + Vector3.FORWARD * sin(a)) * (r - .008))
		plate.push_back(ring)
	tints.resize(plate.size())
	tints.fill(SHINE)
	b.skin(plate, tints)
	for foot: Vector2 in [Vector2(-.085, .032), Vector2(.062, .032), Vector2(-.009, -.045)]:
		b.turn(Vector3(foot.x, .024, foot.y), Vector3.DOWN, [INK, Vector2(.014, 0), Vector2(.014, .024),
				Vector2(0, .024)], 8)
	for stay: Array in [
			[Vector3(-.184, .455, 0), Vector3(-.080, .455, .012)], [Vector3(.050, .320, .016), Vector3(.166, .320, 0)],
			[Vector3(.050, .572, .018), Vector3(.166, .572, 0)], [Vector3(-.080, .295, .014), Vector3(-.184, .295, 0)]]:
		b.strut(stay[0], stay[1], .0095, SHINE)
	return b


static func _loop(b: Solids, points: Array) -> void:
	var path := Solids.bend(points, .0238, .55)
	b.sweep(path, [BRASS, Vector2(.0125, 0), Vector2(.0125, Solids.length(path))], 7)
	# Ferrules where the slide pulls out.
	for e: float in [.034, Solids.length(path) - .034]:
		b.sweep(path, [SHINE, Vector2(.0120, e - .007), Vector2(.0158, e - .006), Vector2(.0158, e + .006),
				Vector2(.0120, e + .007)], 7)


# ---------- Flute ----------
# Along X with the embouchure at the left end, keys up.
static func flute() -> Solids:
	var b := Solids.new()
	var r := .0126
	b.turn(Vector3(-.335, 0, 0), Vector3.RIGHT, [PAPER, Vector2(0, -.006), Vector2(.0085, -.004),
			Vector2(.0135, .002), Vector2(.0135, .011), TEAL, Vector2(r, .012), Vector2(r, .205),
			PAPER, Vector2(.0154, .206), Vector2(.0154, .215), TEAL, Vector2(.0140, .216), Vector2(.0140, .238),
			PAPER, Vector2(.0154, .239), Vector2(.0154, .248), TEAL, Vector2(r, .249), Vector2(r, .552),
			PAPER, Vector2(.0154, .553), Vector2(.0154, .565), TEAL, Vector2(r, .566), Vector2(r, .662),
			PAPER, Vector2(.0142, .663), Vector2(.0142, .671), INK, Vector2(.0098, .671), Vector2(0, .655)], 10)
	# Lip plate: a saddle round the tube with the blow hole cut in it.
	var home := b.frame
	b.frame = Transform3D(Basis(Vector3.RIGHT, -PI / 2 + .35), Vector3(-.258, .0055, .0025))
	var rim := PackedVector2Array()
	for i in 16:
		rim.push_back(Vector2.from_angle(TAU * i / 16) * Vector2(.0295, .0172))
	b.raise(rim, Vector2.ZERO, [PAPER, Vector2(0, -.004), Vector2(0, .0045), Vector2(.16, .0080), Vector2(.60, .0102),
			INK, Vector2(.62, .0090), Vector2(1, .0070)])
	b.frame = home
	for x: float in [-.066, -.036, -.007, .022, .051, .080, .110, .140, .170, .202, .262, .296]:
		var cup := .0122 if x > .09 else (.0088 if x < -.03 else .0110)
		b.turn(Vector3(x, r - .003, 0), Vector3.UP, [PAPER, Vector2(cup, 0), Vector2(cup, .0080),
				Vector2(cup * .62, .0106), Vector2(0, .0112)], 8)
		b.box(Vector3(x, r + .0054, .0135), Vector3(.0048, .0036, .015), PAPER)
	for run: Array in [[-.080, .214], [.248, .310]]:
		var a := Vector3(run[0], r + .0035, .0195)
		var c := Vector3(run[1], r + .0035, .0195)
		b.strut(a, c, .0032, PAPER)
		for t: float in [0., .5, 1.] if run[0] < 0 else [0., 1.]:
			var at := a.lerp(c, t)
			_post(b, Vector3(at.x, .006, .009), at, .0054, PAPER)
	# The G sharp lever and a foot key reach towards the player.
	for x: float in [.125, .279]:
		b.ball(Vector3(x, r - .001, -.0195), Vector3(.0130, .0032, .0062), PAPER, 8, 3)
		b.strut(Vector3(x, r + .001, -.016), Vector3(x, r + .003, 0), .0028, PAPER, 4)
	return b


# ---------- Clarinet ----------
# Upright on its bell, reed at the back, keys towards +Z.
static func clarinet() -> Solids:
	var b := Solids.new()
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(0, .060), Vector2(.018, .050), Vector2(.0375, .002), SILVER,
			Vector2(.0410, 0), Vector2(.0432, .004), Vector2(.0410, .010), INK,
			Vector2(.0340, .026), Vector2(.0268, .050), Vector2(.0215, .080), Vector2(.0200, .098),
			SILVER, Vector2(.0220, .099), Vector2(.0220, .108), INK, Vector2(.0176, .109), Vector2(.0166, .338),
			SILVER, Vector2(.0190, .339), Vector2(.0190, .347), INK, Vector2(.0162, .348), Vector2(.0156, .556),
			SILVER, Vector2(.0190, .557), Vector2(.0190, .564), INK, Vector2(.0196, .565), Vector2(.0208, .590),
			Vector2(.0190, .618), SILVER, Vector2(.0190, .619), Vector2(.0190, .626), INK, Vector2(.0140, .627)], 12)
	_beak(b, [Vector4(.626, .0162, .0162, -.0162), Vector4(.684, .0148, .0142, -.0148),
			Vector4(.7135, .0125, -.0095, -.0122), Vector4(.7135, 0, -.0110, -.0110)], INK)
	b.turn(Vector3.UP * .640, Vector3.UP, [SILVER, Vector2(.0155, 0), Vector2(.0186, .001), Vector2(.0186, .008),
			Vector2(.0172, .010), Vector2(.0172, .015), Vector2(.0186, .017), Vector2(.0186, .024),
			Vector2(.0150, .025)], 12)
	var home := b.frame
	b.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0, .6895, -.0128))
	b.raise(Solids.plate(Vector2(.0190, .047), .007, 2), Vector2(-.015, .015), [REED, Vector2(0, -.003),
			Vector2(0, .0015), Vector2(1, .0025)])
	b.frame = home
	# Ringed finger holes. The lowest three belong to the right hand.
	for y: float in [.462, .424, .386, .288, .250, .212]:
		b.turn(Vector3(0, y, (.0158 if y > .34 else .0170) - .003), Vector3.BACK, [SILVER, Vector2(.0112, 0),
				Vector2(.0112, .0078), Vector2(.0084, .0078), INK, Vector2(.0080, .0055), Vector2(0, .0045)], 9)
	for key: Vector3 in [Vector3(.166, .0122, 0), Vector3(.136, .0128, .35), Vector3(.188, .0100, -.9),
			Vector3(.522, .0092, .1), Vector3(.494, .0088, -.35)]:
		var out := Vector3(sin(key.z), 0, cos(key.z))
		_cup(b, Vector3(0, key.x, 0) + out * .0166, out, key.y, SILVER, INK, 8)
	for run: Vector3 in [Vector3(.150, .322, .95), Vector3(.360, .540, .95), Vector3(.128, .270, -1.1),
			Vector3(.372, .500, -1.1)]:
		var out := Vector3(sin(run.z), 0, cos(run.z))
		var a := Vector3(0, run.x, 0) + out * .0232
		var c := Vector3(0, run.y, 0) + out * .0226
		b.strut(a, c, .0030, SILVER, 5)
		for at: Vector3 in [a, c]:
			_post(b, at * Vector3(.6, 1, .6), at, .0052, SILVER)
	# Little finger levers fan out beside the lower joint.
	for i in 3:
		b.ball(Vector3(.0230 + i * .0035, .300 - i * .024, .0105 - i * .006),
				Vector3(.0050, .0145, .0075), SILVER, 7, 4)
	# Register key and thumb rest.
	b.ball(Vector3(0, .400, -.0205), Vector3(.0060, .0230, .0042), SILVER, 8, 4)
	b.box(Vector3(0, .300, -.0215), Vector3(.0125, .016, .0105), SILVER)
	return b


# ---------- Recorder ----------
# Every school has a drawer of these. Upright on its foot, finger holes to +Z.
static func recorder() -> Solids:
	var b := Solids.new()
	b.turn(Vector3.ZERO, Vector3.UP, [INK, Vector2(0, .010), Vector2(.0070, .001), PAPER, Vector2(.0125, 0),
			Vector2(.0138, .006), Vector2(.0108, .018), Vector2(.0104, .040), Vector2(.0140, .048),
			Vector2(.0146, .060), TEAL, Vector2(.0128, .061), Vector2(.0128, .065), PAPER, Vector2(.0104, .066),
			Vector2(.0122, .212), TEAL, Vector2(.0142, .213), Vector2(.0142, .217), PAPER, Vector2(.0158, .218),
			Vector2(.0158, .236), Vector2(.0136, .246), Vector2(.0132, .296)], 10)
	# The underside is cut away to fit the lip. The window shows where the sound starts.
	_beak(b, [Vector4(.294, .0132, .0132, -.0132), Vector4(.310, .0128, .0130, -.0060),
			Vector4(.332, .0108, .0098, .0030), Vector4(.334, 0, .0065, .0065)], PAPER)
	b.box(Vector3(0, .284, .0125), Vector3(.0110, .0050, .0024), INK)
	for y: float in [.076, .096, .119, .140, .161, .182, .201]:
		b.turn(Vector3(0, y, .0100), Vector3.BACK,
				[INK, Vector2(.0032, 0), Vector2(.0032, .0022), Vector2(0, .0022)], 7)
	b.turn(Vector3(0, .206, -.0110), Vector3.FORWARD,
			[INK, Vector2(.0032, 0), Vector2(.0032, .0018), Vector2(0, .0018)], 7)
	return b
