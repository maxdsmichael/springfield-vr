# Playing pool at Moe’s

Open **Play Pool VR.pyw** from the project folder with your PC headset connected. You start at the short rail with 8-ball ready. Use the usual sticks to move and turn. Walk around the table to line up each shot. Lean over the rail when you need to reach the white.

## Your first shot

1. Face the rack. Put either controller just above the felt, about a handspan behind the white. Hold grip or trigger to plant that hand as the bridge. The cue appears.
2. Hold grip or trigger on your other controller at least 15 cm behind the bridge. Move this back hand sideways to aim. The white stays still while you line up.
3. Pull the back hand straight back at least 4 cm. This locks the line. Stroke forward a little past where you first took hold. Speed sets the power. Release both controls before your next shot.

Let go of your bridge hand to cancel. With **ball in hand**, grip the white, slide it to clear cloth and release. The ball stays at its last legal spot if you try to place it on another ball or in a pocket. You can also play it where it lies.

## At either end of the table

Push the buttons with one finger. Read the board above the table for the result.

| Button | What it does |
| --- | --- |
| GAME | Cycle through games. The board previews your choice. |
| RACK | Start the selected game. Press again to confirm if a game is underway. |
| SKILL | Choose Rookie, Regular or Shark for the 8-ball opponent. |
| GUIDE | Show or hide a line to the first contact and a ring where the white will meet the ball. |
| SPIN | Choose centre, follow, draw, left or right for the next stroke. The cue resets to centre after the shot. |
| RETRY | In practice, put all balls back where they were before your last shot. |

## The games

**8-ball.** The first ball pocketed on a legal shot sets stripes and solids, including on the break. If both go in, the first one down decides. Keep shooting while you pocket your own balls. Hitting the wrong ball first, scratching, missing all balls or failing to reach a cushion after contact on a dry shot gives the other player ball in hand anywhere. The counts overhead show balls left.

Clear your group, then tap a gold pocket rim to call the 8. Your pick lights up green. You can change it until you start aiming. Call again after a miss. Sinking the 8 early, including on the break or with your last group ball, loses the game. So does sinking it in the wrong pocket or with a foul. The opponent plays by the same rules.

**Bowlliards.** Each of the ten frames starts with a free break. Balls made on the break come back, and you start with ball in hand. Make any ball in any pocket until you miss or foul. Clear all ten in one visit for a strike or two visits for a spare. You get ball in hand for the second visit. A strike counts the next two visits as bonuses and a spare counts the next one. A plus sign means the score still has bonuses or an unfinished frame pending. Frame ten includes the extra visits. The top score is 300.

**14.1 straight pool.** This solo high-run game counts every legal ball, in any pocket. With one ball left, fourteen go back in the triangle. The last ball and white stay where they stopped unless they obstruct the rack. A miss or foul ends the run. The best run stays on the board for this session.

**9-ball ghost.** Race to five racks. Take ball in hand after each break. The 9 comes back if made on the break. Hit the lowest number first. Making the 9 on a legal combination wins the rack. A miss or foul after the break gives the rack to the ghost.

**Free practice.** Grip any ball to set up a shot. Try it with different speeds or spin using RETRY.

All five games use the same simulation on the cloth. It supports sliding, rolling, cushion rebounds and spin. Jump shots and massés are outside this version.

## Building and checking

Run `python tools/build.py moes` to build the destination. The [room sheet](../rooms/moes/sheet.md) covers the optional local tavern scene. The normal house launch still starts at home. A direct Godot launch takes `-- --moes`. A dedicated test export with the custom feature `moes` opens at the table. On a normal Quest build, a file named `moes` beside that app’s media folders selects the bar.

Run `python -m unittest discover tools` for rules, physics and scoring. Run `python tools/test_godot.py --room moes` to exercise both hands, the rail buttons, ball placement and a called 8 in the built room. The [Quest tour](quest-testing.md) includes a pool sequence when started in the bar.
