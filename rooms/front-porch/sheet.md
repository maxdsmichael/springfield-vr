# Room sheet: Front porch (Front yard and driveway)

**Status:** working. The app starts here: on the covered front porch step of 742 Evergreen Terrace. You ring the bell, check the mailbox for *The Springfield Shopper*, walk across the lawn or down the sloped driveway, and step inside the house.

## References

- The show, seasons 3 to 8, the opening title sequence and establishing shots of 742 Evergreen Terrace: salmon house front, white window frames, covered front porch gable awning on white pillars, exterior brick chimney rising up the west wall, curbside rural mailbox with red signal flag, foundation flowerbeds, shade tree, stone birdbath, sloped concrete driveway to the garage, and Ned Flanders' olive-green house (744 Evergreen Terrace) next door to the west.
- Josh Weinstein's staff floor plan and TheRealJims' *Simpsons Mysteries — 742 Evergreen Terrace* architectural breakdown.
- [Homer's pink sedan](https://simpsons.fandom.com/wiki/Pink_Sedan) parks nose uphill on the west half of the drive. The dent is part of the left fender. The bent aerial, [rear plate](https://simpsonswiki.com/wiki/License_plates_in_The_Simpsons) and column shift distinguish it from the wagon. The model and hinge axes follow the slope. The [garage sheet](../garage/sheet.md) covers the wash, radio and winter effects shared by both cars.

## Size and shell

- **Room:** 10.28 m west to east by 8.0 m south to north, plus the east driveway and walkable west side-yard garden path (`outdoors.also`) connecting around the house into the back yard.
- **Ground:** the lawn is two 17 cm steps below the house floor (`offset` `[0, -13.48, -0.34]`). Two concrete steps rise to the covered front porch landing level with the front hall.
- **Walls:** the north wall is the two-storey house front seen from outside, with clear two-way see-through windows into the living room, dining room, parents' bedroom, stairwell landing, bathroom and Maggie's nursery, plus the garage doorway and Ned Flanders' gable glimpsed across the west hedge.

## Props and landmarks

| Prop | Details | Tag |
|---|---|---|
| doorbell push | Brass wall plate and push button by the front door latch | fixed, button |
| porch light & gable awning | Brass porch lantern under the pitched porch roof supported by white trim pillars | fixed |
| mailbox | Rural post-mounted mailbox by the sidewalk with hinged front lid, pivoting red flag, and grabbable rolled-up *morning newspaper* inside | opens, grabbable part |
| birdbath | Sculpted stone pedestal birdbath on the east lawn (`vessel`: fills with rippling water from the garden hose) | fixed, vessel |
| flowerbeds, organic trees & shrubs, stepping stones, side garden path, brick chimney, Flanders' house | Brick-edged foundation flowerbeds with organic multi-lobe cartoon shrubs, swept west & east lawn shade trees (`plantings`), stepping stones to the driveway, concrete west garden path to the backyard, living-room brick chimney, seamless coplanar-merged house facade, and 744 Evergreen Terrace next door | fixed |

## Interactive

- White gutters collect rain from the house, porch and garage. Water spills from the downpipes into small grates. Buried pipes take it to the storm drain by the kerb.
- The birdbath also catches rain. Its surface ripples as it fills.
- **Doorbell** (`behaviours/doorbell.gd`): push or strike with a thrown prop to chime "ding-dong" inside the front hall.
- **Front door**: opens into the front hall via its outside brass knob (`Door.entrance`), and sports the Simpsons' brass spread-wing eagle door knocker on its upper panel (`DoorKnocker`).
- **Mailbox**: fold down `moving mailbox door` to grab the rolled-up `morning newspaper`, and flip `moving mailbox flag` up or down.
- **Stone birdbath**: catches water sprayed out onto the lawn from the garage garden hose.
