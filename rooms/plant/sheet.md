# The power plant and Sector 7G

Built for the PC town. Headset review is pending.

## References

Burns Verkaufen der Kraftwerk, season 3 episode 11, at 06:59 and 14:20 informed the blue frontage and purple wraparound desk. [Location article](https://simpsons.fandom.com/wiki/Springfield_Nuclear_Power_Plant) and [gallery](https://simpsons.fandom.com/wiki/Springfield_Nuclear_Power_Plant/Gallery).

## Size and shell

The room measures 32 m east to west and 30 m south to north. Its ceiling is 5.8 m high. Door and furniture clearances set the walking scale. The room offset is `[161, -156, -0.34]` in house coordinates.

- The south opening starts 15 m along the wall. It is 2 m wide and 2.3 m high.
- The north opening starts 23 m along the wall. It is 2 m wide and 2.3 m high.

## Layout

Follow the centre aisle to the rail opening. Turn west through it, then north past the stool into 7G. Return through the gap and follow the eastern runner north to the executive office. Look for the break area and gallery.

## Props

| Object | Size check in metres | Tag | Source |
|---|---|---|---|
| boiler tank a | z 4.4–4.8 | fixed | hot_water_tank |
| boiler tank b | z 4.4–4.8 | fixed | hot_water_tank |
| master panel | z 0.8–0.9 | opens | wall_box |
| feedwater valve | z 0.14–0.18 | opens | round_plate |
| storm gauge | z 0.27–0.29 | fixed | round_plate |
| operator stool | z 0.58–0.66 | grabbable | shop_stool |
| punch clock | z 0.4–0.5 | fixed | wall_box |
| punch card | 0.16 high, in the rack by the clock | grabbable | room geometry |

## Interactive

Turn the three dials to copy the yellow columns in green. Press Start to check them. Vent selects another round, the lever gives a hint and the red button resets the dials. The controls run a lunch puzzle only. With [clips from your own episodes](../../docs/audio-and-clips.md), the screens answer after the beep: Start, a wrong try, Vent, the lever and a win each have their own. The red button or a power cut silences them. Lift the pail by the mug.

**Punch clock** (`behaviours/punch_clock.gd`): take the card from the rack beside it and push its end into the slot. The clock draws it in and stamps it. With [clips from your own episodes](../../docs/audio-and-clips.md), the shift begins with a song. Pull the card out to stop it.

**Vending machine** (`town/works/vendor.gd`): push one of the three keys. It lights up, the machine clunks and keeps its goods. With clips, somebody then has trouble with it. A push while they talk stops them. After the last one it is quiet for two minutes.

**Soda can** (`behaviours/soda_can.gd`): on the table in the break room. Take it and pull the trigger to open it, then drink or pour. With clips, somebody remarks on it.

The round gauge above the red feedwater wheel reads rainfall and runoff from the plant roof. Its green light follows the plant district. Turning the wheel leaves both needles alone.

## Checks

The room has 7 inspection views in [the spec](spec.json). Model sources and licences are in the [catalogue](../../models/models.json).

## Headset walkthrough

Cross the opening both ways and try the listed objects at arm’s length. Check the wall joins from a low angle and compare both eyes. Repeat in rain.
