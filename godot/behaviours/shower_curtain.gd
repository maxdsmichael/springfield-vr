# Behaviour "shower_curtain": the rings of a curtain on its rod, each heard by itself. The curtain itself is
# shared cloth from the spec ("cloth": "curtain"), which slides along its rod on rings when a hand draws
# it or pushes it aside; this adds what you hear, and lets a hand by a loose thing take that thing.
#
# How it sounds: a ring ticks for each bit of way that it slides, from where it is on the rod, and clinks when it
# runs up against the next one. Under the ticks goes one soft scrape for all the rings that slide, from the middle of
# them. So a curtain drawn slowly gives a few soft single sounds from the rings that move, and one torn open gives a
# quick run of louder ones. Every ring has its own pitch and begins with a take of its own. A curtain at
# rest is silent and this does no work: it only listens to the cloth's `drawn`.
#
# It gives way to loose things. A curtain hangs a few centimetres inside the tub's front rim, where a
# rubber duck may sit, and a hand reaching for the duck has its fingertip in the curtain. So a hand that
# is within reach of a loose thing (the duck, a bottle put down on the rim, the duck floating in the
# bath) takes that, not the curtain: the curtain can be taken anywhere else along its width.
#
# Every cloth part of the prop has its rings, so two curtains on one rod work too. They share the voices.
extends Node3D

signal rang(voice: AudioStreamPlayer3D)   # a ring is heard: for the rooms' tests

const VOICES := 6        # so many rings at most are heard at once. After that a louder one takes the softest one's place
const LOUDER := 3.0      # decibels: by so much it must be louder, or voices would be cut short all the time
const AT_ONCE := 2       # rings that begin in one step. When the cloth jerks many, the others follow a step later, as real ones do
const EVERY := 0.035     # metres a ring slides from one of its sounds to the next, give or take half...
const PAUSE := 0.12      # ...and seconds that pass as well, so that a fast one does not buzz
const FAST := 1.0        # metres a second: a ring this fast is at its loudest
const LOUD := -12.0      # decibels: how loud that is
const LEAD := 0.024      # seconds of silence before each take, of which a ring skips a chance part (_with_lead)
const APART := 0.005     # metres past Cloth.GATHERS: rings that touched and came this far apart can clink again
const HEAVY := 0.85      # the pitch of a stage curtain's hooks: they are bigger than a shower curtain's rings
const RESTED := 5        # physics steps without a move: the curtain has stopped


# The rings of one curtain.
class Rings:
	var cloth: Cloth
	var was: PackedFloat64Array     # metres along the rod: where each was last step
	var speed: PackedFloat32Array   # metres a second, evened out over a few steps
	var to_go: PackedFloat32Array   # metres each still slides before it is heard
	var next: PackedInt32Array      # the take each plays next
	var met: PackedByteArray        # 1: it touches the ring before it
	var moved := 0                  # the physics step they last moved in


var prop: Node3D
var curtains: Array[Cloth] = []
var voices: Array[AudioStreamPlayer3D] = []
var scrape: AudioStreamPlayer3D   # it plays only while rings slide
var _busy := PackedInt32Array()   # the physics step in which each voice has played its take out
var _slides: Array[AudioStream] = []
var _clinks: Array[AudioStream] = []
var _pitch := 1.0
var _begun := 0                   # this step: how many rings have begun...
var _used := 0                    # ...and a bit for each take they play
var _step := 0                    # the physics step that _used is of
var _sliding := 0.0               # metres a second: all the rings that slid since the scrape was last set, together...
var _where := Vector3.ZERO        # ...and where they were: each one's place times its speed
var _slid := 0                    # the physics step in which it was last set


func setup(the_prop: Node3D, _main: Node) -> void:
	prop = the_prop
	set_physics_process(false)
	_slides = _with_lead(Sounds.takes("curtain_ring_slide"))
	_clinks = _with_lead(Sounds.takes("curtain_ring_clink"))
	if prop.find_child("stage curtain rod", true, false):
		_pitch = HEAVY
	for cloth: Cloth in prop.find_children("*", "Cloth", true, false):
		curtains.append(cloth)
		cloth.drawn.connect(_drawn.bind(_rings_of(cloth)))
		cloth.allowed = _no_loose_thing_in_reach.bind(cloth)
		if Settings.pc_detail:
			load("res://lib/pc_shapes/waterworks.gd").curtain_rings(cloth)
	print("SHOWER CURTAIN %s: %d curtains" % [prop.name, curtains.size()])
	if curtains.is_empty():
		return
	_busy.resize(VOICES)
	for i in VOICES:
		voices.append(AudioStreamPlayer3D.new())
	scrape = AudioStreamPlayer3D.new()
	for voice: AudioStreamPlayer3D in voices + [scrape]:
		voice.unit_size = Sounds.REACH
		add_child(voice)
		voice.global_position = curtains[0].part.global_position   # in the room whose walls muffle it
	scrape.stream = Sounds.looping("curtain_ring_scrape")
	scrape.pitch_scale = _pitch


# A player begins only with a block of the mixer, some 40 to 90 times a second, and a quick run of rings that all
# begin on that beat buzzes at its pitch. So every take gets a little silence in front, here, once.
func _with_lead(takes: Array[AudioStream]) -> Array[AudioStream]:
	var quiet := PackedByteArray()
	quiet.resize(int(LEAD * AudioServer.get_mix_rate()) * 2)   # 16 bits, one channel
	var made: Array[AudioStream] = []
	for take in takes:
		var wav := Sounds._as_samples(take)
		if wav:
			wav.data = quiet + wav.data
			made.append(wav)
	return made


