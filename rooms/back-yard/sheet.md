# Room sheet: Back yard (and Bart's treehouse)

**Status:** working. Walk out the glazed patio door from the TV room (or stroll around the west side garden path from the front sidewalk) onto the concrete back patio of 742 Evergreen Terrace, fire up Homer's kettle barbecue under the open sky dome, douse the coals with water from the outdoor patio tap, lounge in Homer's striped canvas hammock by Ned Flanders' fence, or climb hand-over-hand up the bolted oak rungs into Bart's treehouse clubhouse.

## References

- The show, seasons 2 to 8 (*Treehouse of Horror I* S02E03 barbecue fireball, *Bart's Comet*, *Bart of Darkness*, *Three Men and a Comic Book*), and *The Simpsons Movie* (Maggie's sandbox).
- TheRealJims' *Simpsons Mysteries — 742 Evergreen Terrace* architectural breakdown (rumpus-room rear wing facing Bart's treehouse, exterior basement cellar bulkhead doors, Flanders property fence on the west side with Homer's hammock and Snowball's pet cemetery).
- Josh Weinstein's staff floor plan.

## Size and shell

- **Room:** L-shaped lawn wrapping behind the main two-storey rear wall (`8.84 × 12.6 m` at `offset` `[0.0, 4.84, -0.34]`), the west side garden path (`-2.45..0.0`), and the single-storey half-bath / rumpus-room east wing (`outdoors.also` `[8.84..15.80, 2.24..12.60]`), with seamless coplanar-merged exterior stucco walls and non-overlapping ground slabs.
- **Ground & sky:** grass lawn two 17 cm steps below the house floor, enclosed by a 1.78 m wooden privacy fence and low boxwood hedges under a 44.5 m 3D cel sky dome (`textures/sky.png`).
- **Openings & clear two-way windows:**
  - Walkable glazed **patio door** (`tv-room` north wall ↔ `back-yard` south wall) opening onto the raised concrete patio landing and two steps down to the patio slab.
  - Six clear two-way exterior windows connecting the back yard to the **kitchen** (over the sink!), **TV room**, **Lisa's room**, **Bart's room**, **half-bath**, and **rumpus room**.

## Landmarks and props

| Prop / Landmark | Details | Tag |
|---|---|---|
| Homer's `barbecue` + `barbecue lid` | Open-bowl hollow kettle charcoal grill with loose lid on the concrete patio outside the kitchen window | grabbable, `barbecue` |
| `patio lighter fluid` & `patio lighter` | Squeezable charcoal lighter fluid bottle and one-handed piezo clicker lighter on the wooden patio side table | grabbable, `lighter_fluid`, `grill_lighter` |
| `patio tap` & `yard bucket` | Brass exterior hose bib under the kitchen window with quarter-turn wheel handle and deep metal water pail (`vessel`) | opens (`tap`), grabbable (`vessel`) |
| Bart's climbable oak treehouse | Swept organic gnarled oak trunk, roots, spreading boughs and multi-lobe crown (`plantings`), 8 bolted wooden climbing rungs (`treehouse rung 01..08`, `"climb": true`), landing railings & vertical handholds (`landing west/east grip`), 3-tone plank clubhouse walls with east/north/west window ledges, pitched crimson roof, interior bench, and 3 grabbable wooden toy blocks | climbable, fixed / grabbable |
| Homer's `canvas hammock` | Striped catenary canvas hammock and suspension cords (`hammocks`) strung between two organic shade trees along Ned Flanders' west fence | fixed, `hammock` (sittable!) |
| Santa's Little Helper's doghouse, `dog bowl` & `chew bone` | Red-roofed A-frame doghouse by the patio path with fill-able red water bowl (`vessel`) and grabbable rubber chew bone | fixed / grabbable |
| Maggie's sandbox & `sand bucket` | Timber-framed sandbox with corner seats, sand fill, and grabbable yellow sand pail (`vessel`) | fixed / grabbable |
| `cellar bulkhead` | Slanted double-leaf steel basement cellar doors (`moving cellar door west/east`) against the back-west foundation | opens (hinged) |
| Pet cemetery, clothesline, Flanders' house | Three stone pet graves (*Snowball I*, *Snowball II*, *Goldfish*) by Flanders' fence, galvanized T-post clothesline, and 744 Evergreen Terrace peeking over the west fence | fixed |

## Interactive

- Rainwater from the upper roof and the rumpus room runs through white gutters into two downpipes. The grates below feed the storm drain in the street.
- Move the bucket out from under the eaves to collect rain. Cover it with the umbrella to stop it filling. Rain on exposed coals cools them with a hiss.
- **TV-room patio door** (`behaviours/patio_door.gd`): look straight through its glass window between the TV room and back yard even while shut; turn/pull either brass knob to swing it open and walk out onto the back patio.
- **Homer's barbecue** (`behaviours/barbecue.gd`). Lift the lid off its hook and turn the handle up. Set it down near the centre of the rim and it rides with the grill. The open bowl catches loose props on the coals. Light a little fluid for a cooking fire. At 0.12 L the fireball knocks a closed lid off, flashes the sky and fades from a roar to a crackle. The lid stays put on its hook. Water from the patio bucket puts the coals out in a burst of steam. With [clips from your own episodes](../../docs/audio-and-clips.md), a dancing line passes over the lawn after you light it; shut the lid or put the coals out and it stops. Drop the lid or knock the grill over and somebody argues with it instead.
- **Bart's climbable treehouse** (`godot/lib/interact/climb_movement.gd`): grip any of the 8 bolted trunk rungs (`treehouse rung 01..08`) and pull yourself hand-over-hand up the oak tree, grab `landing west grip` or `landing east grip` to pull onto the deck, and walk inside the clubhouse to sit or toss the wooden toy blocks.
- **Somebody in the treehouse** (`behaviours/knock_answer.gd`): knock on its boards from outside. With [clips from your own episodes](../../docs/audio-and-clips.md), voices inside answer after the knock. Knock again and they stop.
- **Treehouse lantern** (`behaviours/lantern.gd`) hangs just to the right of the way in. Take the handle, carry it down the ladder and set it down anywhere. With a grip hold, pull the trigger to switch it off or on. Release it near the clip to hang it back up.
- **Homer's hammock** (`behaviours/hammock.gd`): pat or grab the striped canvas sling to lounge in the hammock looking across the yard at Bart's treehouse; push the stick to hop out onto the grass. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody in front of you talks about hammocks as you lie there. Get up and he stops.
- **Cellar doors**: pull open both hinged steel bulkhead doors (`moving cellar door west`, `moving cellar door east`).
