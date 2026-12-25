extends RefCounted
## A delivery and the optional visit after it are separate. Only the delivery
## advances the round. Place IDs survive a rebuild or a change in stop order.

# "town" stays the thread key in existing save files. A person sends the
# text even when the gift is for a family, a choir or the whole shift.
const MAYOR := "Mayor Quimby"
const INVITATION := "Simpson, I promised a present under every tree when I ran for mayor. Will you do your civic duty and deliver six for me?"
const ACCEPT := "Okay, but only if I keep the suit."
const TAX := "Fine. I’ll itemize it off your tax refund."
const BEARD := "Okay, fine. Did they wash the beard after Barney and his eight rein-beers at Moe’s last year?"
const CONFIRM := "At least once in the last five years, as, uh, per city contract. The smell is a, um… festive olfactory treat."
const HOME := "The kids are still up. I told them I saw Santa driving a pink car. Hurry home, honey."
const OFFICE := "All six? Excellent. You can drop the beard through the mail slot on Monday."
const CLOSING := {"home":"Marge", "office":MAYOR}
const CONTACTS := {"town":MAYOR, "flanders":"Ned Flanders", "row-03":"Rev. Lovejoy",
	"plant":"Lenny", "school":"Lisa", "kwik":"Apu", "moes":"Moe"}
# The parcel slots keep their original order. The suggested drive is a
# separate itinerary, so regrouping addresses never moves a physical gift.
const ROUTE := ["flanders", "kwik", "plant", "moes", "school", "row-03"]
const STOPS := {
	"flanders": {
		"name":"Flanders’ house", "actor":"ned", "to":"Ned Flanders", "gift":"Cocoa mix", "color":Color("ed5a56"),
		"hint":"I put your mug out in the living room. It’s the one that says “Ned.”",
		"lines":["Is that the cocoa you borrowed?", "No. That was in a much bigger can.", "Come on in. I’ll put the milk on."],
		"extra":"I washed your mug. Well, my mug. You know the one."},
	"row-03": {
		"name":"First Church", "actor":"lovejoy", "to":"Rev. Lovejoy", "gift":"Sheet music", "color":Color("3987cd"),
		"hint":"The organ’s on the right. Just the one note, Homer.",
		"lines":["Homer, do you play the organ?", "I know one note.", "Good. I’ll point when we get to it."],
		"extra":"That was it. You can sit down now."},
	"school": {
		"name":"Elementary School", "to":"Lisa", "gift":"Sax reeds", "color":Color("feab31"),
		"hint":"Dad, the glass on the sign lifts up. Please leave the letters alone.",
		"lines":["Dad! You got the right reeds! Rico 5s, just like Bird!",
			"That’s right, Lisa. I got you the bird things!", "For your sax-a-ma-phone!",
			"Thanks, Dad! See you tonight for the holiday concert!",
			"Sounds good, sweetie. And remember…",
			"Daddy doesn’t smell like booze. He smells like…? Like what?",
			"…Holiday cheer.", "That’s right, honey!"], "homer":[1,2,4,5,7],
		"extra":"Dad, if you change the sign, at least spell “vacation” right.", "actor":"lisa"},
	"moes": {
		"name":"Moe’s Tavern", "to":"Moe", "gift":"Cue chalk", "color":Color("b67dda"),
		"hint":"I racked ’em up for you. First game’s on me.",
		"lines":["Aw, jeez. You got me a present? Thanks, Homer.",
			"You smell like Barney Claus.",
			"Wanna rinse the beard off in my sink?",
			"Thanks, Moe, but no time! I’ve got presents to deliver!",
			"Okay. Christmas Eve, you’ll wanna be with the family.",
			"So I’ll see you at eight instead of seven-thirty?",
			"That’s right! See you later for a Holiduff Christmas Ale!"], "homer":[3,6],
		"extra":"That shot didn’t count. I was watching.", "actor":"moe"},
	"plant": {
		"name":"Power Plant", "actor":"lenny", "to":"Lenny", "gift":"Box of donuts", "color":Color("ff81a1"),
		"hint":"Follow the yellow line to 7G. I think you left your dial on.",
		"lines":["How many doughnuts did you get, Homer?", "A dozen.", "How many made it out of the car?", "You guys like to share, right?"],
		"extra":"We split the pink one. Nobody’s speaking to anybody."},
	"kwik": {
		"name":"Kwik-E-Mart", "to":"Apu", "gift":"Cashmere scarf", "color":Color("229a83"),
		"hint":"I’ll be in the back. Ring yourself up. It’s cents, then CASH.",
		"lines":["A gift for me?", "I hope there are eight smaller ones for the little ones…",
			"Uh… yeah, sure… Eight…", "That doesn’t exactly inspire confidence.",
			"Anyway, thank you, and please come again!"], "homer":[2],
		"extra":"I’m going to need seven more scarves.", "actor":"apu"},
}
var phase := "invite"
var delivered: Array[String] = []
var stars: Array[String] = []
var santa := false
var pinned := ""
var replies := {}    # thread ID to the time Homer sent his reply
# One small receipt per correspondent. Message bodies are always reconstructed
# from the outing, so an old save doesn't overwrite a corrected line of dialogue.
var mail := {"town":{"first":"15:24","stamp":"15:24","seq":1,"unread":true}}
var _sequence := 1
var sender := MAYOR
var message := INVITATION
var _path: String
var saved := true
var _visit := ""


