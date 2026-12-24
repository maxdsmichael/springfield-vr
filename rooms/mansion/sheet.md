# Burns Manor

Built for the PC town. Headset review is pending.

## References

The gate on Mammon Avenue frames the formal approach. This estate has its own reception rooms and library. [Location article](https://simpsons.fandom.com/wiki/Burns_Manor) and [gallery](https://simpsons.fandom.com/wiki/Burns_Manor#Gallery).

## Size and shell

The room measures 22 m east to west and 17 m south to north. Its ceiling is 5.6 m high. Door and furniture clearances set the walking scale. The room offset is `[-136, 85, -0.34]` in house coordinates.

- The south opening starts 10 m along the wall. It is 2 m wide and 2.3 m high.

## Layout

Follow the double-height hall toward the grand stair. Turn west to the tea table and hearth, or east into the library. Private upper rooms are outside this build.

Somebody is at home. A coat and an umbrella are by the street door. Logs and fire irons wait at the hearth, and a letter was started a few times at the writing desk. In the library a chair is pulled out from the reading table, the steps are at the south bookcase, and the post was opened beside the armchair. Most of the hall and the south end of the reception room are left empty on purpose.

## Props

| Object | Size check in metres | Tag | Source |
|---|---|---|---|
| couch | x 0.8–0.83, y 2–2.2 | fixed | sofa |
| grandfather clock | z 1.9–2.1 | fixed | longcase_clock |
| floor lamp | z 1.5–1.7 | fixed | floor_lamp |
| tea tray | x 0.25–0.29 | grabbable | tea_tray |
| valley picture | x 0.035–0.045, y 0.8–0.88 | grabbable | valley_print |
| hall coat stand | z 1.75–1.82 | fixed | coat_stand |
| hall plant south | z 1.12–1.18 | fixed | potted_aloe |
| log basket | z 0.52–0.56 | fixed | log_basket |
| fire irons | z 0.74–0.77 | fixed | fire_irons |
| writing lamp | z 0.44–0.48 | fixed | table_lamp |
| writing paper basket | z 0.34–0.38 | fixed | paper_basket |
| library steps | z 1.49–1.54 | fixed | library_steps |
| doorbell push | button 1.16 above the ground | fixed, button | built from sizes |
| reading chair | z 0.92–0.96 | fixed | side_chair |

The everyday pieces are a small kit of original models. [One script](../../tools/blender/make_town_props.py) makes them, and they suit any building in town.

## Interactive

Take the mail at the entrance. Lift a cup from the tea service and check the writing desk and map chest from the sides.

Lift the umbrella out of the coat stand. Take the mug from the reading table or the letters beside the armchair. The other new pieces stay where they are: the steps cannot be climbed and the three reading lamps do not light.

**Doorbell** (`behaviours/doorbell.gd`): a brass push on the pilaster to the right of the opening rings a deep bell in the hall. With [clips from your own episodes](../../docs/audio-and-clips.md), each press brings the next answer of the household. Press again or walk in and they stop.

## Checks

The room has 6 inspection views in [the spec](spec.json). Model sources and licences are in the [catalogue](../../models/models.json).

## Headset walkthrough

Cross the opening both ways and try the listed objects at arm’s length. Check the wall joins from a low angle and compare both eyes. Repeat in rain.
