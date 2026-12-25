# Heat, damp, frost and snow

The air in Springfield has a temperature and holds water. So does the air in each room of the house, in each building of the town and in each family car. Mist and frost on a window are what that air leaves on cold glass. Nothing sets them. No scene, phone alert or radio report can write to a pane.

The same air decides what falls from the sky, and what that leaves on the ground and on the cars: snow, water, ice and hoar frost.

The code is in `godot/lib/climate/`.

## What you see

- A warm room frosts its windows when a hard cold comes. Frost starts at the rim of a pane, where the glass sits in its cold frame. Crystals spread until they meet.
- A room with no heating has little damp to give. Its glass stays clear or takes a thin, patchy frost.
- A shower mists the bathroom window. The mist dries when the steam has gone.
- A car steams up when wet boots and a hot heater fill it with damp air. Air sent to the windscreen clears it from the slots upward.
- Rain beads on the outside of glass. That is separate, and is still drawn by `lib/precipitation.gd`.
- Snow lies as deep as it has fallen. It lies on a cold roof and melts on a warm bonnet. It stays when the sky clears in frost and goes in a thaw.
- Water that is still there when the cold comes turns to ice: on a windscreen, on paint and on the road.
- A clear, still night leaves hoar frost on a car's roof and screen, and none on its door glass.

## One clock, twenty times fast

Heat and damp are slow. A pane takes minutes to mist over. A house takes hours to cool. So the air runs faster than the wall clock. The factor is `PACE` in `lib/climate/climate.gd`, and it is 20. One real second is twenty simulated seconds.

Only the clock is quick. The equations and the constants are the real ones: the heat that glass and walls pass, the vapour that air can hold, the heat that freezing gives up.

The clock steps five times a second while something is changing. It stops when the weather has arrived and every room, building and car is at rest. A change of weather, a door, a dial, the ignition or the power wakes it.

## The air outdoors

`lib/weather.gd` says what kind of day it is. `lib/climate/outdoors.gd` says what that means: degrees, damp, wind and sun, by season, sky and hour. A winter afternoon under cloud is about −3 °C. A blizzard is arctic air at about −16 °C in the afternoon and −24 °C before dawn, with a 15 m/s wind.

New weather is a new mass of air arriving. The thermometer follows over some minutes. It does not jump. `FRONT` is 420 simulated seconds, so most of a blizzard's cold is there 21 real seconds after it starts. That is a very sharp front, but a real one.

## What falls

The weather says that something falls, and how much water it holds. The air says what it is. The test is the wet-bulb temperature: how cold a wet thing gets in that air. Dry air cools a falling flake, so snow can fall a degree or two above freezing.

| The air | What falls |
|---|---|
| Hard frost, below about −8 °C | Powder: fine, dry and light. It does not stick to cold paint or glass. Wind packs it. |
| A few degrees of frost | Snow. |
| Around freezing | Wet snow: big flakes that stick to everything. |
| A degree or so above | Sleet: part rain, part ice. |
| Warmer | Rain. |

So a winter afternoon of "snow" at −3 °C gives about 1.3 cm an hour of snow that weighs 116 kg a cubic metre. Flurries give 0.3 cm an hour. A blizzard at −24 °C gives powder, wind-packed to nearly 300 kg a cubic metre. Winter rain is rain in the afternoon at 4.5 °C and sleet before dawn at 1.5 °C. A cold front turns rain to sleet to snow by itself.

The flakes that you see follow this. Powder is small and slow, wet snow is big and quick, and sleet is small and fast. The weather picks how many there are.

## Snow, water and ice on a surface

`lib/climate/surface.gd` is one square metre of anything under the sky: a roof, a bonnet, a pane, a lawn, a road. It holds four things and counts every gram of them.

- **Loose snow.** It can be brushed off. It packs down with time and under its own weight.
- **Water.** Rain, or snow that melted. Some stays on the surface and the rest runs off.
- **Ice.** Water that froze where it stood. It cannot be brushed off. It must be scraped or melted.
- **Hoar frost.** Damp from the air that froze straight onto the surface.

Heat comes from the air and the wind, the sun, the open night sky, and what is under the surface. Snow on warm steel melts. Melting takes a lot of heat, so a surface stays at 0 °C until its snow has gone. A blanket of snow keeps the cold air from what is under it. The night sky takes heat from a surface that faces it, and takes less under cloud.

