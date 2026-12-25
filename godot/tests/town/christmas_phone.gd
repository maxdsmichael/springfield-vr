## Run with --xr-mode off --script res://tests/town/christmas_phone.gd
## Add -- --views <folder> with a renderer for inspection pictures outside the project.
extends SceneTree

# Small local map for gesture tests. Use the live contacts, gifts and follow-ups.
const SAMPLE := {
	"flanders":Vector2(-6,5), "row-03":Vector2(-72,5), "school":Vector2(-128,5),
	"moes":Vector2(6,85), "plant":Vector2(174.26,-166.87), "kwik":Vector2(100,4)
}
const Round := preload("res://town/christmas/round.gd")
var data := {
	"mail":{"town":{"first":"15:24","stamp":"15:24","seq":1,"unread":true}},
	"phase":"invite", "sender":Round.MAYOR, "santa":false, "time":"15:24", "stops":[], "target":"row-03",
	"player":Vector2(7, 15), "heading":-PI / 2, "distance":83, "turn":"Left",
	"turn_distance":64, "street":"Evergreen Terrace", "near":false, "driving":false,
	"message":Round.INVITATION,
	"roads":{"xs":[-244,-166,-88,-22,62,136,218,304],"zs":[-154,-68,17,95,173,253,332]},
	"path":PackedVector2Array([Vector2(7, 15), Vector2(7, 17), Vector2(-72, 17), Vector2(-72, 5)])
}
var view: SubViewport
var screen: Control
var actions: Array[String] = []
var changes := 0
var checks := 0
var failures := 0
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Christmas phone: " + what)


