extends RefCounted
## GPS and routing always work in metres and km/h. The one preference
## also covers the forecast low so the phone never mixes units.

const KM_PER_MILE := 1.609344
const METRES_PER_FOOT := .3048
var metric := false
var _file := ""
var _settings := ConfigFile.new()


func setup(file: String) -> void:
	_file = file
	if not file.is_empty() and _settings.load(file) == OK:
		metric = _settings.get_value("maps", "metric", false) == true


func toggle() -> void:
	metric = not metric
	if not _file.is_empty():
		_settings.set_value("maps", "metric", metric)
		if _settings.save(_file) != OK:
			push_warning("SpringBell couldn't save your units. They will last until you quit.")


func distance(metres: float) -> String:
	if metric:
		return "%d m" % roundi(metres) if metres < 1000. else "%.1f km" % (metres / 1000.)
	var feet := metres / METRES_PER_FOOT
	if feet < 1000.:
		# Small walks need more precision than a turn on the road.
		return "%d ft" % roundi(feet if feet < 100. else snappedf(feet, 10.))
	return "%.1f mi" % (metres / (1000. * KM_PER_MILE))


func speed(kmh: float) -> String:
	return str(roundi(kmh if metric else kmh / KM_PER_MILE))


func speed_unit() -> String:
	return "km/h" if metric else "mph"
