# Room sheet: Front porch (Front yard and driveway)

**Status:** working. The app starts here: on the covered front porch step of 742 Evergreen Terrace. You ring the bell, check the mailbox for *The Springfield Shopper*, walk across the lawn or down the sloped driveway, and step inside the house.

## References

- The street view and porch close-up guide the pink stucco, brown eaves, domed hoods, blue reflections, coral arch and little four-pane garage gable. The shallow canopy keeps the starting step dry. The upstairs windows follow the actual rooms.
- Josh Weinstein's staff floor plan and TheRealJims' *Simpsons Mysteries — 742 Evergreen Terrace* architectural breakdown.
- [Homer's pink sedan](https://simpsons.fandom.com/wiki/Pink_Sedan) parks nose uphill on the west half of the drive. Both the hood and trunk open from the chrome lip. The dent is part of the left fender. The bent aerial, [rear plate](https://simpsonswiki.com/wiki/License_plates_in_The_Simpsons) and column shift distinguish it from the wagon. The 33 cm climb from the sidewalk to the garage runs over 7.50 m. The build pitches the entire car onto this 4.4% grade, including the hinges and the cabin. The [garage sheet](../garage/sheet.md) covers the wash, radio and winter effects shared by both cars.
- Walk straight from the stepping stones to the sedan, or cross from the tree side. The lawn rises flush with the six concrete panels. The wider grass strip by the garage carries the downpipe grate. Check both ways on foot and clear a strip of snow across each edge.

## Size and shell

- **Room:** 10.28 m west to east by 8.0 m south to north, plus the east driveway and walkable west side-yard garden path (`outdoors.also`) connecting around the house into the back yard.
- **Ground:** the lawn is two 17 cm steps below the house floor (`offset` `[0, -13.48, -0.34]`). Two concrete steps rise to the covered front porch landing level with the front hall.
- **Walls:** the north wall is the two-storey house front seen from outside, with clear two-way see-through windows into the living room, dining room, parents' bedroom, stairwell landing, bathroom and Maggie's nursery, plus the garage doorway and Ned Flanders' gable glimpsed across the west hedge.

The angled outer panes on both bays stop hands at the glass. Daylight reflects blue at a distance. Up close the rooms show through, and at night the lit rooms glow. The west bedroom window looks past the chimney. The garage loft has a fixed four-pane light above the rolling door.

## Props and landmarks

| Prop | Details | Tag |
|---|---|---|
| doorbell push | Violet push to the right of the arch, opposite the knob | fixed, button |
| porch light & gable awning | Brass lantern under a shallow brown canopy on slender wooden posts | fixed |
| mailbox | Rural post-mounted mailbox by the sidewalk with hinged front lid, pivoting red flag, and grabbable rolled-up *morning newspaper* inside | opens, grabbable part |
| birdbath | Sculpted stone pedestal birdbath on the east lawn (`vessel`: fills with rippling water from the garden hose) | fixed, vessel |
| flowerbeds, organic trees & shrubs, stepping stones, side garden path, brick chimney, Flanders' house | Brick-edged foundation flowerbeds with organic multi-lobe cartoon shrubs, swept west & east lawn shade trees (`plantings`), stepping stones to the driveway, concrete west garden path to the backyard, living-room brick chimney, seamless coplanar-merged house facade, and 744 Evergreen Terrace next door | fixed |

## Interactive

- **Garage opener**. Push the red button under the rain hood to the left of the garage door. It starts, stops and reverses the same motor as the button inside the garage.

- Brown gutters collect rain from the house, porch and garage. The garage ridge runs back from the street. Its gutter follows the east edge and feeds the downpipe beside the shutter. Water spills from the downpipes into small grates. Buried pipes take it to the storm drain by the kerb.
- The birdbath also catches rain. Its surface ripples as it fills.
- **Doorbell** (`behaviours/doorbell.gd`): push or strike with a thrown prop to chime "ding-dong" inside the front hall. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody inside answers (see the [hall](../front-hall/sheet.md)).
- **Front door.** From the step, push the violet knob on the left to open the door into the hall. The silver eagle carries a swinging ring. From inside, look through the peephole just above it.
- **Mailbox**: fold down `moving mailbox door` to grab the rolled-up `morning newspaper`, and flip `moving mailbox flag` up or down.
- **Stone birdbath**: catches water sprayed out onto the lawn from the garage garden hose.
