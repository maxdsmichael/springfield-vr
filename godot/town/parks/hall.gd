extends "res://town/parks/garden.gd"
## The lawns on both sides of the Town Square. Its cross walk (opening/square.gd) ends between buildings,
## so from each end a walk bends round the corner of the lawn and out to the street. The Rose Gardens and
## Market Square are in view from here, so there is little of everything.


func lay_out() -> void:
	for s: float in [-1.0, 1.0]:
		walk([Vector3(s * 8.4, 6.8, 2.2), Vector3(s * 9.3, 4.0, 2.0), Vector3(s * 11.6, 1.6, 2.0), Vector3(s * 16.0, 0.4, 2.0), Vector3(s * 22.0, 0.0, 2.0), Vector3(s * 27.1, 0.0, 2.2)])
		bench(s * 10.2, 8.0, -s * PI / 2)      # at the end of the cross walk, facing the founder
		bench(s * 16.6, -1.5, 0.0)
		border([Vector3(s * 14.4, 2.5, 0.7), Vector3(s * 17.0, 2.1, 0.8), Vector3(s * 19.6, 1.9, 0.7)], [[0.0, &"drift", 0.66, 1.2, [Flora.Dye.YELLOW, Flora.Dye.CREAM, Flora.Dye.RED]]])
		lantern(s * 21.0, -1.5)
		tree(&"blossom", s * 16.4, -5.0, 1.05)
		for at: Array in [[&"tuft", 18.0, -5.0, 7.0, 12], [&"daisy", 20.4, -3.8, 3.0, 9], [&"tuft", 24.0, 3.4, 2.6, 4]]:
			sow(at[0], s * at[1], at[2], at[3], at[4])
