# Room sheet: Kwik-E-Mart (convenience shop)

**Status:** built (entrance vestibule, checkout counter, frozen-drink and coffee bar, gondola aisles, east beverage coolers, visible back stockroom door)

## References

- Classic seasons 3 to 8 convenience-store interiors: Season 5, "Homer and Apu" (the front entrance sightline past low gondola aisles toward the rear stockroom door, checkout counter on the left, frozen-drink counter and wall of cold drink coolers); Season 4, "Marge in Chains" (tiered aisle shelving, impulse counter displays and glass-front cooler doors).
- Entirely original cartoon convenience-store architecture and non-trademarked fixtures built from procedural spec boxes, cupboards and clean-room CC0 models (`models/models.json`). No game assets, logos or show images are used.

## Size and shell

- **Room:** 14.0 m west to east by 11.0 m south to north (`size: [14, 11]`). One whole ground-floor shop footprint with a full-height collidable rear stockroom partition (`y: 9.24..9.36`, `"wall": true`) keeping the unbuilt back room (`y: 9.36..11.00`) closed.
- **Ceiling:** 3.5 m (`wall_thickness: 0.06`).
- **Walls, floor, skirting:** warm cream-adobe plaster (`#F2E5C8`) encircled by a three-stripe emerald, tangerine and crimson convenience-store valance (`#2A8F56`, `#E87428`, `#D93B30`), dark olive-slate cove skirting (`#5A6B5C`), and 0.45 m chequered cream and pistachio vinyl floor tiles (`#EFE8D4` and `#CCE0C5`).
- **Openings:**
  - `street`: south wall, `from: 6.0`, `width: 2.0`, `height: 2.3`, `"type": "square"`, `"open": true`, centered in the 14.0 m south wall with no door leaf and an unobstructed entrance vestibule.
  - All other outer walls (`north`, `east`, `west`) remain solid so the town exterior renderer can place external facade windows.
- **Where it sits in town:** `offset: [93, -4, -0.34]`, opening directly onto the south sidewalk and street.

## Layout

From the `street` threshold (`x: 6.0..8.0, y: 0.0`), the entire shop reads in one glance:

- **Main aisle and visible back door (`x: 5.85..8.15`):** A 2.30 m-wide central aisle runs straight north from the entrance to the industrial sage-steel `back stockroom door` (`x: 6.52..7.48, y: 9.205..9.24, z: 0.00..2.16`), complete with dark steel jambs, brushed-metal kickplate, upper vision window, brass push-plate knob and red-and-cream exit header box (`z: 2.32..2.54`). Two stocked steel-and-pine bulk racks (`storage_shelves`) flank the back door along `y = 8.99`.
- **Checkout counter and clerk booth (`x: 1.20..4.20, y: 1.40..4.00`):** To the left of the entrance stands the L-shaped checkout counter (`z = 0.92 m`) with a deep-green Formica top, front impulse candy ledges, retro cash register with price flag, clerk stool, working under-counter drawer and cabinet (`checkout cupboard`), wall stock shelves, corner CCTV monitor, and grabbable counter purchases (`counter soda can`, `counter snack box`, `counter berry pie`, `counter coffee mug`).
- **Frozen drink and hot coffee station (`x: 0.00..0.78, y: 4.85..8.45`):** North of the checkout along the west wall sits a stainless service counter (`z = 0.90 m`) over a three-door supply cupboard, topped by an original twin-hopper cherry-and-lime frozen drink dispenser and a hot coffee bar with grabbable mugs, sugar pot and tray.
- **Gondola shopping aisles (`y: 2.50..7.50`):** Two parallel double-sided steel gondola aisles (`x: 5.05..5.85` and `x: 8.15..8.95`) are kept to 1.40 m high (below adult eye level) so sightlines stay open across the whole shop. Each aisle carries red shelf-edge price channels and multi-colour merchandise, accompanied by a low promotional crate island (`x: 10.55..11.45, y: 4.25..5.75`) in the wide east aisle.
- **East wall beverage coolers (`x: 13.12..14.00, y: 1.50..8.80`):** Divided into an open-front multi-deck chilled beverage and dairy case (`y: 1.50..4.90`) with ice-blue liner and grabbable cold soda cans and bottle crate visible from the entrance, and a three-door glass-front freezer bank (`y: 5.10..8.80`) with cel-sheen glass doors and vertical chrome handles.

## Props

