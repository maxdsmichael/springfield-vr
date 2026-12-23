# 744 Evergreen Terrace

Built for the PC town. Headset review is pending.

## References

The street reference shows two storeys, red trim and a striped canopy. Only the ground floor opens. [Location article](https://simpsons.fandom.com/wiki/744_Evergreen_Terrace) and [gallery](https://simpsons.fandom.com/wiki/744_Evergreen_Terrace#Gallery).

## Size and shell

The room measures 7 m east to west and 9 m south to north. Its ceiling is 3 m high. Door and furniture clearances set the walking scale. The room offset is `[-9.5, -5.48, -0.34]` in house coordinates.

- The south opening starts 2.5 m along the wall. It is 2 m wide and 2.3 m high.

## Layout

Walk past the umbrella stand to the hearth and sofa. The opening behind the parlour leads to the kitchen and breakfast nook. Check the view through the serving hatch.

## Props

| Object | Size check in metres | Tag | Source |
|---|---|---|---|
| parlour sofa | x 0.72–0.92, y 1.95–2.15, z 0.74–0.92 | fixed | sofa |
| grandfather clock | x 0.28–0.33, y 0.45–0.51, z 1.96–2.06 | fixed | longcase_clock |
| reading floor lamp | z 1.52–1.68 | fixed | floor_lamp |
| entry console | y 0.9–0.98, z 0.74–0.81 | fixed | entry_console |
| fresh berry pie | x 0.26–0.3 | grabbable | berry_pie |
| doorbell push | button 1.15 above the ground | fixed, button | built from sizes |
| kitchen dishwasher | x 0.56–0.64, z 0.84–0.9 | fixed | dishwasher |

## Interactive

Take the morning mail and pass a cocoa mug between hands. Check the pantry and kitchen drawers from both ends of the counter.

**Doorbell** (`behaviours/doorbell.gd`): the push is on the street side, to the right of the opening. Its bell rings in this house only. With [clips from your own episodes](../../docs/audio-and-clips.md), each press brings the next answer from inside. Some bring their own bell, so ours keeps silent. Press again or walk in and they stop.

## Easter eggs

Walk around the garage to the back lawn. The [steps](../flanders-steps/sheet.md) beside the vent lead to the [Shelter-ini](../flanders-shelter/sheet.md) from *Bart’s Comet*.

## Checks

The room has 5 inspection views in [the spec](spec.json). Model sources and licences are in the [catalogue](../../models/models.json).

## Headset walkthrough

Cross the opening both ways and try the listed objects at arm’s length. Check the wall joins from a low angle and compare both eyes. Repeat in rain.
