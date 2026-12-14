# itch.io page for Paddle Polygon

Everything to fill in on itch.io's "Create a new project" page, in the order it
asks. Images and upload files are made by `tools/itch/package.ps1` and the
screenshot step; they end up in `build/itch/`.

## Basics

- **Title:** Paddle Polygon
- **Project URL:** paddle-polygon
- **Short description or tagline:** Online Pong for 2 to 10 players on a court that shrinks with every knockout.
- **Classification:** Games
- **Kind of project:** HTML (you also upload Windows and Android files below)
- **Release status:** Released
- **Pricing:** No payments (or "$0 or donate" if you'd like tips)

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

Paste this into the description box:

---

**Pong, but everyone gets a side.**

Up to ten players share one court. With five players it's a pentagon, with ten
a decagon: every player guards one wall. Miss the ball and you're out. Your
wall vanishes and the court folds into the next smaller shape, until the last
two face off on a single line in a 1D finale where timing beats aim.

**Play with anyone:** press play and you're put in a public match. It starts by
itself once two people are in.

**Play with friends:** make a room, send the link (or the six-letter code), and
press start when everyone's in. Rooms are private unless you open them up.

- 2 to 10 players, online, free
- Browser, Windows and Android all play together
- Every player has their own colour, so you can always find your paddle
- Made for short rounds: a match takes a few minutes

**Controls**

| | Keyboard | Controller | Phone |
|---|---|---|---|
| Move | ← → or A D | Left stick or D-pad | Slide a thumb sideways, or hold left or right |
| Swing (line finale) | Space, ↑ or W | A | Tap |
| Back | Esc | B | Arrow in the top-left corner |
| Mute | M | | |

The game server is free hosting that sleeps when nobody's playing. If the first
connection takes up to a minute, it's waking up; after that it's quick.

Made with Godot. Source code: https://github.com/Gr33nOps/paddle-polygon

---

## Details

- **Genre:** Action
- **Tags:** pong, multiplayer, online, arcade, party-game, battle-royale, minimalist, low-poly (leave off "local multiplayer": every player needs their own device)
- **AI generation disclosure:** answer this one yourself; itch.io asks whether
  the project used generative AI.
- **Accessibility:** leave blank. Controls can't be remapped yet, and
  colour-blind friendly would need checking first (names are shown by each
  wall, which helps).
- **Inputs:** Keyboard, Gamepad (any), Touchscreen
- **Multiplayer:** Server-based networked multiplayer. Player count 2 to 10.
- **Languages:** English
- **Links:** GitHub repository (above)

## Images

- **Cover image:** `cover.png` (630 × 500)
- **Screenshots, in this order:** `match.png`, `room.png`, `line.png`,
  `phone_match.png`, `title.png`, `over.png`
- **Theme:** background `#17143D`, text and links `#FFFFFF`, buttons `#453DA3`