func _init(path := "user://santa-route-v1.json") -> void:
	_path = path
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > 4096:
		return
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return
	var data: Variant = json.data
	if not data is Dictionary or data.get("version") != 1:
		return
	if not data.get("phase") in ["invite", "later", "active", "done"] or not data.get("santa") is bool:
		return
	if not _valid(data.get("delivered"), STOPS.keys()) or not _valid(data.get("stars"), data.delivered):
		return
	if (data.phase == "done") != (data.delivered.size() == STOPS.size()):
		return
	if data.phase in ["invite","later"] and (data.santa or not data.delivered.is_empty()):
		return
	phase = data.phase
	delivered.assign(data.delivered)
	stars.assign(data.stars)
	santa = data.santa
	if phase == "active" and data.get("pinned") in STOPS and data.pinned not in delivered:
		pinned = data.pinned
	if phase in ["active","done"]:
		var sent: Variant = data.get("replies", {})
		if sent is Dictionary:
			for key in sent:
				if (key in CONTACTS or (key == "beard" and "town" in sent) or (phase == "done" and key in CLOSING)) and _valid_time(sent[key]):
					replies[key] = sent[key]
		# The first version saved acceptance before recording reply times.
		# Keep the conversation available without inventing a timestamp.
		if not replies.has("town"):
			replies["town"] = ""
		var last := delivered.back() as String if delivered else ""
		var visit: String = data.get("visit", "") if data.get("visit", "") in stars else ""
		_letter(visit if visit else last, not visit.is_empty())
	_restore_mail(data.get("mail",{}))


func _restore_mail(saved_mail: Variant) -> void:
	var existing := ["town"]
	if phase in ["active","done"]:
		for id: String in ROUTE:
			if id in delivered or id in replies or id == pinned:
				existing.append(id)
		if phase == "active" and delivered and not target() in existing:
			existing.append(target())
		if phase == "done":
			existing.append("office")
			if sender == CLOSING.home:
				existing.append("home")
	# Keep earlier invitations from stops the driver previewed in another
	# order. A persisted conversation never makes a delivery or pins a stop.
	if saved_mail is Dictionary and phase == "active":
		for id: String in ROUTE:
			if id in saved_mail and not id in existing:
				existing.append(id)
	mail.clear()
	_sequence = 0
	for id: String in existing:
		var record: Variant = saved_mail.get(id) if saved_mail is Dictionary else null
		if record is Dictionary and _valid_time(record.get("first")) and _valid_time(record.get("stamp")) and record.get("unread") is bool and typeof(record.get("seq")) in [TYPE_INT, TYPE_FLOAT] and record.seq >= 1 and record.seq < 1000:
			mail[id] = {"first":record.first,"stamp":record.stamp,"seq":int(record.seq),"unread":record.unread}
			_sequence = maxi(_sequence, mail[id].seq)
		else:
			_note(id, replies.get(id, "15:24" if id=="town" else ""), phase=="invite")