## Snow on the ground

`lib/climate/ground_cover.gd` keeps two surfaces: a lawn and a road. The town's paints and the blanket on the drive show the depth of the snow on them.

- Snow builds up as fast as it falls. From bare ground, "snow" weather shows the first white after about 11 simulated minutes, which is 33 real seconds. It is 1.3 cm deep after an hour and 6 cm after five. So the full look of "snow" weather takes about 15 real minutes to build from nothing.
- A scene that begins in snowy weather finds the snow of the days before: 2.4 cm in flurries, 6.2 cm in snow, 11.5 cm in a blizzard and 42 cm when snowed in. So a picked scene looks as it always did.
- The first snow after a mild day lies on the grass in a quarter of an hour. The road is dark and heavy and still warm. It melts the snow for 50 minutes before any lies.
- Snow that lies stays when the sky clears in frost. Nothing eases it away.
- Winter rain at 4 °C soaks 5 cm of snow to a centimetre of slush in half an hour. Most of that has melted four hours later. While it thaws, the streets are wet and the hollows fill.
- When the forecast moves to another season in its own time, the air is that season's at once. The snow that lies stays, and thaws in the new air: 6 cm goes in a few real minutes of spring, with slush, wet streets and meltwater in the gutters. The snow on the cars does the same.
- Snow on ground that is still warm from summer melts from below. It is wet underneath and shows as slush.
- The blanket on the drive at 742 deepens by what the lawn's snow deepens by. A shovelled cut fills again as fast as snow falls: 1.3 cm an hour in snow and 2 cm an hour when snowed in. The air's hour is three real minutes.
- A wet road freezes over when a clear cold night follows the rain: after about 24 simulated minutes. A family car on that ice pulls away softer and brakes earlier, as it does on snow.

The film can hold the weather finished for a take (`landscape.hold`). The ground then shows the drawn look for that weather. When the film ends, it gives back what lay on the ground and on the cars before.

## 742 Evergreen Terrace

`lib/climate/house_air.gd` gives each room its own air. Rooms pass heat through shared walls, floors and doorways. An open door or a raised sash lets air through.

- The furnace in the basement heats the house to 20.5 °C through its ducts. It needs its burners lit and the power on.
- The garage and the basement are not heated. On a grey winter day the garage sits near 1 °C and the basement near 15 °C.
- The stove, the oven, the fireplace, a running shower and the people in a room add heat and damp.
- Each window has a middle and a rim. Both are single glass.

Cut the power on a freezing night and the hall falls to about 11 °C in four hours. Open a window and that room cools.

## The town

`lib/climate/town_air.gd` gives every building with window glass one body of air. The kind of building decides how it is heated. Nobody picks a building to be warm or cold by hand.

| Kind | Heating |
|---|---|
| Houses and flats | Warm all day and night, 19 to 22 °C. Each home differs a little. |
| Shops | 19.5 °C from 8 in the morning to 9 at night, then 14 °C. |
| The Kwik-E-Mart | Warm all night. |
| Moe's | Warm from 3 in the afternoon to 2 in the morning. |
| Offices and the plant | 20.5 °C from 7 to 6, then 13 °C. |
| The school | 20 °C from 7 to 4, then 12 °C. |
| The church | Kept at 8 °C, only to stop it freezing. |
| Warehouses | No heating at all. |

Three homes in ten, and half the offices, have storm windows: a second sheet outside the first. Their inner glass stays warm and clear.

A block that loses its power loses its heating. A home there cools by about 7 °C in three hours of a blizzard.

The 28 buildings with no heating are the warehouses and sheds: F3-n1, F3-n2, F3-s1, F3-s2, F4-n1, F4-n2, F4-s1, F5-n1, F5-n2, F5-s1, F5-s2, F6-n1, F6-n2, F6-s1, F6-s2, G3-n1, G3-n2, G3-s1, G3-s2, G4-n1, G4-n2, G4-s1, G4-s2, G6-n1, G6-n2, G6-s1, G6-s2 and row-22. The town test prints this list, so it follows the map if the map changes. By half past nine at night the school, the school commons and the church are also cold enough to count as unheated. Shops and offices have turned down by then but stay above 12 °C.

Moe's has no window glass in the town model, so it shows nothing.

## The family cars

