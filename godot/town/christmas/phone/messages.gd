extends RefCounted
## A text contains a stop ID, never screen coordinates or a second set of
## map coordinates. Texts can open a route, but cannot sign for a parcel.
const Round := preload("res://town/christmas/round.gd")
const LINES := {
	"town": [Round.INVITATION, Round.ACCEPT, Round.TAX],
	"home": [Round.HOME, "Is the fire out?", "Front door, Homer."],
	"office": [Round.OFFICE, "Did I make the paper?", "You’re in the picture. That’s your elbow."],
	"flanders": ["The boys spotted Santa!", "Did they recognize me?", "Only when you yelled at the trunk."],
	"kwik": ["Mr. Simpson, I have your gloves.", "Are you still open?", "I was open when you left them here last Christmas."],
	"plant": ["Homer, are you coming in?", "Am I supposed to be there?", "You’re on the schedule. We put your coat on the chair."],
	"moes": ["You still out driving?", "Where do I park?", "Right out front. Makes it look like I got customers."],
	"school": ["Dad, rehearsal’s over.", "Where are you, honey?", "By the sign. I can’t wave. My mitten’s stuck in it."],
	"row-03": ["Homer, we need an organist.", "Have you tried praying?", "Yes. Then I tried everybody else."]
}
const WAIT := .52
const READ := 2.23
const ATTACH := 2.64
const SETTLED := 2.94
# Let the tax gag land. A second, separate tap sends Homer's question.
const REACT := 4.46
const COMPOSE := 5.48
const TYPED := 9.3
const ENCLOSED := 4.95

var contact := ""
var elapsed := TYPED
var _sent := {}
var _data := {}
var _pending := {}    # each correspondent keeps typing when the reader goes elsewhere
var threads: Array[String] = []


func present(data: Dictionary, reset: bool) -> void:
	_data = data
	if reset:
		_sent.clear()
		_pending.clear()
		contact = ""
		elapsed = TYPED
	for id: String in data.get("replies", {}):
		_sent[id] = data.replies[id]
	threads.clear()
	for id: String in data.mail:
		# The mayor's closing text belongs to the original conversation.
		if id == "town" and "office" in data.mail:
			if contact == "town":
				select("office")
			continue
		threads.append(id)
	threads.sort_custom(func(a: String, b: String) -> bool:
		return int(_data.mail[a].seq) > int(_data.mail[b].seq))


func stop(id: String) -> Dictionary:
	var dest := "flanders" if id == "town" else id
	for item: Dictionary in _data.stops:
		if item.id == dest:
			return item
	return {}


func who(id: String) -> String:
	return Round.CONTACTS.get(id,Round.CLOSING.get(id,""))


func select(id: String) -> void:
	contact = id
	elapsed = _pending.get(contact, TYPED)


func send(id: String) -> void:
	if id in _sent:
		return
	_sent[id] = _data.get("time","15:24")
	_pending["town" if id == "beard" else id] = 0.
	select("town" if id=="beard" else id)


func tick(dt: float) -> Array[String]:
	var arrived: Array[String] = []
	for id: String in _pending.keys():
		var end := SETTLED
		if id == "town":
			end = ENCLOSED + .3 if "beard" in _sent else TYPED
		var before: float = _pending[id]
		var now := minf(end, before + dt)
		if before < READ and now >= READ:
			arrived.append(id)
		if id == contact:
			elapsed = now
		if now >= end:
			_pending.erase(id)
		else:
			_pending[id] = now
	return arrived


func visible_link() -> bool:
	if stop(contact).get("done",true):
		return false
	if contact == "town":
		return "beard" in _sent and elapsed >= ENCLOSED
	return contact in _sent and elapsed >= ATTACH


func can_reply() -> bool:
	if contact == "town":
		return "town" in _sent and "beard" not in _sent and elapsed >= TYPED and not stop("town").get("done",true)
	return contact in LINES and contact not in _sent and (contact in Round.CLOSING or not stop(contact).get("done",true))


func draft() -> bool:
	return contact == "town" and "town" in _sent and "beard" not in _sent and elapsed >= COMPOSE and not stop("town").get("done",true)


