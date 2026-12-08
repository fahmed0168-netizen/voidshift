# VOIDSHIFT

A co-op horror scrap-collection game. You and your crew land on dead moons, haul
scrap out of abandoned facilities to meet a quota, and try to leave before
whatever is inside finds you.

Built with **Godot 3.5.3** (GLES2 renderer) so it runs on old hardware. The
whole thing is generated in code: no imported art, no third-party assets.

## Current build: v1.12.0 - crewmates at human proportions

Playable solo end to end: land, loot, sell, meet quota, die, or get fired.

- **The ship** - a safe room with a computer terminal, a scrap bay, a battery
  charger and a live crew monitor.
- **Three moons** - each with its own sky, fog and facility layout parameters.
- **Procedural facility** - rooms, corridors, doors, a security vault with a
  console, a locked door, a basement level, an airlock and a fire exit. Every
  layout is validated for reachability before the run starts.
- **Scrap** - 12 types with their own value and weight; heavy items need both
  hands.
- **Quota economy** - three-day cycles, a gear shop, and a firing screen if you
  come back short.
- **Four monsters**, each with its own brain:
  - **Stalker** - patrols, investigates noise, chases, loses you, attacks.
  - **Crawler** - low and fast, half-blind, hunts the noise you make.
  - **Watcher** - a sentry. Does not wander; holds a long narrow line of sight
    and walks back to its post when it loses you.
  - **Lurker** - sits in the dark until you are within reach, then does not stop.
  - **Mimic** - a crate of scrap on the floor that is not scrap. It does not
    patrol or hunt: it waits until someone walks close enough to pick it up,
    then the crate is gone and it is standing where the crate was.
  - **Brute** - slow on patrol, and a straight line of violence once it has
    seen you: 58 damage a hit, long reach, footsteps you hear two rooms away.
  Moons carry different rosters: Kestrel-9 has a Stalker, Vantor-3 adds
  Crawlers and a Mimic, Ashgrave runs all six.
- **Facility ambience** - creaks, drips, machinery, distant growls and slamming
  doors placed around you. The loud ones are noises the monsters hear, so a
  clank in the next room can pull something off your trail or toward you.
- **Failing lights** - every facility lamp flickers on its own cycle.
- **Equipment** - flashlight with a battery that drains, plus shop gear:
  - **Spare battery** and **focus lens** for the flashlight, **med kit**.
  - **Walkie-talkie** - crew voices reach you at full volume anywhere.
  - **Protective gear** - cuts monster damage by 35%, but you move 8% slower.
  - **Shovel** - left click stuns a monster in front for 2.5 s. Costs stamina
    and makes a noise the rest of the facility hears.
  - **Stun device** - left click drops every monster within 6 m for 4 s. Two
    charges, refilled at the ship.
  - **Lockpicker** - hold E on a locked door for 2.5 s to pick it open.
  - **Radar** - a live readout of the nearest monster within 30 m and which way
    it is.
- **Menus and settings** - main menu, pause menu, settings that persist to
  `user://settings.cfg` (resolution, fullscreen, vsync, shadows, fog distance,
  FOV, mouse sensitivity, volumes, head bob).

- **Co-op** - one host and up to three salvagers over ENet. A crew on the same
  network shows up in the join list by UDP broadcast; a crew across the
  internet joins by direct IP and port. The host asks the router for a UPnP
  port mapping and, when that fails, shows its public IP and port so the port
  can be forwarded by hand. There is no relay service: the host is the server.
  Crew positions are sent 20 times a second; a dead salvager's camera follows
  a crewmate who is still breathing. The host's run seed is handed to every
  joining crew member so everyone lands on the same facility.
- **Shared loot** - every machine builds the same facility from the host's
  run seed, and when one salvager takes an item the whole crew loses it.
- **Proximity voice** - hold **V** to talk. The microphone is captured on its
  own bus, chopped into 100 ms frames and sent unreliably to the crew (the host
  relays). Playback volume follows the distance between you and the speaker:
  full volume within 1.5 m, fading to silence at 22 m. The HUD shows whether the
  mic is live, whether anyone is in range, and the level of the loudest crewmate
  frame heard.
- **Shared ship hold** - the host owns the hold. A salvager who stows scrap on
  their own machine asks the host, the host records it and every crew member's
  terminal shows the same hold, the same weight and the same value. Selling is
  the host's call and the credits sync to the crew.

## Performance

The facility is built in chunks of 6x6 cells instead of one merged mesh per
level, and a culler drops every chunk that is outside the camera frustum or
further away than the fog. Monsters drop their detail meshes (eyes) past 12 m,
and their think ticks are staggered so a room full of them does not think on the
same frame.

