# One acoustic response for all the sources in a room. The Blender survey
# measures the area visible to sound. Only openings change during play.
extends RefCounted

# Estimated absorption fractions at mid and high frequencies. Effective finishes
# include joints, backing and small fittings. These are not measured responses.
const ABSORPTION := {
	"ceramic": Vector2(0.025, 0.035), "glass": Vector2(0.04, 0.03),
	"metal": Vector2(0.035, 0.045), "sheet_metal": Vector2(0.05, 0.04),
	"concrete": Vector2(0.045, 0.06), "plaster": Vector2(0.085, 0.11),
	"ceiling": Vector2(0.13, 0.18), "wood": Vector2(0.10, 0.13),
	"plastic": Vector2(0.06, 0.085), "rubber": Vector2(0.12, 0.20),
	"cloth": Vector2(0.47, 0.70), "carpet": Vector2(0.28, 0.58),
	"paper": Vector2(0.16, 0.26)
}
const SPEED := 343.0
const SMOOTH := 0.065

var tail := AudioEffectReverb.new()
var early: AudioEffectDelay
var volume: float
var area := 0.0
var absorbed := Vector2.ZERO
var rt60 := 0.0
var aperture := 0.0
var target := 0.0


func _init(profile: Dictionary, pc: bool) -> void:
	volume = profile.volume
	for finish: String in profile.areas:
		var metres: float = profile.areas[finish]
		area += metres
		absorbed += metres * (ABSORPTION.get(finish, ABSORPTION.wood) as Vector2)
	var lengths: Array = profile.spans.duplicate()
	lengths.sort()
	tail.dry = 1.0
	tail.predelay_msec = clampf(1000.0 * lengths[1] / SPEED, 2.0, 25.0)
	tail.predelay_feedback = 0.0
	tail.spread = 0.85
	tail.hipass = 0.08
	if pc:
		# The two shortest distinct return paths precede the diffuse tail.
		early = AudioEffectDelay.new()
		early.dry = 1.0
		early.tap1_active = true
		early.tap2_active = true
		early.tap1_delay_ms = clampf(1000.0 * lengths[0] / SPEED, 1.0, 30.0)
		early.tap2_delay_ms = clampf(1000.0 * (lengths[2] + 0.5 * lengths[1]) / SPEED, 2.0, 55.0)
		early.tap1_pan = -0.45
		early.tap2_pan = 0.45
		early.feedback_active = false
	apply()


func install(bus: int) -> void:
	AudioServer.add_bus_effect(bus, tail, 0)
	if early:
		AudioServer.add_bus_effect(bus, early, 0)


func step(dt: float) -> bool:
	aperture = lerpf(aperture, target, 1.0 - exp(-dt / SMOOTH))
	if absf(aperture - target) < 0.003:
		aperture = target
	apply()
	return aperture == target


func apply() -> void:
	# Opening a door replaces part of a reflecting boundary with a lossy
	# aperture. A little energy returns from the room beyond. Eyring decay.
	var loss := (absorbed + Vector2.ONE * aperture * 0.78) / area
	var mid := clampf(loss.x, 0.015, 0.90)
	var high := clampf(loss.y, 0.015, 0.90)
	rt60 = -0.161 * volume / (area * log(1.0 - mid))
	# Godot's comb bank has a mean loop near 31 ms with feedback
	# 0.70 + 0.28 * room_size. Very short rooms hit its floor, so
	# also lower the return level as absorption increases.
	var feedback := pow(0.001, 0.031 / clampf(rt60, 0.15, 2.8))
	tail.room_size = clampf((feedback - 0.70) / 0.28, 0.0, 0.91)
	tail.damping = clampf(0.86 - 2.2 * (high - mid) - 0.85 * high, 0.08, 0.92)
	tail.wet = clampf(0.020 * sqrt((1.0 - mid) / mid) * minf(1.0, rt60 / 0.60), 0.009, 0.105)
	if early:
		early.tap1_level_db = linear_to_db(tail.wet * 1.5)
		early.tap2_level_db = early.tap1_level_db - 3.5