func _tap(point: Vector2, touch := false) -> void:
	for down in [true, false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = point
			finger.pressed = down
			view.push_input(finger, true)
		else:
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = down
			button.position = point
			button.global_position = point
			view.push_input(button, true)


func _expect(id: String) -> void:
	_check(actions == [id], "expected only " + id + ", got " + str(actions))
	actions.clear()


func _inspect(title: String) -> void:
	await process_frame
	var occupied: Array[Rect2] = []
	for b: Button in screen.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			var box := b.get_global_rect()
			_check(view.get_visible_rect().encloses(box), b.name + " fits")
			_check(box.size.x >= 48 and box.size.y >= 48 and not b.accessibility_name.is_empty(), b.name + " tap area")
			for other in occupied:
				_check(not box.intersects(other), b.name + " stands alone")
			occupied.append(box)
	if not folder.is_empty():
		await RenderingServer.frame_post_draw
		var picture := view.get_texture().get_image()
		_check(picture.save_png(folder.path_join(title + ".png")) == OK, title + " saved")


# A real car sits in its lane and wanders a little while going straight.
# The route and car must use the same map origin, in all four directions.
func _junctions() -> void:
	var map: Control = screen._map
	for way in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var forward: Vector2 = way
		var across := Vector2(-forward.y, forward.x)
		var corner := Vector2(136, 17)
		var start := corner - 31. * forward
		for turn: float in [-1., 1.]:
			var end: Vector2 = corner + 15. * across * turn
			var sample := data.duplicate()
			sample.player = start + across * 1.45 * turn
			sample.heading = atan2(forward.x, -forward.y) + .037 * turn
			sample.path = PackedVector2Array([start, corner, end, end + 4. * forward])
			sample.turn = "Left" if turn < 0. else "Right"
			sample.then_turn = "Right" if turn < 0. else "Left"
			sample.turn_distance = 31
			screen.present(sample)
			await process_frame
			await RenderingServer.frame_post_draw
			var line: PackedVector2Array = map._route
			_check(line.size() == 3 and line[0] == map._eye, "route starts under the car")
			if line.size() == 3:
				_check(is_equal_approx(line[0].x, line[1].x) and line[1].y < line[0].y,
					"no lane offset in the approach")
				_check(is_equal_approx(line[1].y, line[2].y) and (line[2].x - line[1].x) * turn > 0.,
					sample.turn + " turn is square when heading " + str(forward))


func _test_units() -> void:
	var file := OS.get_temp_dir().path_join("springbell-%d.cfg" % OS.get_process_id())
	var metres: int = data.distance
	var units = screen.units
	units.setup(file)
	_check(not units.metric and units.speed(80.) == "50" and units.speed_unit() == "mph", "imperial speed matches the car")
	_check(units.distance(14.) == "46 ft" and units.distance(264.) == "870 ft" and units.distance(1609.) == "1.0 mi", "walking and driving distances")
	_tap(Vector2(282,60))
	_check(units.metric and units.distance(14.) == "14 m" and units.distance(2012.) == "2.0 km", "metric route distances")
	_check(units.speed(80.) == "80" and units.speed_unit() == "km/h", "metric speed")
	var second = load("res://town/christmas/phone/units.gd").new()
	second.setup(file)
	_check(second.metric and data.distance == metres, "units persist without changing routing geometry")
	await _inspect("metric")
	_tap(Vector2(282,60),true)
	_check(not units.metric, "restore miles")
	units.setup("")
	DirAccess.remove_absolute(file)


func _test_notice() -> void:
	data.weather = "flurries"
	data.forecast = true
	data.speed = 51
	screen.present(data)
	var banner: Control = screen.notice
	banner._process(.5)
	_check(banner.visible and screen._map.visible and not screen._reading and not screen._buttons.alert.visible, "a forecast slides over navigation")
	await _inspect("forecast")
	_tap(Vector2(153,65),true)
	_check(not banner.visible and screen._reading and not screen._map.visible, "tap opens Weather without leaving the drive")
	await _inspect("details")
	_tap(Vector2(191,542))
	_check(not screen._reading and screen._map.visible, "return to the same route")
	data.speed += 1
	screen.present(data)
	_check(not banner.visible and screen._buttons.alert.visible, "map redraw cannot replay the banner")
	_tap(Vector2(48,229))
	_check(screen._reading, "reopen the forecast after dismissal")
	data.forecast = false
	data.weather = "blizzard"
	screen.present(data)
	_check(screen._reading and not banner.visible, "the storm updates the open warning")
	var bulletin: String = screen._bulletin()
	_check("Springfield" in bulletin and "hood" not in bulletin, "the active warning describes conditions across town")
	_check(screen._body.get_multiline_string_size(bulletin, HORIZONTAL_ALIGNMENT_LEFT, 321, 22).y <= 104, "the warning fits at full size")
	await _inspect("storm")
	_tap(Vector2(170,557))
	_tap(Vector2(350,670))
	_check(screen.units.metric and screen._map.visible, "mounted speed badge toggles the map units")
	await _inspect("drive-metric")
	_tap(Vector2(350,670))
	data.weather = "flurries"
	screen.present(data)
	_check(not screen._buttons.alert.visible, "weather clears")
	data.forecast = true
	screen.present(data)
	banner._process(6.)
	_check(not banner.visible and not banner.is_processing() and not screen._reading and screen._map.visible, "ignored banner goes away without stealing the app")
	data.forecast = false
	screen.present(data)
	data.forecast = true
	screen.present(data)
	banner._process(.36)
	for down: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = Vector2(180,82 if down else 24)
		view.push_input(event,true)
		if down:
			var move := InputEventScreenDrag.new()
			move.position = Vector2(180,24)
			view.push_input(move,true)
	banner._process(.32)
	_check(not banner.visible and not screen._reading, "swipe up dismisses without opening")
	data.forecast = false
	screen.present(data)
	_check(actions.is_empty(), "weather leaves deliveries intact")


func _text(id: String, clock: String, unread := true) -> void:
	data.mail[id] = {"first":clock,"stamp":clock,"seq":1 + data.mail.size(),"unread":unread}


func _scroll(button: MouseButton) -> void:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = button
	wheel.position = Vector2(200,327)
	wheel.factor = 6.
	wheel.pressed = true
	view.push_input(wheel,true)
	screen._conversation._process(1.)


func _run() -> void:
	for id: String in Round.ROUTE:
		var stop: Dictionary = Round.STOPS[id].duplicate()
		stop.merge({"id":id, "pos":SAMPLE[id], "done":false, "bonus":false,"street":-154. if id=="plant" else (95. if id=="moes" else 17.)})
		stop.address = "744 Evergreen Terrace" if id=="flanders" else ("Walnut Street" if id=="moes" else "Evergreen Terrace")
		if id == "plant":
			stop.address = "Summit Drive"
		data.stops.append(stop)
	data.roads.streets = ["Reservoir Drive","Westgate","Oak Avenue","Chestnut","Main Street","Industrial Way","Foundry Road","Eastern Bypass"]
	data.roads.avenues = ["Summit Drive","Mammon Avenue","Evergreen Terrace","Walnut Street","Power Avenue","Depot Road","Riverfront Drive"]
	data.works = Vector2(177,-186)
	data.facing = Vector2.RIGHT
	data.buildings = []
	for building: Array in [["home",Rect2(-1.5,-7,18.2,12.48)],["flanders",Rect2(-9.5,-3.52,7,9)],["row-03",Rect2(-78.5,-10,13,15)],["school",Rect2(-139,-10,22,15)]]:
		var r: Rect2 = building[1]
		data.buildings.append({"id":building[0],"height":7.,"bounds":r,"corners":PackedVector2Array([
				r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])})
	data.car = Vector2(4.8,15)
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		folder = args[args.find("--views") + 1]
	var script := load("res://town/christmas/phone/screen.gd") as Script
	if not script or not script.can_instantiate():
		_check(false, "screen loads")
		quit(1)
		return
	view = SubViewport.new()
	root.add_child(view)
	view.size = Vector2i(400, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	screen = script.new()
	screen.size = view.size
	view.add_child(screen)
	screen.read_changed.connect(func(id: String, unread: bool) -> void: data.mail[id].unread = unread)
	screen.action.connect(func(id: String) -> void: actions.append(id))
	screen.changed.connect(func() -> void:
		changes += 1
		view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	screen.present(data)
	var banner: Control = screen.notice
	banner._process(.35)
	_check(screen._page == "Home" and banner.visible and banner.contact == "town" and not screen._buttons.accept.visible, "notification is not a mission choice")
	await _inspect("banner")
	banner._process(6.)
	data.time = "15:25"
	screen.present(data)
	_check(not banner.visible and data.mail.town.unread and actions.is_empty(), "ignoring a text keeps the badge without a second banner")
	await _inspect("unread")
	_tap(Vector2(72,241))
	await _inspect("inbox")
	_check(screen._page == "Messages" and data.mail.town.unread and screen._texts.threads == ["town"],"only received conversations in the inbox")
	_tap(Vector2(165,126),true)
	_check(screen._page == "Chat" and not data.mail.town.unread and actions.is_empty(),"reading clears just this thread")
	await _inspect("invite")
	_check(data.sender == "Mayor Quimby" and screen._texts.who("town") == data.sender, "Mayor Quimby sends the invitation")
	_check(screen._buttons.accept.accessibility_name == screen._texts.LINES.town[1], "send exactly the offered reply")
	_check(screen._texts.who("flanders") == "Ned Flanders" and screen._texts.who("plant") == "Lenny" and screen._texts.who("row-03") == "Rev. Lovejoy", "phone contacts match the new recipients")
	var total := changes
	screen.present(data)
	_check(total == changes and changes > 0, "requests only changed frames")
	_tap(Vector2(350, 43))
	_expect("close")
	_tap(Vector2(320, 550), true)
	_expect("later")
	data.phase = "later"
	screen.present(data)
	_tap(Vector2(190, 645))
	_check(actions.is_empty() and screen._page=="Weather", "weather is available before accepting")
	_tap(Vector2(76,667))
	_tap(Vector2(165,126))
	_tap(Vector2(130, 550))
	_expect("accept")
	data.phase = "active"
	data.target = "flanders"
	data.message = Round.TAX
	data.replies = {"town":"15:24"}
	data.santa = true
	var long_path: PackedVector2Array = data.path
	data.path = PackedVector2Array([data.player,Vector2(-6,5)])
	data.distance = 14
	screen.present(data)
	_check(screen._page == "Chat","accept sends a reply first")
	screen._process(.92)
	await _inspect("typing")
	_tap(Vector2(190,555))
	_check(actions.is_empty(),"no directions while the message is still being typed")
	var refunds := []
	screen.tax_reaction.connect(func(): refunds.append(true))
	screen._process(2.3)
	screen._conversation._process(.9)
	_check(screen._texts.history()==[["in",Round.INVITATION],["out",Round.ACCEPT],["in",Round.TAX]],"the reply appends to the same conversation")
	await _inspect("tax")
	screen._process(3.8)
	screen._conversation._process(.9)
	await _inspect("draft")
	_check(refunds.size() == 1 and not screen._buttons.address.visible, "one reaction before the beard text")
	screen._process(3.)
	await _inspect("beard")
	_check(screen._buttons.reply.visible and screen._buttons.reply.accessibility_name == Round.BEARD, "send the typed question")
	_tap(Vector2(346,557))
	_expect("reply:beard")
	data.replies.beard = "15:25"
	data.message = Round.CONFIRM
	screen.present(data)
	screen._process(.79)
	screen._conversation._process(.9)
	await _inspect("beard-typing")
	_scroll(MOUSE_BUTTON_WHEEL_UP)
	screen._process(2.)
	screen._conversation._process(.6)
	_check(screen._conversation._offset == 0 and screen._conversation._bottom>0, "a new reply leaves an older message under your finger")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN)
	screen._process(3.)
	_check(refunds.size() == 1 and not screen.is_processing(), "no repeat after the mayor answers")
	var paper: Control = screen._conversation
	paper._process(.9)
	await _inspect("address")
	_check(paper.clip_contents and paper._bottom>0. and paper._offset==paper._bottom and screen._buttons.address.visible, "newest message follows the bottom")
	_scroll(MOUSE_BUTTON_WHEEL_UP)
	_check(paper._offset==0. and not screen._buttons.address.visible, "scroll to the first text, old address hit region is gone")
	_tap(Vector2(140,552))
	_check(screen._page=="Chat" and actions.is_empty(), "no invisible link")
	await _inspect("history")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN)
	_check(screen._buttons.address.visible and paper._offset == paper._bottom,"scroll down to restore the link")
	for down: bool in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = down
		touch.position = Vector2(170,544 if down else 601)
		view.push_input(touch,true)
		if down:
			var slide := InputEventScreenDrag.new()
			slide.position = Vector2(170,601)
			view.push_input(slide,true)
	_check(paper._offset < paper._bottom and actions.is_empty() and screen._page == "Chat", "dragging the address does not follow it")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN)
	_tap(screen._buttons.address.get_rect().get_center(),true)
	_check(screen._page=="Map" and screen._buttons.go.visible and actions.is_empty(),"preview is not a route assignment")
	await _inspect("preview")
	_tap(Vector2(31,61))
	_check(screen._page=="Chat" and screen._texts.history().size()==6 and actions.is_empty(),"back to full Quimby conversation")
	_tap(screen._buttons.address.get_rect().get_center())
	_tap(Vector2(331,561))
	_expect("pin:flanders")
	_check(screen._page=="Map","address opens directions")
	await _inspect("next-door")
	await _test_units()
	data.car = Vector2(6,16)
	data.weather = "flurries"
	screen.present(data)
	_tap(Vector2(32,64), true)
	await _inspect("apps")
	_check(screen._page == "Home","go home from a map")
	_check(not screen.notice.visible, "a read invitation never repeats on Home")
	data.forecast = true
	screen.present(data)
	screen.notice._process(.6)
	_tap(Vector2(90,86))
	_check(screen._page == "Weather" and not screen.notice.visible, "banner opens Weather on foot")
	await _inspect("forecast-walking")
	data.forecast = false
	screen.present(data)
	_tap(Vector2(32,64))
	_tap(Vector2(79,383))
	await _inspect("weather")
	_check(screen._page == "Weather", "local weather app")
	data.weather = "blizzard"
	data.time = "19:27"
	screen.present(data)
	await _inspect("warning")
	_tap(Vector2(30,50))
	await _inspect("apps-night")
	_tap(Vector2(202,392),true)
	_check(screen._page == "Car", "find my car")
	await _inspect("parking")
	_tap(Vector2(30,51))
	_tap(Vector2(323,392))
	_check(screen._page == "Suit", "wardrobe")
	await _inspect("suit")
	_tap(Vector2(92,463),true)
	_expect("suit")
	_tap(Vector2(30,51))
	_tap(Vector2(327,245))
	_check(screen._page == "Map", "back to walking")
	data.erase("car")
	data.target = "row-03"
	data.path = long_path
	data.distance = 83
	data.stops[0].done = true
	data.stops[0].bonus = true
	data.sender = Round.CONTACTS.flanders
	data.message = Round.STOPS.flanders.extra
	screen.present(data)
	await _inspect("map")
	_tap(Vector2(200, 675))
	await _inspect("route")
	data.distance = 82
	screen.present(data)
	_tap(Vector2(190, 130))
	_check(actions.is_empty(), "cannot pin an already delivered stop")
	data.start = Vector2(105.4,15.15)
	data.car = Vector2(103.2,15.15)
	var origin: Vector2 = data.player
	data.player = Vector2(103.8,12.7)
	_tap(screen._buttons[str(Round.ROUTE.find("plant"))].get_rect().get_center())
	_check(screen._preview=="plant" and screen._map._data.target=="plant" and screen._map._data.street=="Industrial Way" and data.target=="row-03","plant trip runs north on Industrial Way")
	await _inspect("plant")
	data.erase("start")
	data.erase("car")
	data.player = origin
	_tap(Vector2(33,61))
	_tap(screen._buttons[str(Round.ROUTE.find("school"))].get_rect().get_center())
	_check(screen._preview=="school" and screen._map._data.target=="school" and data.target=="row-03" and actions.is_empty(),"can inspect school without losing church directions")
	_tap(Vector2(35,60))
	_check(screen._page=="Route" and actions.is_empty(),"cancel returns to the stop list")
	_tap(screen._buttons[str(Round.ROUTE.find("school"))].get_rect().get_center())
	_tap(Vector2(332,559))
	_expect("pin:school")
	data.target = "school"
	data.distance = 135
	data.path = PackedVector2Array([data.player, Vector2(7,17), Vector2(-128,17), Vector2(-128,5)])
	screen.present(data)
	await _inspect("school")
	_tap(Vector2(190, 567))
	_check(actions.is_empty(), "no remote delivery")
	data.target = "row-03"
	data.near = true
	data.car = Vector2(-42, 17)
	data.distance = 1
	data.player = Vector2(-72, 4)
	data.path = PackedVector2Array()
	screen.present(data)
	await _inspect("near")
	_tap(Vector2(190, 567))
	_check(actions.is_empty() and not screen._buttons.has("deliver"), "a phone cannot hand over a gift")
	_text("flanders","15:38",false)
	_text("kwik","15:51")
	_text("moes","16:03")
	screen.present(data)
	banner._process(.4)
	_check(banner.contact=="moes","latest message on top")
	await _inspect("moe-banner")
	_tap(Vector2(124,89))
	_check(screen._texts.contact == "moes" and not data.mail.moes.unread and data.mail.kwik.unread and not banner.visible,"tap goes to the sender without consuming another text")
	_tap(Vector2(73, 675))
	await _inspect("message")
	_tap(screen._buttons.thread_moes.get_rect().get_center())
	await _inspect("moe")
	_tap(Vector2(165,562))
	_expect("reply:moes")
	screen._process(.72)
	await _inspect("moe-typing")
	_tap(Vector2(36,60))
	screen.sleep_phone()
	screen._process(3.)
	_check(data.mail.moes.unread and not banner.visible, "a pocketed phone receives the reply silently")
	screen.awake = true
	screen.present(data)
	_check(data.mail.moes.unread and screen._page=="Messages" and not screen.is_processing(),"inbox stays put after reply")
	_tap(screen._buttons.thread_moes.get_rect().get_center())
	await _inspect("moe-pin")
	_check(not data.mail.moes.unread and screen._texts.history().size()==4, "Moe kept the first message and the address")
	_tap(screen._buttons.address.get_rect().get_center(),true)
	_tap(Vector2(333,560))
	_expect("pin:moes")
	_check(screen._page=="Map","Moe’s message opens the correct street")
	_tap(Vector2(32,60))
	_tap(Vector2(323,392))
	_tap(Vector2(135, 463))
	_expect("suit")
	_tap(Vector2(328, 463))
	_check(actions.is_empty(), "End route requires confirmation")
	await _inspect("confirm")
	_tap(Vector2(122, 390))
	_tap(Vector2(328, 463))
	_tap(Vector2(312, 390))
	_expect("end")
	_tap(Vector2(122, 390))
	_tap(Vector2(190, 567), true)
	_check(actions.is_empty() and not screen._buttons.has("deliver"), "a phone cannot hand over a gift")
	data.erase("car")
	data.driving = true
	data.near = false
	data.target = "plant"
	data.distance = 397
	data.player = Vector2(-128, 17)
	data.path = PackedVector2Array([data.player, Vector2(136, 17), Vector2(136, -154), Vector2(174.26, -154), SAMPLE.plant])
	data.heading = PI/2
	data.turn = "Left"
	data.turn_distance = 264
	data.street = "Industrial Way"
	screen.present(data)
	if DisplayServer.get_name() != "headless":
		await _junctions()
		screen.present(data)
	await _inspect("driving")
	await _test_notice()
	_tap(Vector2(190, 567))
	_check(actions.is_empty(), "driver cannot deliver")
	for turn in ["Straight", "Left", "Turn around", "Arrived"]:
		data.turn = turn
		if turn == "Turn around":
			data.turn_distance = 0
		elif turn == "Arrived":
			data.player = Vector2(174.26, -154)
			data.distance = 0
			data.street = "Summit Drive"
			data.path = PackedVector2Array([data.player, SAMPLE.plant])
		screen.present(data)
		await _inspect(turn.replace(" ", "-"))
	data.driving = false
	data.player = Vector2(-128, 17)
	data.path = PackedVector2Array()
	data.phase = "done"
	data.target = ""
	data.santa = false
	data.time = "21:17"
	data.sender = Round.MAYOR
	data.message = Round.OFFICE
	data.car = Vector2(-42, 17)
	for stop: Dictionary in data.stops:
		stop.done = true
		if not data.mail.has(stop.id):
			_text(stop.id,"16:40",false)
	_text("office","20:54")
	screen.present(data)
	banner._process(.4)
	_tap(Vector2(161,78))
	_check(screen._texts.contact=="office" and screen._texts.history()[0][1] == Round.INVITATION and not screen._buttons.address.visible, "closing message reuses the mayor’s conversation")
	_tap(Vector2(190, 550))
	_expect("reply:office")
	screen._process(3.)
	await _inspect("office")
	data.sender = "Marge"
	data.message = Round.HOME
	_text("home","21:17")
	screen.present(data)
	banner._process(.4)
	_tap(Vector2(161,78))
	await _inspect("done")
	_check(not screen._buttons.replay.visible and not screen._buttons.suit.visible, "no game controls in Marge’s text")
	_tap(Vector2(190, 550), true)
	_expect("reply:home")
	screen._process(.9)
	await _inspect("home-typing")
	screen._process(3.)
	await _inspect("home-reply")
	_check(not screen._buttons.address.visible and not screen._buttons.reply.visible, "Marge is not another delivery")
	_tap(Vector2(190, 550))
	_check(actions.is_empty(), "an old replay tap cannot reset the route")
	_tap(Vector2(30,51))
	await _inspect("all-contacts")
	_tap(Vector2(30,51))
	_tap(Vector2(323,392))
	await _inspect("after-hours")
	_tap(Vector2(190, 550))
	_expect("replay")
	_tap(Vector2(200, 675))
	await _inspect("checklist")
	_tap(screen._buttons[str(Round.ROUTE.find("school"))].get_rect().get_center())
	_check(actions.is_empty(), "inspecting a missed star never starts another outing")
	await _inspect("review")
	_tap(Vector2(330, 675))
	await _inspect("finished-map")
	print("Christmas phone: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