func _rings_of(cloth: Cloth) -> Rings:
	var rings := Rings.new()
	rings.cloth = cloth
	var count := cloth._rings.size()
	rings.speed.resize(count)
	rings.met.resize(count)
	for i in count:
		rings.was.append(cloth._rings[i])
		rings.to_go.append(EVERY * randf())
		rings.next.append(i * 2 + i / 5)   # neighbours begin with different takes
	cloth.rehung.connect(func(_sheet: SoftBody3D) -> void:   # tidied: hung afresh, which nobody hears
		for i in count:
			rings.was[i] = cloth._rings[i]
		rings.met.fill(0))
	return rings


# Rings slid in this step: some of these, or all.
func _drawn(rings: Rings) -> void:
	var now := Engine.get_physics_frames()
	if now - rings.moved > RESTED:
		rings.speed.fill(0.0)
	rings.moved = now
	_begun = 0
	if now != _step:   # another curtain on this rod may have played some in this very step
		_step = now
		_used = 0
	var steps := float(Engine.physics_ticks_per_second)
	var places := rings.cloth._rings
	var along := rings.cloth._across.normalized()
	for i in places.size():
		var way := absf(places[i] - rings.was[i])
		rings.was[i] = places[i]
		rings.speed[i] = lerpf(rings.speed[i], way * steps, 0.3)
		if way > 0.00001:
			_sliding += rings.speed[i]
			_where += (rings.cloth._corner + along * places[i]) * rings.speed[i]
		if i > 0:
			var gap: float = places[i] - places[i - 1] - Cloth.GATHERS
			var clash := absf(rings.speed[i] - rings.speed[i - 1])
			if rings.met[i] == 0 and gap < 0.0005 and _begun < AT_ONCE and clash > 0.0:   # 0: both hang still
				rings.met[i] = 1
				_ring(rings, i if rings.speed[i] > rings.speed[i - 1] else i - 1, _clinks, 32, clash)
			elif gap > APART:
				rings.met[i] = 0
		rings.to_go[i] -= way
		if way > 0.00001 and rings.to_go[i] < 0.0 and _begun < AT_ONCE:   # one that waited for its turn may hang still by now
			_ring(rings, i, _slides, 0, rings.speed[i])
			rings.to_go[i] = randf_range(0.5, 1.5) * (EVERY + PAUSE * rings.speed[i])
	if _sliding > 0.0:   # not when a hand pulls at rings that have come to the end of the rod
		set_physics_process(true)


# On only while rings slide: the scrape goes with them, and stops soon after them.
func _physics_process(_dt: float) -> void:
	var now := Engine.get_physics_frames()
	if _sliding > 0.0:
		_slid = now
		scrape.global_position = _where / _sliding
		scrape.volume_db = LOUD + linear_to_db(sqrt(maxf(_sliding / FAST, 0.003)))   # as a ring's (_ring), all of them added up
		if not scrape.playing:
			scrape.play(randf() * scrape.stream.get_length())
		_sliding = 0.0
		_where = Vector3.ZERO
	elif now - _slid > RESTED:
		scrape.stop()
		set_physics_process(false)


# One ring is heard, at a speed in metres a second, unless the others drown it out. The energy it gives off grows
# as its speed does: ten times slower is 10 dB softer.
func _ring(rings: Rings, i: int, takes: Array[AudioStream], bits: int, speed: float) -> void:
	var fast := sqrt(clampf(speed / FAST, 0.003, 1.0))
	var loud := LOUD + linear_to_db(fast)
	var now := Engine.get_physics_frames()
	var v := 0
	for other in VOICES:
		if _busy[other] <= now:
			v = other
			break
		if voices[other].volume_db < voices[v].volume_db:
			v = other
	if _busy[v] > now and voices[v].volume_db > loud - LOUDER:
		return
	for take in takes.size():
		var pick := rings.next[i] % takes.size()
		rings.next[i] += 1
		var bit := 1 << (bits + pick)
		if _used & bit:   # another ring began with it in this very step
			continue
		_used |= bit
		_begun += 1
		var voice := voices[v]
		voice.stream = takes[pick]
		voice.pitch_scale = _pitch * (1.0 + 0.06 * sin(i * 2.4)) * lerpf(0.95, 1.05, fast)
		voice.volume_db = loud
		voice.global_position = rings.cloth._corner + rings.cloth._across.normalized() * rings.was[i]
		var skipped := randf() * LEAD
		voice.play(skipped)
		_busy[v] = now + ceili((voice.stream.get_length() - skipped) / voice.pitch_scale * Engine.physics_ticks_per_second)
		rang.emit(voice)
		return


# Whether this hand may take the curtain: not while it is within reach of both the curtain and a loose
# thing. The Grabber asks this every frame a hand is right by the curtain (reaching into the tub), so it
# is kept cheap as the Grabber keeps itself: the hand's reach points are worked out once, only awake
# things are looked at (Holdable.awake), and the quick test (far_from) passes over those out of reach
# before any is measured. The curtain is measured last, and only if a loose thing is in reach.
func _no_loose_thing_in_reach(hand: XRController3D, cloth: Cloth) -> bool:
	var points := Hands.reach_points(hand)
	var middle: Vector3 = points[0]
	var spread := 0.0   # every reach point is within this of `middle`
	for p: Vector3 in points:
		spread = maxf(spread, p.distance_to(middle))
	for thing: Holdable in Holdable.awake():
		if thing is Carried and not thing.far_from(middle, spread) and thing.takeable(hand) and thing.reach_from(points) < thing.within:
			return cloth.reach_from(points) >= cloth.within
	return true