`lib/climate/cabin.gd` gives each car a cabin: air, seats and trim, an engine that warms up, mats that hold melted snow, and every pane of glass. The sedan has six panes and the wagon seven.

The two heater dials are the driver's only say. **HEAT** sets how much of the engine's warmth reaches the air. **MODE** sends that air to the face, the feet or the windscreen. The fan brings in outdoor air, which is dry in a frost.

- A parked, empty car is as cold and dry as the street. Its glass is clear.
- A driver breathes about 60 grams of water an hour into the cabin. Snow comes in on boots.
- Warm glass melts the snow that lands on it. Glass below freezing lets it lie. The snow drawn on the screen follows the cabin in this.

The cabin exists only where the PC dashboard does. A car without one keeps clear glass.

### It fogs again

Clearing the screen does not keep it clear. These are a blizzard night, twenty simulated minutes each, after the screen was cleared.

| What the driver does | What happens |
|---|---|
| Sends the hot air to the feet | Wet mats steam. A film is back on the screen after 7 minutes (22 real seconds). A fifth of the view goes, and a third of the back glass. |
| Sends it to the face vents | The screen stays clear. The air still passes it. |
| Turns the heat off, air on the screen | The screen stays clear, because outdoor air in a frost is dry. The cabin falls to −14 °C. |
| Switches the engine off and stays in the car | Breath has nowhere to go. A film is back after 10 minutes (29 real seconds) and hides a quarter of the view. |
| Switches off and leaves the car | Almost nothing. An empty car has no damp to give. |

## Snow, ice and frost on the cars

`lib/climate/car_shell.gd` is the outside of a car in seven parts: the bonnet, the lower and upper windscreen, the roof, the back glass, the boot and the side glass. Each part is a surface, with what is under it.

- The roof has the cabin under its lining. Snow lies on it for a long time.
- The bonnet has the engine bay under it. A hot engine clears an hour's snow from it in about 23 simulated minutes. When the car is parked in frost afterwards, the meltwater that is left freezes to ice.
- The glass has the cabin's own panes under it. Hot air on the screen melts what lands there, from the slots upward.
- Upright glass catches little. The door glass stays almost clear in still snow.
- At speed, dry powder does not stay on cold glass or paint, and the wind of the road sweeps loose snow from the roof. Wet snow and snow on a warm, wet screen stick.
- The wipers push away what has landed since their last pass. They cannot move a deep load that built up while the car stood, and they cannot move ice.
- Rain that is still on the glass when a frost comes is a sheet of ice ten simulated minutes later.
- Lifting the bonnet or the boot lid tips its snow off.

A car parked outdoors in a scene that begins in snowy weather is under that weather's snow. In flurries that is 2.4 cm on the roof, and the wipers can clear the screen. In "snow" it is 6 cm, and the screen needs the brush. A car in the garage is bare.

`lib/car_snow.gd` draws the snow as one sheet over the car, as deep as each part's snow. It remembers where a brush has been, so snow that falls later fills a brushed stripe slowly, as in life.

The motor sends each interval the rubber crosses on the way up and back, including both stops between frames. The sheet and the dusting on the glass share a strip of 512 angles, about 2 mm apart at the blade tip. Each angle remembers how much snow had fallen at contact. The lower and upper glass have separate rows because the vents warm the lower glass first. A small roll of loose snow moves ahead of the blade and leaves a ridge at the tip. The ridge is an estimate of the displaced powder. Heat and ice still come from the car's own surfaces.

Where the snow lies comes from the shape of the car, measured once when the house loads:

- Snow lies on what is level, and on a slope that runs along the car as far as 56 degrees. So it lies on the screen and the back glass, which lean on the body under them.
- A slope across the car has nothing to lean on. Snow thins from 35 degrees and is gone at 48. So it stops at the shoulder of a wing and at the edge of the roof.
- The snow ends in a rounded shoulder that comes down to the paint. Deep snow comes down over 12 cm. A dusting comes down over 4 cm. It has no wall at its edge.
- Its edge follows the shape of the car and not each fold of the body. The edge is smoothed over 45 cm along the car.
- Snow bridges the gap between two panels. It fills the foot of a step where one panel stands a few centimetres over the next.
- A sharp crest that stands more than 2 cm over the body beside it shows through thin snow. So do a roof rail and a wiper arm.
- A ledge narrower than 15 cm, a door handle and a mirror show no snow. A flat place smaller than 25 cm square, away from the rest, shows none.

