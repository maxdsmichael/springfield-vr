extends RefCounted
## What every house on Evergreen Terrace shares, in metres above its own lawn. Number 742 sets these.
## A house stays itself through its storeys, gable, wall colour, porch roof, shutters, fence and tree.

# The front door: one leaf. The leaf, its collider and the hole in the wall all read these.
const DOOR_HALF := 0.5
const DOOR_TALL := 2.1

# The porch reaches out over the step on two posts, which stand clear of the door.
const PORCH_WIDE := 2.4
const PORCH_REACH := 1.8
const PORCH_UNDER := 2.5
const POST_X := 1.08
const POST := 0.12

# Roofs, in degrees. Low roofs over big boxes stop at RISE_MOST.
const PITCH_LOW := 30.0
const PITCH_HIGH := 36.0
const PITCH_PORCH := 28.0
const RISE_MOST := 3.4
const EAVE := 0.4
const VERGE := 0.28
const FASCIA := 0.14

# Trim is the house's own roof colour, darkened. Never plain black.
const TRIM_DARK := 0.44
const CASING := 0.08
const RING := 0.087

# Grass always shows between the walk and the drive.
const WALK := 1.35
const DRIVE := 2.4