func _valid_time(value: Variant) -> bool:
	if not value is String or value == "":
		return value is String
	var clock: String = value
	if clock.length() != 5 or clock[2] != ":":
		return false
	var hour := clock.left(2).to_int()
	var minute := clock.right(2).to_int()
	return hour >= 0 and hour <= 23 and minute >= 0 and minute <= 59 and "%02d:%02d" % [hour, minute] == clock


func _note(id: String, stamp: String, unread: bool) -> void:
	_sequence += 1
	var first: String = mail.get(id,{}).get("first",stamp)
	mail[id] = {"first":first,"stamp":stamp,"seq":_sequence,"unread":unread}


func read(id: String, unread := false) -> void:
	if mail.has(id) and mail[id].unread != unread:
		mail[id].unread = unread
		_save()


func _valid(list: Variant, allowed: Array) -> bool:
	if not list is Array or list.size() > allowed.size():
		return false
	for key in list:
		if not key is String or key not in allowed or list.count(key) != 1:
			return false
	return true


func _save() -> void:
	if _path.is_empty():
		return
	var f := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	saved = false
	if f:
		f.store_string(JSON.stringify({"version":1, "phase":phase, "santa":santa, "pinned":pinned,
				"delivered":delivered, "stars":stars, "visit":_visit, "replies":replies, "mail":mail}))
		f.flush()
		var ok := f.get_error() == OK
		f.close()
		if ok:
			saved = DirAccess.rename_absolute(_path + ".tmp", _path) == OK
	if not saved:
		push_warning("Couldn't save the Christmas round. Keep playing and try again at the next stop.")


func target() -> String:
	if phase == "active":
		if pinned:
			return pinned
		for key: String in ROUTE:
			if key not in delivered:
				return key
	return ""


func _letter(key: String, visited := false) -> void:
	_visit = key if visited else ""
	sender = MAYOR
	if phase == "done" and stars.size() == STOPS.size():
		sender = CLOSING.home
		message = HOME
	elif phase == "done":
		message = OFFICE
	elif key:
		sender = CONTACTS[key]
		message = STOPS[key].extra if visited else STOPS[key].hint
	else:
		message = CONFIRM if "beard" in replies else TAX


func accept() -> void:
	if phase in ["invite", "later"]:
		phase = "active"
		santa = true
		_letter("")
		_save()


func later() -> void:
	if phase == "invite":
		phase = "later"
		mail.town.unread = false
		_save()


func suit() -> void:
	if phase in ["active", "done"]:
		santa = not santa
		_save()


func reply(key: String, time: String) -> void:
	if key in replies or key in delivered or not _valid_time(time):
		return
	var beard := key == "beard" and "town" in replies and "flanders" not in delivered
	var route := phase == "active" and (key in CONTACTS or beard)
	var closing: bool = phase == "done" and key in CLOSING and key in mail
	if not route and not closing:
		return
	replies[key] = time
	_note("town" if beard else key, time, false)
	if beard and delivered.is_empty():
		message = CONFIRM
	_save()


func pin(key: String, time := "") -> void:
	if phase == "active" and key in STOPS and key not in delivered and pinned != key:
		pinned = key
		if key not in mail:
			_note(key, time, false)
		_save()


func give(key: String, time := "") -> bool:
	if phase != "active" or key not in STOPS or key in delivered:
		return false
	delivered.append(key)
	if key == pinned:
		pinned = ""
	if delivered.size() == STOPS.size():
		phase = "done"
	_letter(key)
	_note(key, time, false)
	if phase == "done":
		_note("office",time,true)
	elif target() not in mail:
		_note(target(),time,true)
	_save()
	return true


func bonus(key: String, time := "") -> bool:
	if key not in delivered or key in stars:
		return false
	stars.append(key)
	_letter(key, true)
	# Optional activities add a follow-up in the same conversation. They
	# don't generate a second banner on the way back to the car.
	_note(key, time, false)
	if phase == "done" and sender == CLOSING.home and "home" not in mail:
		_note("home", time, true)
	_save()
	return true


func retire() -> void:
	_visit = ""
	replies.clear()
	mail.clear()
	_sequence = 0
	_note("town","15:24",false)
	delivered.clear()
	stars.clear()
	pinned = ""
	santa = false
	phase = "later"
	sender = MAYOR
	message = INVITATION
	_save()


func replay() -> void:
	if phase == "done":
		retire()
		accept()
