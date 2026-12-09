# House Pictures & Posters (`media/pictures/`)

Springfield VR loads optional user-supplied wall paintings, family portraits, and bedroom posters dynamically at launch—**no Blender or APK rebuild required**.

## Option 1: One-Click Auto-Populate from Your Game Copy
Double-click **`Populate media.pyw`** (or run `python tools/media.py pictures "<your PS3 game folder or ZIP>"`) to automatically extract, crop, and orient all 22 house portraits and posters straight to your Quest 3 (over USB) or local PC VR folder (`--pc`).

## Option 2: Drop In High-Res Custom PNG / JPG / WebP Art
Drop any upright `.png`, `.jpg`, `.jpeg`, or `.webp` image named after a slot below into:
- **Quest 3:** `/sdcard/Android/data/org.springfieldvr.app/files/pictures/`
- **PC VR (portable):** `./media/pictures/` beside the executable (or `%APPDATA%\Godot\app_userdata\Springfield VR\pictures\`)

| Slot filename | Room | Frame / Poster |
|---|---|---|
| `tv_room_sailboat.png` | TV room | Framed sailboat painting over the couch |
| `tv_room_homer.png` | TV room | Upper oval portrait on west wall |
| `tv_room_marge.png` | TV room | Lower oval portrait on west wall |
| `living_room_marge.png` | Living room | Left framed photo on fireplace mantel |
| `living_room_aunts.png` | Living room | Center wide framed photo on fireplace mantel |
| `living_room_lisa.png` | Living room | Right framed photo on fireplace mantel |
| `living_room_grandpa.png` | Living room | North framed photo on top of the piano |
| `living_room_maggie.png` | Living room | South framed photo on top of the piano |
| `upstairs_hall_family.png` | Upstairs hall | Large family portrait on east wall |
| `upstairs_hall_landscape.png` | Upstairs hall | Landscape painting on south wall |
| `upstairs_hall_sailboat.png` | Upstairs hall | Sailboat painting on north wall |
| `upstairs_hall_maggie.png` | Upstairs hall | Baby portrait on north wall |
| `upstairs_hall_marge.png` | Upstairs hall | Left framed photo on hall side table |
| `upstairs_hall_piano.png` | Upstairs hall | Center framed photo on hall side table |
| `upstairs_hall_lisa.png` | Upstairs hall | Right framed photo on hall side table |
| `barts_room_krusty_poster.png` | Bart's room | Main wall poster on west wall |
| `barts_room_rocket_poster.png` | Bart's room | Rocket poster on west wall |
| `barts_room_rad_poster.png` | Bart's room | Custom comic/hero poster on east wall |
| `barts_room_krusty_photo.png` | Bart's room | Framed photo on Bart's nightstand |
| `barts_room_krusty_clock.png` | Bart's room | Round face graphic on Bart's bookshelf toy |
| `lisas_room_pony.png` | Lisa's room | Framed picture above Lisa's desk |
| `lisas_room_jazz.png` | Lisa's room | Framed jazz musician portrait |
| `lisas_room_jazz_fest.png` | Lisa's room | Jazz festival poster |