func preview(id: String) -> String:
	var t: float = _pending.get(id,TYPED)
	if t < READ:
		var reply: String = Round.BEARD if id == "town" and "beard" in _sent else LINES[id][1]
		return "Typing…" if t >= WAIT else "You: " + reply
	if id == "town" and "beard" in _sent:
		return Round.CONFIRM
	var item := stop(id)
	if item.get("done",false) and id != "town":
		return item.get("extra" if item.get("bonus",false) else "hint","Thanks!")
	return str(LINES[id][2 if id in _sent else 0])


func time(stamp: String) -> String:
	if not stamp.contains(":"):
		return ""
	var h := stamp.get_slice(":",0).to_int()
	return "%d:%s %s" % [(h+11)%12+1,stamp.get_slice(":",1),"PM" if h>=12 else "AM"]


# Chronological rows. A new reply only appends to the exchange. The address
# stays in the history after a handoff, but can no longer change the route.
func history() -> Array:
	var rows := []
	if contact in ["town","office"]:
		rows.append(["in", Round.INVITATION])
		if "town" not in _sent:
			return rows
		_exchange(rows, "town", Round.ACCEPT, Round.TAX)
		if "beard" in _sent:
			_exchange(rows, "beard", Round.BEARD, Round.CONFIRM)
			if contact == "office" or elapsed >= ENCLOSED:
				rows.append(["link","town"])
		if contact == "town":
			return rows
		rows.append(["time",time(_data.mail.office.first)])
	var info := stop(contact)
	rows.append(["in",LINES[contact][0]])
	if contact in _sent:
		_exchange(rows,contact,LINES[contact][1],LINES[contact][2])
		if not info.is_empty() and elapsed >= ATTACH:
			rows.append(["link",contact])
	if info.get("done",false):
		rows.append(["in",info.hint])
		if info.get("bonus",false):
			rows.append(["in",info.extra])
	return rows


func _exchange(rows: Array, id: String, sent: String, response: String) -> void:
	var current := id == contact and (id != "town" or "beard" not in _sent)
	if id == "beard":
		current = contact == "town"
	rows.append(["out" if current else "previous",sent])
	if not current or elapsed >= READ:
		rows.append(["in",response])
	elif elapsed >= WAIT:
		rows.append(["dots",""])


func draw_inbox(ui: Control) -> void:
	for id: String in threads:
		var key := "thread_" + id
		var b: Rect2 = ui._buttons[key].get_rect()
		var record: Dictionary = _data.mail[id]
		var sender := who(id)
		ui.draw_rect(b,ui._colour(key,ui.WHITE))
		if record.unread:
			ui.draw_circle(Vector2(10,b.get_center().y),5.6,ui.BLUE,true,-1,true)
		ui._art.avatar(Vector2(49,b.get_center().y),sender,id)
		ui._label(sender,Rect2(86,b.position.y+3,185,28),21)
		ui._label(time(record.stamp),Rect2(267,b.position.y+5,99,25),16,ui.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		var text := preview(id)
		var first := text
		while first.length() > 2 and ui._body.get_string_size(first,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x > 258.:
			first = first.left(first.length()-1)
		if first.length() < text.length():
			first = first.strip_edges()+"…"
		ui._label(first,Rect2(86,b.position.y+29,276,28),18,ui.MUTED,HORIZONTAL_ALIGNMENT_LEFT,ui._body)
		ui._chevron(Vector2(377,b.get_center().y),PI/2,ui.MUTED)
		ui.draw_line(Vector2(85,b.end.y-1),Vector2(400,b.end.y-1),Color("cfdae6"),1.)


func draw_draft(ui: Control) -> void:
	var fraction := clampf((elapsed - COMPOSE) / (TYPED - COMPOSE),0.,1.)
	var count := mini(Round.BEARD.length(),roundi(fraction * Round.BEARD.length()))
	ui._art.box(Rect2(15,452,370,152),ui.WHITE,24,2)
	var question := Round.BEARD.left(count) + ("|" if fraction < 1. else "")
	ui._paragraph(question,Rect2(33,458,274,139),20,ui.INK)
	var at := Vector2(346,557)
	ui._art.box(Rect2(at-Vector2.ONE*24,Vector2.ONE*48),ui.BLUE if can_reply() else Color("b2c4d4"),24)
	ui.draw_line(at+Vector2(0,12),at-Vector2(0,12),ui.WHITE,4.,true)
	ui.draw_polyline(PackedVector2Array([at+Vector2(-10,-2),at-Vector2(0,12),at+Vector2(10,-2)]),ui.WHITE,4.,true)
