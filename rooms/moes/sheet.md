# Moe's Tavern

In the PC town the short east wall of the study faces Walnut Street. The town turns the whole room group a quarter turn. Walk in through the porthole door and look straight ahead for the restroom sign. The pool table and three booths are on the left, with the bar along the shared wall on the right. King Toot's has its own entrance beyond the instrument window.

The [daylight exterior](https://simpsons.fandom.com/wiki/File:Moe%27s_Tavern.PNG) guides the timberwork, door and diamond windows. Compare the bar and rear wall in [Homer Loves Flanders](https://simpsons.fandom.com/wiki/File:Homer_Loves_Flanders_46.JPG) and [Eeny Teeny Maya Moe](https://simpsons.fandom.com/wiki/File:Eeny_Teeny_Maya_Moe_(051).jpg). Dimensions and back rooms follow the local study.

## Love tester and telephone

The love tester stands in the corner by the street window. Squeeze its grip and hold on. The lamps climb, flutter and settle on one of seven verdicts, never the same twice in a row. Let go early and they drop. The words on it are our own. The [first script](../../godot/behaviours/love_tester.gd) makes it work, the [second](../../godot/lib/pc_shapes/love_tester.gd) draws its case on the PC.

The telephone on the bar is the same free model as the one in the school's office, in red, with calls of its own. The study has a love tester and a telephone too, but nothing on them moves. The build leaves those two out.

## Pool practice

The west door by the dartboard opens onto a landing. Use the Classic study with the back rooms for the furnished men's room and office. The earlier study supplies the bar alone. Both versions use three working passage doors and four separate acoustic spaces. The office and restroom furnishings are fixed scenery. The room builder creates the walls and moving doors. The landing and the two rooms behind it share the tavern's coordinate system, separate from the house.

This is a separate destination. Start with `-- --moes` on PC or put a file named `moes` beside the app's media folders on Quest. The house still starts on the porch.

The reference is the player's editable Classic tavern study. The room measures 9.60 by 7.60 m with a 2.85 m ceiling. The table runs east to west under the light at (4.80, 2.86). Its bed is 2.48 by 1.30 m. The bar is to the north, the booths to the south. Start at the west end facing the rack.

Run `python tools/setup.py --tavern path/to/Classic.blend` once to include the local study. Then run `python tools/build.py moes`. The build keeps the tavern scenery separate from the room shell and replaces the study's pool collection with a working table and a hanging scoreboard. Without the study the same table works in a plain room. Keep the study and its exports local.

Walk with the stick and lean in over a rail. The rail controls select a game and skill, switch the guide on and off, and rack the balls. The screen keeps score and explains whose turn it is. See [playing pool](../../docs/pool.md).
