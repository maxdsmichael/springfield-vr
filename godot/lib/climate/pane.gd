extends RefCounted
## One piece of glass with air on both sides. It has a temperature of its own, between the two, and
## whatever the inside air has left on it: a film of water above freezing, frost below.
##
## Nothing sets the film. Vapour goes to the glass when the glass is colder than the air's dew point and
## comes off again when it is warmer, at the pace the layer of still air on the glass allows.

const MoistAir := preload("res://lib/climate/moist_air.gd")
const GLASS := 2500.0 * 840.0    # J/(m3 K): what a cubic metre of glass holds for each degree
# Beads of water stay put up to about this much on a square metre. Past it they join and run to the sill.
const HOLDS := 0.045
# What the eye makes of the film: this much of it (kg/m2) hides about two thirds of what is behind it.
# Mist is droplets a hundredth of a millimetre across: a mirror that a breath has fogged holds one to
# three grams on a square metre. Frost that grows straight onto cold glass is ferns and plates, far
# larger and far fewer. A layer of them that hides as much is some fifteen thousandths of a millimetre
# of ice. So a few grams of frost are a scatter of crystals, and it takes tens to whiten a pane.
const MIST_SEEN := 0.002
const RIME_SEEN := 0.012
# W/(m2 K) of the heat that reaches a pane from a room comes as radiation from the walls, not with the
# air. Vapour comes only with the air, so this share of the film brings none.
const RADIANT := 4.0
# Ferns can take up vapour only so fast: kg/(m2 s), some 20 g on a square metre in an hour, which is
# about what the window of a warm room gathers in a hard frost. What comes faster than that, as when wet
# boots and a hot heater fill a car with damp air, settles between the ferns as droplets and freezes as
# it lies: fine, and white.
const FERNS := 6.0e-6

var area := 1.0            # m2
var capacity := 0.0        # J/(m2 K)
var outer_cover := 0.0     # m2 K/W between this glass and the weather: 0 for a single sheet, the gap of a double unit
var edge_loss := 0.0       # W/(m2 K) more that leaves through a cold frame: the rim of a pane only
var glass := 0.0           # degrees C
var water := 0.0           # kg/m2 of mist on the room side
var ice := 0.0             # kg/m2 of frost that grew there as crystals
var glaze := 0.0           # kg/m2 of mist that froze where it lay: as fine as the mist was, and hides as much
## What the last step took from the room: W (heat) and kg/s (vapour). Vapour is negative while a film dries.
var heat_taken := 0.0
var vapour_taken := 0.0
var ran_off := 0.0         # kg that ran down to the sill, in all


func _init(square_metres: float, millimetres: float, at: float) -> void:
	area = square_metres
	capacity = GLASS * millimetres * .001
	glass = at


## inside: the air that touches the room side: its temperature, ratio and heat film.
## outside: the weather's temperature and heat film. sink: W/m2 more that the outer face gets (sun) or
## loses (melting snow).
func step(dt: float, inside: float, ratio: float, film: float, outside: float, wind_film: float, sink := 0.0) -> void:
	# Vapour first, against the glass as it is now.
	var pace := MoistAir.vapour_film(maxf(film - RADIANT, 1.0)) * (ratio - MoistAir.saturation(glass))   # kg/(m2 s), to the glass
	var latent := 0.0
	var moved := pace * dt
	if moved >= 0.0:
		if glass > 0.0:
			water += moved
			latent = pace * MoistAir.CONDENSING
		else:
			var ferns := minf(moved, FERNS * dt)
			ice += ferns
			glaze += moved - ferns
			latent = pace * MoistAir.DEPOSITING
	else:
		# A film can only give back what it has. Water goes first, then the fine frozen mist.
		var dries := minf(-moved, water)
		var sublimes := minf(-moved - dries, glaze + ice)
		water -= dries
		var fine := minf(sublimes, glaze)
		glaze -= fine
		ice -= sublimes - fine
		moved = -(dries + sublimes)
		latent = -(dries * MoistAir.CONDENSING + sublimes * MoistAir.DEPOSITING) / dt
	vapour_taken = moved * area / dt

	# The glass itself. Solved for the end of the step, so a long step cannot overshoot.
	var out := 1.0 / (1.0 / wind_film + outer_cover) + edge_loss
	var hold := capacity / dt
	glass = (hold * glass + film * inside + out * outside + latent + sink) / (hold + film + out)
	heat_taken = film * (inside - glass) * area

	# Freezing and thawing hold the glass at zero until the film has all changed, as a puddle does.
	if glass < 0.0 and water > 0.0:
		var freezes := minf(water, capacity * -glass / MoistAir.FREEZING)
		water -= freezes
		glaze += freezes
		glass += freezes * MoistAir.FREEZING / capacity
	elif glass > 0.0 and ice + glaze > 0.0:
		var thaws := minf(ice + glaze, capacity * glass / MoistAir.FREEZING)
		var fine := minf(thaws, glaze)
		glaze -= fine
		ice -= thaws - fine
		water += thaws
		glass -= thaws * MoistAir.FREEZING / capacity
	if water > HOLDS:
		ran_off += (water - HOLDS) * area
		water = HOLDS


## Where the glass ends up if nothing changes, with no film: for a start, a test or a still of the film.
func rest(inside: float, film: float, outside: float, wind_film: float) -> void:
	var out := 1.0 / (1.0 / wind_film + outer_cover) + edge_loss
	glass = (film * inside + out * outside) / (film + out)


## The film on glass that has stood in the same damp air for days. A pane below the room's dew point
## fills with water and drips. This is its only steady state: frost has none, it only grows.
func stand(ratio: float) -> void:
	if glass > 0.0 and ratio > MoistAir.saturation(glass):
		water = HOLDS


## 0 to 1: how much of the view the mist and the frost each hide.
func mist() -> float:
	return 1.0 - exp(-water / MIST_SEEN)


func rime() -> float:
	return 1.0 - exp(-ice / RIME_SEEN - glaze / MIST_SEEN)


func clear() -> bool:
	return water == 0.0 and ice == 0.0 and glaze == 0.0


## Nothing on it: a start, or a cloth.
func wipe() -> void:
	water = 0.0
	ice = 0.0
	glaze = 0.0
