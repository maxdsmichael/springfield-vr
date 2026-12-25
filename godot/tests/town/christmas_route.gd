extends SceneTree
## A quick check with no headset, compiled rooms or access to the player's save.

var failures := 0


func check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL Santa ", subject)


func _initialize() -> void:
	var Trip = load("res://town/christmas/round.gd")
	var Guide = load("res://town/christmas/directions.gd")
	if not Trip or not Guide:
		quit(1)
		return
	var path := OS.get_temp_dir() + "/springfield-test-%d.json" % OS.get_process_id()
	var trip = Trip.new(path)
	check(trip.phase == "invite" and not trip.give("moes"), "wait for acceptance")
	check(trip.mail.town.unread and trip.mail.size()==1,"first banner belongs to the mayor")
	trip.read("town")
	check(not Trip.new(path).mail.town.unread and Trip.new(path).phase=="invite","reading is separate from accepting")
	trip.later()
	check(Trip.new(path).phase == "later", "rain check sticks")
	trip.accept()
	check(trip.target() == "flanders" and trip.santa, "first parcel & suit")
	var ordered = Trip.new("")
	ordered.accept()
	ordered.reply("town","15:24")
	for key: String in Trip.ROUTE:
		check(ordered.target()==key, "suggested next stop "+key)
		ordered.give(key,"17:04")
		if ordered.phase == "active":
			check(ordered.mail[ordered.target()].unread and ordered.mail[ordered.target()].stamp=="17:04","unread text for next stop")
	check(ordered.mail.office.unread and not ordered.mail.has("home"),"closing text belongs to the right sender")
	check(not trip.give("square") and not trip.bonus("moes"), "no unknown stops or unearned stamps")
	var legacy = Trip.new(path)
	legacy.reply("beard","15:25")
	check(legacy.message == Trip.CONFIRM and legacy.replies.get("town") == "", "active saves without reply times can finish the conversation")
	trip.reply("town","15:24")
	var restored = Trip.new(path)
	check(restored.sender == "Mayor Quimby" and restored.message == Trip.TAX, "return to the mayor after saving")
	trip.reply("beard","15:25")
	check(Trip.new(path).message == Trip.CONFIRM,"beard follow-up survives a pocketed phone")
	trip.reply("kwik","16:13")
	trip.reply("kwik","16:14")
	trip.reply("missing","04:00")
	trip.reply("home","16:15")
	trip.pin("plant","16:10")
	trip.read("plant",true)
	trip.pin("kwik")
	check(trip.target() == "kwik", "custom route")
	check(trip.give("moes") and not trip.give("moes"), "out of order, once only")
	check(trip.bonus("moes") and not trip.bonus("moes"), "first shot")
	var reply: String = trip.message
	trip.suit()
	trip = Trip.new(path)
	check(trip.target() == "kwik" and trip.delivered.size() == 1 and trip.stars.has("moes") and not trip.santa, "restore")
	check(trip.replies == {"town":"15:24","beard":"15:25","kwik":"16:13"},"texts restored once, no unknown senders")
	check(trip.mail.plant.unread and trip.mail.plant.first=="16:10" and not trip.mail.kwik.unread,"earlier contacts survive retargeting and reopening")
	check(trip.message == reply, "costume changes preserve the last thank-you")
	trip.accept()
	check(not trip.give("moes"), "repeat invitation cannot wipe progress")
	for key in ["row-03", "school", "plant", "flanders", "kwik"]:
		check(trip.give(key), key)
		check(trip.sender == (Trip.MAYOR if trip.phase == "done" else Trip.CONTACTS[key]), "text from a person at " + key)
	check(trip.phase == "done" and trip.target().is_empty() and Trip.new(path).phase == "done", "return to free play")
	trip.reply("office", "20:45")
	trip.reply("home", "20:46")
	check(Trip.new(path).replies.get("office") == "20:45" and "home" not in trip.replies, "only the mayor sent a closing text")
	check(trip.bonus("kwik"), "final stop still allows a detour")
	for key in ["row-03", "school", "plant", "flanders"]:
		check(trip.bonus(key), "come back to " + key)
	trip.reply("home","21:17")
	trip.reply("office","21:19")
	var finished = Trip.new(path)
	check(finished.replies.get("home") == "21:17" and finished.replies.get("office") == "20:45", "remember the two replies separately")
	check(finished.stars.size() == 6 and finished.sender == "Marge" and not "stars" in finished.message, "the last note comes from home")
	for stop: Dictionary in Trip.STOPS.values():
		check(stop.lines.size() >= 3 and not stop.hint in stop.lines, "separate conversation from directions at " + stop.name)
		for line: String in stop.lines:
			check(line.length() <= 60 and not "stars" in line, "doorstep line fits the bubble")
	trip.replay()
	check(trip.phase == "active" and trip.delivered.is_empty() and trip.stars.is_empty() and trip.replies.is_empty(), "fresh round")
	trip.retire()
	check(trip.phase == "later" and not trip.santa, "stop early")
	for bad in ["bad", "[]", '{"version":1,"phase":"done","delivered":["moes","moes","x"]}', '{"version":1,"phase":"active","delivered":3}']:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(bad)
		f.close()
		check(Trip.new(path).phase == "invite", "recover invalid save " + bad)
	DirAccess.remove_absolute(path)

	var g = Guide.new({"xs":[-20., 60., 130.], "zs":[16., 95., 173.],
		"streets":["Chestnut", "Main", "Industrial"], "avenues":["Evergreen", "Walnut", "Power"]})
	var nav: Dictionary = g.drive(Vector2(12, 15), Vector2.RIGHT, Vector2(112, 82), 95.)
	check(nav.turn == "Right" and nav.street == "Main" and nav.turn_distance == 48, "east to south")
	check(nav.path[-1] == Vector2(112, 82) and nav.path.has(Vector2(60, 95)), "follow streets to actual doorstep")
	nav = g.drive(Vector2(60, 50), Vector2.DOWN, Vector2(112, 82), 95.)
	check(nav.turn == "Left" and nav.street == "Walnut" and nav.turn_distance == 45, "south to east")
	nav = g.drive(Vector2(78, 95), Vector2.LEFT, Vector2(112, 82), 95.)
	check(nav.turn == "Turn around", "missed turn")
	nav = g.drive(Vector2(111, 95), Vector2.LEFT, Vector2(112, 82), 95.)
	check(nav.turn == "Arrived", "park at curb")
	nav = g.drive(Vector2(60, 16), Vector2.RIGHT, Vector2(112, 82), 95.)
	check(nav.turn == "Right" and nav.turn_distance < 3, "at intersection")
	_directions(Guide)
	print("SANTA ROUTE ", "FAIL" if failures else "PASS")
	quit(1 if failures else 0)


