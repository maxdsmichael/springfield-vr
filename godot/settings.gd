# The player's settings: what the settings panel shows, and saving them between launches.
# Each option steps through its `values`; what is saved is the chosen index. `group` is the tab it is
# shown in on the panel (menu.gd), in the order given here.
class_name Settings
extends RefCounted

# The house tests change and reload settings. Give each worker its own file.
# A script that runs in the game (main.gd: tests, probes, pictures) starts from the defaults and never touches the player's own.
static var pc_detail := OS.get_name() in ["Windows", "Linux", "macOS"] and "--pc-detail" in OS.get_cmdline_user_args()
static var file := OS.get_temp_dir().path_join("springfield-%d.cfg" % OS.get_process_id()) if "--run-shot-script" in OS.get_cmdline_user_args() \
		else "user://pc-detail.cfg" if pc_detail else "user://settings.cfg"
const SNOW_LEVELS := {"flurries": 1, "snow": 2, "blizzard": 3, "snowed_in": 4}
var welcomed := false
var boarded := false       # you have ridden the skateboard, so its label does not come again
var ride := true           # in a headset, Play Intro flies you through the film. Off: a flat screen
var gentle := false        # the calmer way to be driven. Switched in the car, so it is no row on the panel
var learned := PackedStringArray()   # what you have done in a car: its card does not explain that again
const OPTIONS := [
	{"key": "turn", "group": "Comfort", "label": "Turning", "help": "Use the right stick to turn.",
	 "values": ["snap30", "snap45", "smooth"],
	 "names": ["Snap 30°", "Snap 45°", "Smooth"], "default": 0},
	{"key": "turn_speed", "group": "Comfort", "label": "Smooth turn speed", "help": "Set Turning to Smooth to adjust this.",
	 "values": [60, 90, 120, 180],
	 "names": ["60°/s", "90°/s", "120°/s", "180°/s"], "default": 1},
	{"key": "speed", "group": "Comfort", "label": "Walk speed", "help": "Move with the left stick.",
	 "values": [1.0, 1.6, 2.2, 3.0],
	 "names": ["Slow", "Normal", "Fast", "Very fast"], "default": 1},
	# Grip latches portable items onto the hand while trigger holds temporarily; or classic hold-both / toggle-both.
	{"key": "holding", "group": "Comfort", "label": "Picking things up", "help": "Click grip to carry. Click again to drop.",
	 "values": ["grip_latch", "hold_both", "both_latch"],
	 "names": ["Click grip", "Hold either", "Click either"], "default": 0},
	# [silhouette growth per metre of distance, crease line width in pixels]
	{"key": "ink", "group": "Picture & sound", "label": "Ink outlines", "help": "Change the thickness of the cartoon lines.",
	 "values": [[0.0, 0.0], [0.002, 1.5], [0.0035, 2.0], [0.005, 3.0]],
	 "names": ["Off", "Thin", "Medium", "Thick"], "default": 2},
	# What a weaker PC leaves out of the picture (town/picture_detail.gd). Only the PC town shows this row.
	{"key": "detail", "group": "Picture & sound", "label": "Picture detail", "help": "Step down if the picture stutters.", "town": true,
	 "values": ["high", "medium", "low"],
	 "names": ["High", "Medium", "Low"], "default": 0},
	# For when the headset's own floor level is off: metres to raise (+) or lower (-) you.
	{"key": "floor", "group": "Comfort", "label": "Height", "help": "Raise or lower your view by 10 cm.",
	 "values": [0.3, 0.2, 0.1, 0.0, -0.1, -0.2, -0.3, -0.4, -0.5, -0.6, -0.7, -0.8, -0.9, -1.0],
	 "names": ["+30 cm", "+20 cm", "+10 cm", "As tracked", "-10 cm", "-20 cm", "-30 cm", "-40 cm", "-50 cm", "-60 cm", "-70 cm", "-80 cm", "-90 cm", "-100 cm"], "default": 3},
	{"key": "floor_fine", "group": "Comfort", "label": "Fine tune", "help": "Adjust your height by 1 cm at a time.",
	 "values": [0.05, 0.04, 0.03, 0.02, 0.01, 0.0, -0.01, -0.02, -0.03, -0.04, -0.05],
	 "names": ["+5 cm", "+4 cm", "+3 cm", "+2 cm", "+1 cm", "0", "-1 cm", "-2 cm", "-3 cm", "-4 cm", "-5 cm"], "default": 5},
	# The glowing text on the record player (track) and on the box on the TV (season, episode).
	{"key": "readouts", "group": "Picture & sound", "label": "TV & record displays", "help": "Show episode and track numbers.",
	 "values": ["both", "records", "tv", "off"],
	 "names": ["Both on", "Records only", "TV only", "Off"], "default": 0},
	# How the TV's one speaker sounds (behaviours/tv.gd).
	{"key": "tv_sound", "group": "Picture & sound", "label": "TV speaker", "help": "Choose a clear or vintage TV sound.",
	 "values": ["clear", "small", "old"],
	 "names": ["Clear", "Small", "Old and tinny"], "default": 1},
	# Where the TV starts an episode (behaviours/tv.gd, from tools/media.py's starts.json).
	{"key": "intro", "group": "Picture & sound", "label": "Episode start", "help": "Choose where playback begins.",
	 "values": ["show", "couch", "full"],
	 "names": ["Skip intro", "Couch gag", "Full intro"], "default": 0},
	# Cartoon time-of-day palettes & cel sky (decision L2): fixed presets, local clock, or 15-minute loop.
	{"key": "time", "group": "House", "label": "Time of day", "help": "Use your clock or loop a day in 15 minutes.",
	 "values": ["day", "twilight", "night", "local", "cycle"],
	 "names": ["Day", "Twilight", "Night", "Local time", "15 min loop"], "default": 0},
	{"key": "season", "group": "House", "label": "Season", "help": "Auto follows the calendar.",
	 "values": ["auto", "summer", "autumn", "winter", "spring"],
	 "names": ["Auto", "Summer", "Autumn", "Winter", "Spring"], "default": 0},
	{"key": "weather", "group": "House", "label": "Weather", "help": "Storms flash. Snow needs winter.",
	 "values": ["clear", "cloudy", "rain", "storm", "snow", "blizzard", "flurries", "snowed_in", "hurricane"],
	 "names": ["Clear", "Cloudy", "Rain", "Storm", "Snow", "Blizzard", "Flurries", "Snowed in", "Hurricane"], "default": 0},
	# Every door in a doorway swings open, or shut again (lib/doorways.gd). Cupboards and closets stay as they are.
	{"key": "doors", "group": "House", "label": "Interior doors", "help": "Excludes the front door and closets.",
	 "values": ["shut", "open"],
	 "names": ["All shut", "All open"], "default": 0},
	# Every room light and lamp you can switch goes off, or on again (main.gd _set_lights).
	{"key": "lights", "group": "House", "label": "House lights", "help": "Switch lamps and ceiling lights together.",
	 "values": ["on", "off"],
	 "names": ["All on", "All off"], "default": 0},
	{"key": "spills", "group": "House", "label": "Spills", "help": "Wipe up with paper towels or a rag.",
	 "values": ["stay", "dry"],
	 "names": ["Stay put", "Dry over time"], "default": 0},
	# Compact VR view-space performance HUD (Quest 3 video-capture safe) + rolling telemetry/spike log.
	{"key": "perf_hud", "group": "Picture & sound", "label": "Dev stats", "help": "Show frame rate and timing in your view.",
	 "values": ["off", "compact", "detailed"],
	 "names": ["Off", "Compact", "Detailed"], "default": 0},
]
const FIND_FLOOR_SECONDS := 6
const FLOOR_LIMIT := 1.5   # metres: a measured floor correction beyond this is treated as a mistake