| Prop | Real size | Tag | From |
|---|---|---|---|
| `counter soda can` | 0.066 × 0.066 × 0.122 m | grabbable (metal) | `models/soda_can.glb` (CC0) on the checkout counter at `[3.70, 2.35, 0.921]` |
| `counter snack box` | 0.24 × 0.16 × 0.20 m | grabbable (paper) | built from sizes on the checkout counter at `[3.68, 2.72, 0.921]` |
| `counter berry pie` | 0.29 × 0.29 × 0.08 m | grabbable (ceramic) | `models/berry_pie.glb` (CC0) on the bakery counter wing at `[2.20, 1.72, 0.921]` |
| `counter coffee mug` | 0.11 × 0.09 × 0.105 m | grabbable (ceramic, vessel) | `models/mug.glb` (CC0) painted emerald green on the counter at `[2.85, 1.72, 0.921]` |
| `cash register` | 0.34 × 0.36 × 0.36 m | fixed | `models/wall_box.glb` (CC0) + keypad, drawer front and price flag on the checkout counter |
| `frozen drink machine` | 0.48 × 0.84 × 0.68 m | fixed | `models/wall_box.glb` (CC0) + cherry and lime drink domes, spouts and drip tray |
| `checkout cupboard` | 0.63 × 1.75 × 0.88 m | opens (1 drawer, 2 doors) | built-in `cupboards` on the clerk side with `register coupon stack` inside |
| `beverage cupboard` | 0.72 × 3.50 × 0.86 m | opens (3 doors, 1 shelf) | built-in `cupboards` under the west frozen-drink and coffee counter |
| `cooler soda can 1..3` & `cooler bottle crate` | 0.122 m / 0.44 m | grabbable | `models/soda_can.glb` and `models/bottle_crate.glb` (CC0) on the open chilled cooler shelves |
| `aisle soap jug`, `aisle soda can`, `aisle lighter fluid`, `aisle paint tin` | 0.12–0.30 m | grabbable | clean-room CC0 shelf products across both gondola aisles |
| `back rack west` / `back rack east` | 1.92 × 0.46 × 1.84 m | fixed | `models/storage_shelves.glb` (CC0) flanking the back door with totes and bottle crates |
| `shop ceiling lamp 1..6`, `shop light switch` | 0.42 m / 0.115 m | fixed / moves | `models/ceiling_dome.glb` and `models/light_switch.glb` (CC0), behaviours `lamp` and `light_switch` |

## Interactive

- **Checkout counter items:** Step up to the front-west checkout counter (`z = 0.92 m`) and grab the `counter soda can` (`[3.70, 2.35, 0.921]`), `counter snack box`, `counter berry pie`, or `counter coffee mug`. Walk behind the counter to pull open the clerk's sliding drawer (holding `register coupon stack`) and under-counter cabinet doors, or move the `clerk stool`.
- **Aisles, coffee bar and open beverage cooler:** Pick up cold `cooler soda can`s or the `cooler bottle crate` straight off the open-front east beverage cooler shelves, grab takeaway ceramic mugs or the sugar pot from the west coffee bar, and pull detergent jugs, tins and cans from the central gondola shelves.
- **Shop lighting:** Tap the `shop light switch` just inside the south entrance (`x = 5.65, z = 1.20 m`) to toggle the six overhead ceiling domes across the sales floor.

## Easter eggs

None yet.

## Checks

- Ceiling between 3.45 and 3.55 m.
- Key sizes and surface heights: checkout counter top 0.90 to 0.94 m, beverage bar counter top 0.88 to 0.92 m, gondola aisles 1.36 to 1.44 m high (below eye level), back stockroom door 0.92 to 1.00 m wide by 2.12 to 2.20 m high, counter soda can 0.11 to 0.135 m tall.
- Six comparison cameras:
  1. `1-entrance-to-back-door`: from just inside `street` looking north between the aisles to the back stockroom door, with counter left and coolers right.
  2. `2-checkout-counter-and-items`: customer view of the checkout counter, cash register and grabbable soda can, snack box and berry pie.
  3. `3-east-beverage-coolers`: angled view across the east aisle showing both the open-front chilled drink case and three-door glass freezer bank.
  4. `4-frozen-drink-and-coffee-bar`: view along the west service counter framing the twin-hopper frozen drink dispenser and hot coffee station.
  5. `5-back-door-to-entrance`: from in front of the rear stockroom door looking south down the main aisle toward the `street` opening.
  6. `6-clerk-view-across-shop`: from behind the checkout register looking east across the low gondola tops to the beverage coolers.

## Headset walkthrough

- Enter from `street` (`x: 6..8, y: 0`) and check that the checkout counter, low gondola aisles, east coolers and rear stockroom door all read immediately without obstruction.
- Walk every aisle loop around both gondolas, the east promotional island and behind the clerk's counter.
- Grab the `counter soda can` and `counter snack box` from the checkout counter, pull open the clerk's drawer to take `register coupon stack`, grab a cold `cooler soda can` from the east cooler and a mug from the coffee bar, toggle `shop light switch`, and trigger Tidy the house to verify all items return to rest.

## Open questions

- The rear stockroom (`y: 9.36..11.00`) and roof access remain sealed behind the `y = 9.24..9.36` partition until the back-room milestone on the roadmap is built.
