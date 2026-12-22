## Every tree, bush and flower in town. Builders ask for a plant by name and never shape leaves themselves.
##
##   const Flora := preload("res://town/flora/flora.gd")
##   var planter := Flora.Planter.new()
##   planter.add(&"oak", Vector3(x, y, z), yaw, 1.0, seed)      # y is the ground, in world metres
##   planter.finish(self, "Park trees", 0.0)
##
## Sizes at 1.0, in metres: oak 7 tall and 3 round the trunk, maple 7.4, poplar 9.5, birch 7, pine 9,
## blossom 4.5, willow 6, cypress 6.4, shrub 0.8, hedge one metre of run.
## For parks and borders: rose_bush 0.8 tall, climber one arm's length along X, drift 0.9 across,
## plumes 1.7 tall, meadow 1.5 across, lily pads 1.4 across, magnolia 4.6 (evergreen). Pick the colour of
## their flowers with dyed().
## Ask tree() how wide a crown or a trunk is, for clearances and colliders.
extends RefCounted

const Stock := preload("res://town/flora/stock.gd")
const Planter := preload("res://town/flora/planter.gd")


static func tree(kind: StringName, seed: int, size: float) -> Dictionary:
	var plant := Stock.plant(kind, posmod(seed, Stock.VARIANTS[kind]))
	return {mesh = plant.mesh, trunk = plant.trunk * size, canopy = plant.canopy * size, height = plant.height * size}


enum Dye {RED, PINK, CREAM, YELLOW, VIOLET, CORAL}


# A seed for a plant with flowers of this colour. The shader reads the colour back out of it.
static func dyed(colour: Dye, number: int) -> int:
	return 61 * absi(number) + colour * 10 + 5


# The paint on every plant close by. The plain copies wear the same shader with `merged` set, so
# change the weather through the two functions below.
static func material() -> ShaderMaterial:
	Stock.paints()
	return Stock.close


static func set_climate(season: int, rain: float, snow: float) -> void:
	Stock.set_climate(season, rain, snow)


static func set_wind(wind: Vector2) -> void:
	Stock.set_wind(wind)