func _directions(Guide: Script) -> void:
	# The real car drives in either lane, not down the centre of the road.
	var guide = Guide.new({"xs":[-244., -166., -88., -22., 62., 136., 218., 304.],
		"zs":[-154., -68., 16.98, 95., 173., 253., 332.],
		"streets":["A","B","C","D","E","F","G","H"], "avenues":["1","2","3","4","5","6","7"]})
	var plant := Vector2(174.26, -166.87)
	var moe := Vector2(8.2, 86.94)
	var school := Vector2(-125.88, 9.42)
	var church := Vector2(-74.32, 8.55)
	var nav: Dictionary = guide.drive(Vector2(105.4,15.15), Vector2.RIGHT, plant, -154., church)
	check(nav.turn == "Left" and nav.turn_distance == 31 and nav.street == "F", "route north at the first crossing")
	check(nav.road == "3" and nav.then_turn == "Right", "current avenue and turn after the next")
	check(nav.curb == Vector2(plant.x,-154.) and nav.path[-2] == nav.curb and nav.path[-1] == plant, "walk the last few metres")
	# A slight nod of the wheel in the middle of the turn should not flip the sign.
	for angle in [0., 36., 46., 44., 52., 63., 90.]:
		nav = guide.drive(Vector2(135.8,16.), Vector2.RIGHT.rotated(deg_to_rad(-angle)), plant, -154., church)
		check(nav.turn == ("Left" if angle < 50 else "Right"), "round the first corner at %d degrees" % angle)
	for z in [-21., -65., -67., -68., -70., -108., -149., -154., -155.4]:
		nav = guide.drive(Vector2(137.4,z), Vector2.UP, plant, -154., church)
		check(nav.turn == "Right" and nav.street == "1" and nav.road == "F", "northbound at %.1f" % z)
		check(nav.turn_distance == maxi(0, roundi(z+154.)), "count down through the intersection at %.1f" % z)
	nav = guide.drive(Vector2(155,-152.6), Vector2.RIGHT, plant, -154., church)
	check(nav.turn == "Straight" and nav.turn_distance == nav.distance and nav.then_turn.is_empty(), "no turn into the building")
	nav = guide.drive(Vector2(177.6,-152.6), Vector2.RIGHT, moe, 95., church)
	check(nav.turn == "Right" and nav.street == "G" and nav.then_turn == "Right", "leave the plant without reversing")
	nav = guide.drive(Vector2(216.6,95.6), Vector2.DOWN, moe, 95., church)
	check(nav.turn == "Right" and nav.turn_distance == 0 and nav.street == "4", "southbound right across a wide junction")
	for x in [5., -22., -30., -88., -128., -163.]:
		nav = guide.drive(Vector2(x,93.5), Vector2.LEFT, school, 16.98, church)
		check(nav.street == "B" and nav.turn == "Right" and nav.then_turn == "Right", "school approach at %d" % x)
	nav = guide.drive(Vector2(-122.4,15.15), Vector2.RIGHT, church, 16.98)
	check(nav.turn == "Straight" and nav.distance == 48, "direct trip from school to the choir")

	nav = guide.drive(Vector2(143,18.5), Vector2.RIGHT, plant, -154.)
	check(nav.turn == "Left" and nav.street == "G" and nav.turn_distance == 75, "missed first crossing, reroute ahead")
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var origin := Vector2(136,173) + dir * 20.
		var destination := Vector2(136,160) + dir * 5.
		nav = guide.drive(origin, dir, destination, 173.)
		check(nav.turn == "Turn around" and nav.turn_distance == 0, "away from destination %s" % dir)
	nav = guide.drive(Vector2(174.5,-152.6), Vector2.RIGHT, plant, -154.)
	check(nav.turn == "Arrived", "arrive beside the entrance")
	nav = guide.drive(Vector2(181,-152.6), Vector2.RIGHT, plant, -154.)
	check(nav.turn == "Arrived", "arrival holds while settling into a space")
	nav = guide.drive(Vector2(185,-152.6), Vector2.RIGHT, plant, -154.)
	check(nav.turn == "Turn around", "leave the destination")