Measured on one pinned scene (Ashgrave, 3 monsters, inside the facility,
1280x720, software GL) with the probe in `tests/PerfProbe.gd`:

| build | frame p50 | draw calls | vertices/frame |
| --- | --- | --- | --- |
| one merged mesh per level | 254.7 ms | 116 | 390,276 |
| 6-cell chunks, culler off | 143.2 ms | 264 | 82,332 |
| 6-cell chunks, culler on | 143.8 ms | 205 | 67,464 |
| 9-cell chunks, culler on | 171.7 ms | 155 | 73,836 |
| 10-cell chunks, culler on | 195.2 ms | 171 | 104,904 |

Against the old build: -83% vertices a frame and -44% frame time, with 77% more
draw calls (116 -> 205), because one big mesh became many small ones.

Chunk size was measured as a way to buy the draw calls back, and it does not
work: bigger chunks cut draw calls (205 -> 155 at 9 cells) but cost frame time
and vertices, because each surviving chunk is bigger. 6-cell chunks win on the
two metrics that matter here, so that is what ships. The draw-call regression is
real and is left visible rather than traded away for a worse frame.

The culler (`scripts/world/Culler.gd`) samples each chunk's bounds on a 3x3x3
grid and keeps the chunk when any sample projects on screen in front of the
camera. With it on, the same frame renders pixel-identical to the culler-off
frame (0 differing pixels), so it is not dropping anything you can see.

**These are software-renderer numbers from a container, not a prediction for a
real GPU.** Frame time on llvmpipe is dominated by rasterisation, so the honest
reading is the shape of the change (far fewer vertices, same draw calls), not the
absolute milliseconds. Nothing here has run on real Windows hardware.

The AI budget with 3 monsters measures 0.5-0.9 ms of physics a frame; the
staggered think ticks make no measurable difference at that scale and are kept
only as a worst-case guard.

## Download

Grab `voidshift-v1.12.0-windows.zip` from the
[releases page](https://github.com/fahmed0168-netizen/voidshift/releases).

Unzip it and run `voidshift.exe`. Keep `voidshift.pck` in the same folder as the
exe; that file holds the game data.

**Requirements:** 64-bit Windows, a GPU with OpenGL 3.3 support (the renderer is
GLES2, tuned for cards like a GeForce GT 210). No installer, no runtime to
install.

## Controls

| Action | Key |
| --- | --- |
| Move | W A S D |
| Sprint | Shift |
| Crouch | Ctrl |
| Jump | Space |
| Interact / pick up | E |
| Drop held item | Q |
| Talk (hold) | V |
| Swing / stun | Left click |
| Flashlight | F |
| Scan | Tab |
| Pause / settings | Esc |

## Build from source

1. Install Godot **3.5.3** (standard build) and its export templates.
2. Open `project.godot`, or run headless:

```
godot --path . --export-pack "Windows Desktop" build/voidshift.pck
```

The pack goes next to the Windows export template (`windows_64_release.exe`
renamed to `voidshift.exe`). The two files together are the build.

## Tests

`tests/TestRunner.tscn` runs 57 checks over generation, pathing, economy, AI and
player physics:

```
godot --no-window --path . res://tests/TestRunner.tscn
```

`tests/CaptureShots.tscn` renders the screenshots used in release notes.

## Assets and licences

Everything is original: audio is synthesized by `tools/gen_audio.py`, textures
are generated from noise at load time, geometry is built from primitives in
code, and the two fonts are under the SIL Open Font License. Per-file details
are in [LICENSE-ASSETS.md](LICENSE-ASSETS.md).

## Roadmap

- Proximity voice chat, the remaining equipment, the Mimic and the Brute, and
  a measured performance pass.

## Crewmates

Other players are drawn as a human-proportioned salvager built from the same box
geometry as the rest of the game: 1.80 m tall, head about an eighth of the height,
dark work overalls, a chest rig with shoulder straps, an air scrubber backpack,
boots, gloves, a faceplate and a hard hat with a brim and a head lamp. No
downloaded model, so nothing here depends on a third-party licence.

- Walking swings the hips and folds the knees on the back half of the stride,
  with the arms counter-swinging and a small body bob.
- Crouching drops the hips by the amount the bent legs actually shorten (worked
  out from the thigh and calf lengths), leans the torso, and keeps the boots flat
  on the ground through an ankle pivot.
- Carrying anything reaches the arms forward and puts a scrap box in the right
  glove.
- The head lamp lights whatever the crewmate is facing.

The crouch flag and the carried item's name travel in the net state next to the
position and yaw, so what you see on another machine is what they are doing.