var chosen := {}           # option key -> index into its values
var floor_measured := 0.0  # metres, from "Find my floor"


func _init() -> void:
	for o: Dictionary in OPTIONS:
		chosen[o.key] = o.default
	if pc_detail:
		chosen.ink = 0
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	welcomed = f.get_value("settings", "welcomed", false) == true
	boarded = f.get_value("settings", "boarded", false) == true
	ride = f.get_value("settings", "ride", true) == true
	gentle = f.get_value("settings", "gentle", false) == true
	var knows: Variant = f.get_value("settings", "learned", [])
	learned = knows if knows is PackedStringArray else PackedStringArray()
	for o: Dictionary in OPTIONS:
		chosen[o.key] = clampi(f.get_value("settings", o.key, chosen[o.key]), 0, o.values.size() - 1)
	if not pc_detail and value("weather") == "hurricane":
		reset("weather")
	floor_measured = clampf(float(f.get_value("settings", "floor_measured", 0.0)), -FLOOR_LIMIT, FLOOR_LIMIT)


func save() -> void:
	var f := ConfigFile.new()
	for key in chosen:
		f.set_value("settings", key, chosen[key])
	f.set_value("settings", "floor_measured", floor_measured)
	f.set_value("settings", "welcomed", welcomed)
	f.set_value("settings", "boarded", boarded)
	f.set_value("settings", "ride", ride)
	f.set_value("settings", "gentle", gentle)
	f.set_value("settings", "learned", learned)
	f.save(file)


func value(key: String) -> Variant:
	return _option(key).values[chosen[key]]


func shown(key: String) -> String:
	return _option(key).names[chosen[key]]


func step(key: String, by: int) -> void:
	# Wrapping these choices can move a player 1.3 metres in a single click.
	if key in ["floor", "floor_fine"]:
		chosen[key] = clampi(chosen[key] + by, 0, _option(key).values.size() - 1)
		return
	# Values are saved by index. Append PC weather last, keeping every
	# existing index and the standalone menu's wrap point unchanged.
	var count: int = _option(key).values.size()
	if key == "weather" and not pc_detail:
		count -= 1
	chosen[key] = wrapi(chosen[key] + by, 0, count)
	while key == "weather" and by != 0 and value(key) in SNOW_LEVELS and season() != "winter":
		chosen[key] = wrapi(chosen[key] + signi(by), 0, count)


func reset(key: String) -> void:
	chosen[key] = _option(key).default


static func local_season(month: int) -> String:
	return ["winter", "spring", "summer", "autumn"][int(month % 12 / 3.0)]


func season() -> String:
	var picked: String = value("season")
	return local_season(Time.get_date_dict_from_system().month) if picked == "auto" else picked


# How far to move you up or down: the measured floor plus the two knobs.
func height_offset() -> float:
	return floor_measured + float(value("floor")) + float(value("floor_fine"))


func _option(key: String) -> Dictionary:
	for o: Dictionary in OPTIONS:
		if o.key == key:
			return o
	push_error("no setting called " + key)
	return {}
