# Plugs of electric cords.
const Drawn := preload("res://lib/pc_shapes/drawn.gd")
const PIN := Color("d8c06a")


# x points out of the wall, and the cord leaves at that end. The two blades hide in the outlet until somebody pulls.
static func plug(part: MeshInstance3D, colour: Color) -> void:
	var d := Drawn.new()
	d.made = {colour: "rubber", PIN: "brass"}
	var square := func(size: float) -> Vector2: return Vector2(size, size)
	d.body(Vector3.ZERO, Vector3.RIGHT, Vector3.UP, [colour,
			[-.0150, square.call(.0250), .0060], [-.0143, square.call(.0268), .0068], [-.0130, square.call(.0275), .0070],
			[-.0040, square.call(.0278), .0070], [-.0015, square.call(.0262), .0068], [.0005, square.call(.0240), .0066],
			[.0025, square.call(.0236), .0066], [.0045, square.call(.0232), .0066], [.0070, square.call(.0190), .0066],
			[.0092, square.call(.0150), .0064], [.0110, square.call(.0128), .0060], [.0122, square.call(.0122), .0060],
			[.0150, square.call(.0116), .0057], [.0156, square.call(.0098), .0048], [.0166, square.call(.0098), .0048],
			[.0172, square.call(.0110), .0054], [.0186, square.call(.0106), .0052], [.0192, square.call(.0090), .0044],
			[.0204, square.call(.0088), .0043], [.0208, square.call(.0080), .0039]])
	for z: float in [-.00635, .00635]:
		d.body(Vector3(-.0150, 0, z), Vector3.LEFT, Vector3.UP, [PIN, [0.0, Vector2(.0016, .0064), .0006],
				[.0140, Vector2(.0016, .0064), .0006], [.0160, Vector2(.0008, .0044), .0003]], 2)
	d.dress(part)
