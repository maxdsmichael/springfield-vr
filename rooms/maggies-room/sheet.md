# Maggie's room

The nursery is upstairs at the front of the house. It measures 2.56 by 3.96 m with a 2.44 m ceiling. The door swings in from the upstairs hall. Keep its full arc clear. The crib sits in the northeast corner, away from the window. Leave a clear path from the door to the changing pad and the toys.

## Things to try

- Turn the mobile by its sun or brush it with an open hand. The music box plays Brahms’ Lullaby at the speed of the mobile. It slows and stops with it. With [clips from your own episodes](../../docs/audio-and-clips.md), somebody sings to the baby after a long spin. Turn the mobile again to hear the music box instead.
- Strike any of the six xylophone bars with a finger, the mallet or a block. The long bar sounds lowest. Stack the six wooden blocks or knock the tower down.
- Reach for the pacifier on the changing table. Hold it near your mouth, listen for the two sounds and feel two taps. Move it away to stop. Try picking up the powder bottle and each closed pin.
- Open a drawer by a knob. Take out a teether with your free hand. Put it in another drawer, close the drawer and open it again. Try both knobs on a wide drawer.
- Squeeze the rubber duck, stack the wooden shapes or roll the ball into the three pins. The shelf has an empty cubby for putting things away.
- Switch off the ceiling lamp by the door. Press the large star over the shelf to turn all four stars on or off. Draw the yellow curtains.
- Choose **Tidy the house**. The toys return to their places, the drawers close with their original contents, the night light goes out and the tower stands again.

## The changing table

The furnished model shows three drawers over two pairs. The [room spec](spec.json) keeps the loose accessories and replaces the painted cabinet with seven separate open boxes. Each has a floor, two sides, a back and a front. Each travels 34.5 cm. The wider top drawer holds bibs. The end drawers each hold a teether.

| Row | South end | Middle | North end |
|---|---|---|---|
| Top | Coral teether | Folded bibs | Mint teether |
| Middle | Changing cloths | | Empty |
| Bottom | Empty | | Crib sheets |

The last two rows have two equal drawers each. Always check the fronts in the furnished room as well as in the four clay views. A hand reaching inside must be able to lift a small thing without jamming the drawer below.

## Sources and checks

The room follows the staff floor plan and the nursery in the player's game. The game supplies the crib, mobile, changing supplies, ring, xylophone and window. The new cabinetry, shelf, night light and play shapes come from dimensions. The [model catalogue](../../models/models.json) credits the other pieces.

The [sound index](../../godot/sounds/README.md) covers the recorded rubber squeak, xylophone, duck and music box. The [two pacifier fingerprints](clips.json) find complete pairs in the player's copies of S04E10 and S07E01. Follow the [audio guide](../../docs/audio-and-clips.md) to install them. The rubber recording covers missing clips.

Run the [room test](../../godot/tests/rooms/maggies-room.gd) with `python tools/test_godot.py --room maggies-room`. On a Quest, use [the nursery tour](../../docs/quest-testing.md). Check the grip and the sound level by hand too.

## Still open

Compare the nursery colours to the reference. The blocks are plain. The garage setback below the southeast corner is a house layout question.
