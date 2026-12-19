# itch.io page for Paddle Polygon

What the live page holds: https://z41n0.itch.io/paddle-polygon (the old /pong
address forwards there). Change this file when you change the page. The upload
files come from `tools/itch/package.ps1`; everything ends up in `build/itch/`,
with the layered Photoshop files in `build/itch/psd/`.

## Basics

- **Title:** Paddle Polygon
- **Project URL:** paddle-polygon
- **Short description or tagline:** Online Pong for 2 to 10 players on a court that shrinks with every knockout.
- **Classification:** Games
- **Kind of project:** HTML (Windows and Android files are uploaded too)
- **Release status:** Released
- **Pricing:** $0 or donate

## Uploads

| File | Tick |
|---|---|
| `paddle-polygon-web-<version>.zip` | "This file will be played in the browser" |
| `paddle-polygon-windows-<version>.zip` | Windows |
| `paddle-polygon-android-<version>.apk` | Android |

## Embed options (for the web file)

- **Viewport dimensions:** 960 × 540
- **Mobile friendly:** ticked. Orientation: Default (the game works both ways)
- **Automatically start on page load:** off ("Click to launch" saves phones from
  loading 40 MB before people decide to play)
- **Fullscreen button:** ticked
- **Enable scrollbars:** off
- **SharedArrayBuffer support:** off (not needed: the web build is single-threaded)

## Description

---

## Pong, but everyone gets a side.

Ten players stand on a ten-sided court, each guarding one wall. Let the ball
past you once and you're out. Your side folds away, the court shrinks to the
next shape, and everyone left keeps playing.

When only two players remain, the court flattens into a line. There's nothing to
steer any more: you swing when the ball reaches you, and the later you dare to
swing, the faster it flies back.

## How to play together

- **Play with anyone:** press play and you join the next open room. The match
  starts by itself 10 seconds after a second player arrives.
- **Play with friends:** press friends, create a room and send the invite link
  or the room code. Up to 10 can join, and players in the browser, on Windows
  and on Android all share the same rooms.

Every player needs their own device. A match lasts a minute or two, so there's
always time for another one.

## Controls

| | Keyboard | Controller | Phone |
|---|---|---|---|
| **Move** | Left / Right or A / D | Left stick or D-pad | Slide a thumb, or hold the left or right half |
| **Swing on the line** | Space, Up or W | A | Tap |
| **Back** | Esc | B | Arrow in the top corner |
| **Mute** | M | | In settings |

## Good to know

- The game is online only and there are no bots, so bring at least one friend if
  nobody is around.
- The server sleeps when nobody is playing. If connecting takes up to a minute,
  it's waking up, and after that it's quick.

Found a bug or have an idea? Leave a comment below. The source code is on
[GitHub](https://github.com/Gr33nOps/paddle-polygon).

---

## Details

- **Genre:** Action
- **Tags:** 2d, arcade, casual, godot, pong, multiplayer, online-multiplayer, battle-royale, party-game, minimalist (leave off "local multiplayer": every player needs their own device)
- **AI generation disclosure:** answer this one yourself; itch.io asks whether
  the project used generative AI.
- **Accessibility:** leave blank. Controls can't be remapped yet, and
  colour-blind friendly would need checking first (names are shown by each
  wall, which helps).
- **Inputs:** Keyboard, Gamepad (any), Touchscreen
- **Multiplayer:** Server-based networked multiplayer. Player count 2 to 10.
- **Average session:** A few minutes
- **Languages:** English
- **Links:** GitHub repository (above)

## Images

- **Cover image:** `cover.png` (630 × 500)
- **Screenshots, in this order:** `gameplay.gif`, `shot1.png` to `shot5.png`

## Theme

- **BG and BG 2:** `#1c194d`. **Text and headers:** `#ffffff`.
  **Link:** `#26c7fa`. **Buttons:** `#ff4d6d`
- **Screenshots:** Sidebar
- **Banner:** `banner.png` (1920 × 380), centred: just the name and the tagline. **Background:** none, kept plain
- **Embed BG:** `embed.png` (960 × 540; itch.io shows it at its real size)