### The snowbrush

Each family car has a snowbrush with an ice scraper on its end. It lies on the back seat, on the passenger's side. `lib/snow_brush.gd` builds it.

- The bristles push loose snow off paint and glass, where they pass.
- The blade takes ice and hoar frost off glass, where it passes. It also clears the door glass.
- A part that is brushed nearly clean is clean: its snow is gone from the surface too, so nothing melts there later.
- It makes no sound yet. See `docs/sound-audit.md`.

## How long things take

These come from the checks below. Real seconds are simulated seconds divided by 20.

| What | Simulated | At the wall clock |
|---|---|---|
| Blizzard starts. Frost first shows at the rim of the living room window | 11 minutes | 34 s |
| A fourteenth of the house's glass is hidden | 10 minutes | 30 s |
| Half of the house's glass is hidden | 30 minutes | 90 s |
| A ninth of the plain homes' glass in town is hidden | 10 minutes | 30 s |
| Seven tenths of it is hidden | 30 minutes | 90 s |
| Car left alone in the blizzard. Frost first shows at the rim of the screen | 14 to 15 minutes | 42 to 43 s |
| Hot air to the screen clears its lower part | 48 s | under 3 s |
| Hot air to the screen clears all of it | 4 minutes | 11 s |
| A shower mists the bathroom window | 5 minutes | 16 s |
| Engine start clears a car misted by rain | 1.5 minutes | 4 s |
| Snow starts on bare, cold ground. The lawns show white | 11 minutes | 33 s |
| A wet windscreen in a sudden frost is a sheet of ice | 10 minutes | 30 s |
| A wet road on a clear cold night has ice on it | 24 minutes | 72 s |
| A hot engine clears an hour's snow from the bonnet | 23 minutes | 69 s |

After thirty minutes of blizzard the town looks like this. Each figure is the share of the view that frost hides in the middle of a pane.

| Buildings | Indoors | Hidden by frost |
|---|---|---|
| Homes with one sheet of glass | 18 to 21 °C | 0.69 |
| Homes with storm windows | 18 to 21 °C | 0 |
| The school | 19 °C | 0.39 |
| The church | 7 °C | 0.25 |
| Shops | 18 °C | 0.21 |
| Offices | 20 °C | 0.18 |
| Warehouses | −5 °C | 0.11 |

After three and a half hours the warm homes, the school and the church have frosted right over, and the shops nearly. The offices are half hidden. The warehouses stop at 0.12.

## A cold building in a sudden frost

Glass that has stood in steady cold beside a cold room is clear. There is nothing to put frost on it.

A sharp front is different for a while. A warehouse is still a little warmer and damper than the new air outside. Its concrete floor gives up damp for hours as it cools. Some of that lands on the glass, which is the coldest thing in the building. So a warehouse takes a thin scatter of frost in a blizzard and never frosts over. An unheated car left out overnight does the same.

## The Christmas drive

On the route the weather is flurries, then the blizzard. Homer turns the heat up about three seconds after the storm arrives. He sends it to the screen at four and a half seconds. He turns it right up during the radio report.

His windscreen stays clear through the whole scene. Left alone it would show frost at its rim 43 seconds after the storm arrives, which is after the report has ended. So the heater is ahead of the cold, as he means it to be. The frost the film can show in that time is on the windows of warm houses, from about half a minute after the storm starts, and more with every street after that.

Two numbers change these times, and both are honest ones to change: `PACE`, the one speed-up for everything, and `FRONT`, how fast the cold arrives.

## For a scene or a test

- `weather.climate.finish()` says the weather has been like this for a long time. The air outdoors is there and everything indoors has followed. The first day uses it, and so does a scene that is picked whole. A new season uses it too.
- `weather.climate.advance(seconds)` runs the air on by that many simulated seconds, in the same steps as the live clock.
- `car.cabin.settle()` is a journey long under way: a warm engine, the dials as they are, the driver in his seat.
- `car.cabin.reset()` is the morning's car: cold, dry and clear.
- `car.cabin.hidden()` is how much of the road the film on the windscreen hides, 0 to 1.
- `fall.frost` is how much of the house's glass frost hides, as one number. The rooms write it. Nothing should set it.
- `car.shell.tops[part]` is the snow, water, ice and frost on one part of a car. `car.shell.settle()` is a car that has stood in this weather for days. `car.shell.reset(degrees)` is a bare, dry car.
- `weather.ground` is the ground's snow. `weather.ground.lay(metres)` puts that much snow down. `landscape.pass_time(seconds)` runs the ground, the air and the cars on together.

