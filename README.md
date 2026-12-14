<div align="center">

<img src="assets/art/icon.svg" alt="The Paddle Polygon icon: a white hexagon court with a coral paddle and a white ball on indigo" width="128">

# Paddle Polygon

**Online Pong for 2 to 10 friends: one paddle per side, a court that shrinks as players are knocked out, and a one-dimensional finale.**

[![Play in browser](https://img.shields.io/badge/PLAY_IN_BROWSER-111111?style=for-the-badge)](https://gr33nops.github.io/paddle-polygon/)
[![Latest release](https://img.shields.io/github/v/release/Gr33nOps/paddle-polygon?style=for-the-badge&color=111111)](https://github.com/Gr33nOps/paddle-polygon/releases/latest)
[![Godot 4.7](https://img.shields.io/badge/GODOT-4.7-111111?style=for-the-badge)](https://godotengine.org/)

[Play now](https://gr33nops.github.io/paddle-polygon/) · [Download](https://github.com/Gr33nOps/paddle-polygon/releases/latest) · [Report a problem](https://github.com/Gr33nOps/paddle-polygon/issues)

</div>

## The game

Everyone in the room defends one side of a regular polygon: three friends play on a triangle, ten on a decagon. The court is a flat, low-poly polygon on a quiet indigo background, with a white outline, and every player has their own colour: their paddle and their name. Let the ball past your side once and you are out: your side folds away, the court shrinks to the next shape down, and you watch the rest of the match.

When only two players are left, the court collapses into a single line for a **1D Pong** finale: left to right on computers, top to bottom on phones. The ball runs back and forth along it, and you swing (Space, or a tap on a phone) while it is inside your coloured hit zone. The later you hit, the faster it flies back; swing too early and you are locked out for a moment. Whoever misses first loses, and the last player standing wins.

Your own side is always drawn at the bottom of the screen, and every side shows its player's name. A live match can't be paused.

Everything is in one polygon style: the menus are round octagon buttons with icons and almost no text, the lettering is the game's own polygon font, the background drifts slowly with a light sweeping across it, and big screen changes shatter into triangles.

## Play

The first screen has three buttons: settings (gear) on the left, the big play button in the middle, and friends on the right. The first time, you're asked for your name (you can change it in settings).

**Play with anyone:** press **play**. You're put in a public room with other people who pressed play (the fullest one that hasn't started), or a new one is opened for you. Once two people are in, a countdown starts the match by itself after 10 seconds; anyone who joins late still gets a few seconds, and a full room of ten starts in 3.

**Play with friends:**

1. Press **friends**, then **create** (+). The room code is shown big, with everyone in the room under it. A friends' room is private: only people with the code can join.
2. Press **invite** (share) to send a link with the code in it. On a phone this opens the phone's share menu (WhatsApp, messages and so on); on a computer it copies the link.
3. Friends open the link, or press **friends** and type the code. The court grows one side for each person who joins, up to ten.
4. When everyone is in, the host presses **start** (the big play button). After the match: **again** goes back to the room for another round, **home** leaves.

The host can switch a room between private (padlock) and public (globe) with the button on the left. A public room takes people pressing play and counts down by itself; the host can still start it sooner.

If someone leaves during a match they are knocked out and the rest play on. The hosted server may need a short wake-up after being idle.

## Controls

| Action | Keyboard | Controller |
|---|---|---|
| Move your paddle | ← / → or A / D | Left stick or D-pad |
| Swing (line finale) | Space, ↑ or W | A |
| Move in menus | ↑ / ↓ | D-pad up / down |
| Select | Space or Enter | A |
| Menu / back | Esc | Start / Back / B |
| Mute | M | — |

On a phone, tap the menu buttons; the small arrow in the top-left corner (or the phone's own back gesture) goes back or leaves a room. Menus stay clear of notches and shrink to fit when the phone is held sideways. During a match, slide a thumb sideways anywhere to steer (the further you slide, the faster; it turns instantly when you slide back), or hold a thumb still on the left or right half of the screen. Any tap swings in the line finale. A short vibration marks your swings, your hits and knockouts.
## How online stays smooth

The server runs every match. Each browser draws the ball one round trip ahead of the latest update, which is when its own paddle input reaches the server. It replays your own recent paddle movement when predicting returns, and corrections glide rather than jump. In the line finale, a swing is judged against where the ball was when you pressed, so a little network delay doesn't cost you the hit. Blocks work the same way: if your paddle was in the ball's path on your screen a moment ago, the server counts the hit even when its own copy of your paddle is a little behind. It only accepts positions your paddle could really have reached, so this can't be used to cheat.

The server runs the simulation 120 times a second and sends a snapshot 40 times a second (about 170 bytes each). Small packets are sent at once instead of being batched, and the server doesn't nap between frames the way headless Godot normally does, so nothing waits longer than it has to.

## Download

The [latest release](https://github.com/Gr33nOps/paddle-polygon/releases/latest) includes:

- Windows x64 archive
- Browser-ready Web archive for hosts such as itch.io (see [itch.io](#itchio) below)
- SHA-256 checksums for every download

Windows builds are currently unsigned, so SmartScreen may show an unknown-publisher warning.

## Run from source

Requires Godot 4.7.1.

1. Clone the repository.
2. Open the directory containing `project.godot` in Godot.
3. Press **F5**.

The game connects to the hosted server. To play against your own server instead, start it (`godot --headless --path server --scene server_main.tscn`, port 9080) and set `PONG_SERVER_URL=ws://127.0.0.1:9080` before launching the game. Open two or more copies of the game to fill a room.

Run the deterministic client checks:

```bash
godot --headless --path . --script tests/arena_smoke.gd
godot --headless --path server --script res://arena_room_smoke.gd
```

The online check needs a local server running on port 9081 (`PORT=9081 godot --headless --path server --scene server_main.tscn`):

```bash
godot --headless --path . --script tests/arena_online_smoke.gd
```

## 3D assets

Every model is made by one Blender script, so the art can be changed and rebuilt in one go. Each face has its own flat colour (no textures); parts that take a player's colour are stored in light greys and tinted in Godot. Everything is unlit (colours are baked into the faces), so it looks the same on phones, the web and desktop. With Blender 4.2 or newer:

```bash
blender --background --factory-startup --python tools/blender/make_assets.py
```

It writes `assets/models/*.glb` and saves `tools/blender/paddle_polygon.blend` for hand tweaks. Player colours live in `scripts/palette.gd`.

The icon is a flat 2D drawing of the court, made by a small script. It writes the SVGs; Godot then renders the Android launcher icons. The picture shown when a link to the game is shared, `assets/art/card.png`, is the game name in its own font, drawn by `tools/make_card.py` (needs Pillow):

```bash
python tools/make_icon.py
godot --headless --path . --script res://tools/make_android_icons.gd
python tools/make_card.py
```

## Sounds

Every sound is made in [LMMS](https://lmms.io) with its built-in synths, so it stays clean and glassy, like the polygons: crystal taps for hits, soft blips in the menus, a falling run when someone is knocked out and a climb up the scale when someone wins. Everything is tuned to A major pentatonic, so overlapping sounds never clash. The LMMS projects are in `tools/lmms/projects/` and open in LMMS for hand tweaking. To rebuild them all (LMMS 1.2 and ffmpeg needed; set `LMMS` to lmms.exe if it isn't in the default place):

```bash
python tools/lmms/make_sounds.py
```

## Font

The polygon font (`assets/fonts/PaddlePolygon.ttf`) is made by a small Python script with no dependencies: thick straight strokes with cut corners, capitals, numbers and common punctuation. Lower case shows as capitals, and anything else falls back to Inter. To change and rebuild it:

```bash
python tools/fonts/make_polygon_font.py
```

## Build

Export presets are committed for Windows, Web and Android. Builds go into `build/`, which git ignores:

```bash
godot --headless --path . --export-release "Windows Desktop" build/windows/paddle-polygon.exe
godot --headless --path . --export-release "Web" build/web/index.html
godot --headless --path . --export-debug "Android" build/android/paddle-polygon.apk
```

- **Windows** is a single `.exe` with the game packed inside.
- **Android** is an APK for 64- and 32-bit ARM phones, Android 7.0 and newer. It uses the Compatibility renderer (OpenGL ES) so it runs on as many phones as possible, and asks only for internet (online play) and vibration. Exporting needs the Android SDK, Java 17 and a debug keystore set in Godot's Editor Settings (Export > Android). A debug-signed APK installs on any phone that allows apps from outside the store. The launcher icons in `assets/art/android/` are made from the game icon by `tools/make_icon.py` and `tools/make_android_icons.gd`.

### Android release (Play Store)

Release builds are signed with your own release key, which never goes in the repo (git ignores key files):

```powershell
.\tools\android\new-release-key.ps1   # once: makes %USERPROFILE%\.android\paddle-polygon-release.keystore
.\tools\android\build-release.ps1     # each release: asks for the key's password
```

The build script makes `build/android/paddle-polygon-release.apk` (signed, to share directly) and `build/android/paddle-polygon.aab` (the App Bundle the Play Store asks for, from the "Android Play Store" preset). It passes the password to Godot only for that build, through Godot's `GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables. The first bundle build installs Godot's Android build template into `android/` and lets Gradle download its tools, so it needs internet and a few minutes. Before every Play Store upload, raise `version/code` in both Android presets. Back up the key file and keep its password safe: updates must be signed with the same key (with Play App Signing it is the upload key, which Google can reset).

### itch.io

`tools/itch/PAGE.md` has everything to fill in on the itch.io project page: the description, tags, embed settings and which screenshot goes where.

1. Export the three builds above (the Android release APK is used if it's there, otherwise the debug one).
2. Run `.\tools\itch\package.ps1`. It puts `paddle-polygon-web-<version>.zip`, `paddle-polygon-windows-<version>.zip` and `paddle-polygon-android-<version>.apk` in `build/itch/`.
3. Upload them on the project page, or with itch.io's `butler` tool: `.\tools\itch\package.ps1 -Push -Target yourname/paddle-polygon`.

On itch.io the game runs inside a frame that can't read invite links, so invites sent from there point to the GitHub Pages copy of the game, which opens straight into the room.

Every push to `main` validates the simulation, the scene, room flow, and a real online match (including a swing in the line finale) before deploying GitHub Pages. A `v*` tag builds and publishes the downloadable release artifacts.

## Project map

```text
assets/              3D models, art, sounds, the font and the UI theme
  models/            low-poly models exported from Blender (.glb)
scenes/arena.tscn    the game's only scene
scripts/
  arena.gd             game flow: menus, rooms, invites, input
  arena_simulation.gd  the rules: court, paddles, knockouts, shrinking, line finale
  court_view.gd        the 3D court, paddles, ball and names
  court_floor.gd       builds the court's floor for any polygon
  court_walls.gd       builds the coloured walls, cut to meet at the corners
  backdrop.gd          the moving indigo triangle background
  shards.gd            low-poly shards that burst out of hits
  palette.gd           every colour, including one per player
  menu_overlay.gd      the menus
  online_view.gd       hides network delay in online matches
  autoload/            always-loaded helpers: Network, Sound, Settings
  ui/                  octagon icon buttons, phone touch controls, the
                       triangle shatter between screens, and the fonts
server/              the online server (its own Godot project)
tests/               automated checks
tools/blender/       the Blender script that makes every model
tools/fonts/         the script that makes the polygon font
tools/lmms/          the LMMS projects for every sound, and the script that renders them
tools/make_icon.py   draws the icon
tools/make_card.py   draws the picture shown when a link is shared
web/web_shell.html   the web page around the game (loading screen)
```

`server/arena_simulation.gd` is a copy of `scripts/arena_simulation.gd`, so the server and the game play by exactly the same rules. If you change one, copy it over the other; the tests fail if they differ.

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).
