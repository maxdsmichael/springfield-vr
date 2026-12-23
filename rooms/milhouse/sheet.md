# The Van Houten house

Built for the PC town. Headset review is pending.

## References

The low pink ranch, dark red roof and projecting front window distinguish this house from its taller neighbours. [Location article](https://simpsons.fandom.com/wiki/Van_Houten_House) and [gallery](https://simpsons.fandom.com/wiki/Van_Houten_House#Gallery).

## Size and shell

The room measures 10 m east to west and 10 m south to north. Its ceiling is 3 m high. Door and furniture clearances set the walking scale. The room offset is `[34, -7, -0.34]` in house coordinates.

- The south opening starts 4 m along the wall. It is 2 m wide and 2.3 m high.

## Layout

The entry and mudroom open into the television lounge and dinette. The bedroom has a desk and collector shelves facing the play area. Look for the constellation board.

## Props

| Object | Size check in metres | Tag | Source |
|---|---|---|---|
| family sofa | x 0.74–0.94, y 2–2.2, z 0.75–0.92 | fixed | sofa |
| lounge floor lamp | z 1.52–1.68 | fixed | floor_lamp |
| play table | x 0.64–0.72, z 0.39–0.45 | fixed | rumpus_table |
| reflex speed ball | z 0.74–0.82 | opens | reflex_bag |
| squeaky duck | x 0.11–0.16 | grabbable | rubber_duck |
| bowling ball | x 0.16–0.2 | grabbable | practice_ball |
| doorbell push | button 1.15 above the ground | fixed, button | built from sizes |

## Interactive

Take the mail or lounge remote. Pull out a bedside drawer. Look under the television and around the aerial to check the fitted chassis.

**Doorbell** (`behaviours/doorbell.gd`): the push is on the street side, to the right of the opening. Its bell rings in this house only. With [clips from your own episodes](../../docs/audio-and-clips.md), each press brings the next answer from inside. Late at night you hear other answers, and they are not pleased. Press again or walk in and they stop.

## Checks

The room has 6 inspection views in [the spec](spec.json). Model sources and licences are in the [catalogue](../../models/models.json).

## Headset walkthrough

Cross the opening both ways and try the listed objects at arm’s length. Check the wall joins from a low angle and compare both eyes. Repeat in rain.