To make frost, snow or ice, change what is real: the weather, the hour, the heating, the power, a door, a dial.

## What is left out

- A room's air, furniture and walls are one temperature. A draught chills a room more slowly than in life.
- A town building is one room. Its upper floors are not colder than its shop.
- Frost that thaws shows as heavy mist until it dries or runs to the sill. No drops are drawn running.
- Sun warms a room through its glass but does not clear one side of a street first.
- The Quest has no cabin air. The PC dashboard is not built there.
- The ground is two surfaces for the whole town: a lawn and a road. Snow is as deep in the shade as in the sun, and no drifts form from it. The drifts against doors when snowed in are still drawn by `lib/drive_snow.gd`.
- Roofs, the town's third car and the parked cars show the town's snow, not their own.
- Snow that is brushed off a car is gone. It does not pile up beside the car.
- A bare hand cannot wipe snow off a car. It needs the brush.
- Snow does not hang over the edge of a roof, and it does not slide off a screen in one piece when it thaws.
- The sun's shade on a car's snow is found 5 cm over the snow. A wiper arm or a roof rail casts no shadow on the snow beside it.
- The number of flakes in the air comes from the kind of weather that was picked, not from the rate that the air works out.
- Snow does not blow off the ground, and ploughs do not clear the roads. The drift at the front door fills again only as fast as snow falls. Wind does not carry snow into it.
- In the house without the town, the blanket on the drive is there only in snowy weather. It goes when the weather is changed to a dry one.

## What it costs

While awake, one step of everything is about 0.2 ms on a desktop: the house, both cars and 20 of the town's buildings. The outside of a car is seven surfaces and costs about 0.02 ms a step. The ground is two. The buildings take turns, so each is stepped every 2.6 real seconds. Asleep it costs nothing. Working out a whole new day takes about 50 ms for the town and 25 ms for the house. That happens once, while the town loads, and again when a season or a scene is picked whole.

The snow on a car is one mesh of about 3,000 points with one material. It is drawn only while snow lies. Its shape is worked out once, while the house loads. That takes about 25 ms for each car on a desktop. A brush sends the patches that it cleared to the renderer at most 15 times a second.

The glass looks its film up in a small table: one texel for each window of the house and one for each building of the town. A sheet of window glass carries its number in the colour of its corners. The table is sent to the renderer only when a value changes by a sixty-fourth. A sheet with no mist, frost or rain on it is not drawn.

## Checks

Run these from the project root. Use the path to your Godot if it is not on the path.

```sh
godot --headless --xr-mode off --path godot --script res://tests/climate/physics.gd
godot --headless --xr-mode off --path godot --fixed-fps 72 --script res://tests/town/vehicle/demister.gd
godot --headless --xr-mode off --path godot --script res://tests/town/vehicle/car_snow.gd
godot --headless --xr-mode off --path godot --quit-after 300000 res://tests/test_house.tscn -- --media tests/media --room climate
godot --headless --xr-mode off --path godot --fixed-fps 72 res://town/main.tscn -- --pc-detail --run-shot-script res://tests/town/climate.gd
```

- `physics.gd` checks the equations alone: vapour is neither made nor lost, a warm house frosts and a cold one does not. It also checks what falls, and the snow, thaw and ice on a roof, a road and a lawn.
- `demister.gd` turns the real heater dials with a wrist and reads the cars' glass. It also plays the Christmas drive's three turns, and the ways a cleared screen fogs again.
- `car_snow.gd` snows on a car, brushes it, scrapes it, runs its wipers and its engine, and freezes it.
- `--room climate` runs the house through a grey day, a blizzard, a power cut, a thaw, a shower, an open window and summer rain. Look for `CLIMATE room test ran to its end`. A script error stops a room test without failing it.
- `tests/town/climate.gd` does the same for the town's buildings and both cars, and prints the heated and unheated lists.

The last two take pictures in a desktop window. Leave out `--headless` and add `--views` with a folder outside the project.
