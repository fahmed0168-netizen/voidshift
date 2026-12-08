# Spec audit against the 13 sections

Source: the user's game brief of 8 December 2026, 19:26. Every line below is
checked against the code in this repo, not against memory. Marks:

- **done** - implemented and covered by the automated checks or by a captured frame
- **partial** - the mechanic exists but a named part of the bullet does not
- **missing** - nothing in the build does this

## 1. Core gameplay loop

| bullet | state | where |
| --- | --- | --- |
| start in the company ship | done | `scripts/world/ShipBuilder.gd`, `World.launch` |
| select a destination moon | done | `scripts/ui/TerminalUI.gd`, `scripts/world/MoonDefs.gd` |
| land on the moon | done | `World.launch`, `scripts/world/SurfaceBuilder.gd` |
| explore abandoned facilities | done | `scripts/world/FacilityGenerator.gd`, `FacilityBuilder.gd` |
| search for scrap | done | `scripts/items/ScrapItem.gd`, `ScrapDatabase.gd` |
| avoid creatures | done | `scripts/ai/*.gd` |
| carry scrap back to the ship | done | `Player.pick_up`, `ShipStorage` |
| meet the quota | done | `GameState.quota_met`, `advance_day` |
| return for another assignment | done | `scripts/ui/ReportUI.gd`, `SceneFlow` |
| failure terminates the crew | done | `GameState.advance_day`, `ReportUI.show_termination` |

## 2. Player mechanics

| bullet | state | note |
| --- | --- | --- |
| first-person camera, WASD, mouse | done | `Player.gd` |
| sprint with stamina | done | `_handle_move` |
| jump, crouch | done | `_handle_move` |
| head bob | done | `_handle_bob`, toggleable in settings |
| movement acceleration | done | `_handle_move` uses accel/decel |
| footsteps by surface | done | `surface_type` picks `step_<surface>_<n>` |
| interaction with E | done | `do_interact` |
| grab and drop objects | done | `pick_up` / `drop_held` |
| one-handed and two-handed items | done | `two_handed` on the scrap entry changes the hold offset |
| weight affects speed | done | `carried_weight`, `carry_weight` |
| flashlight with battery | done | `_handle_flashlight`, `recharge_battery` |
| health and damage | done | `take_damage`, `heal`, `_die` |

## 3. Multiplayer

| bullet | state | note |
| --- | --- | --- |
| 1-4 players | partial | the net layer takes any number of peers; nothing caps or tests 3-4 players |
| player synchronisation | done | `Net.gd` state messages, proven in a two-process run |
| proximity voice | done | `VoiceChat.gd`, distance falloff measured |
| player animations | done | `RemotePlayer.gd`, driven by the net state |
| shared scrap collection | done | `Net.announce_scrap_taken` |
| shared ship inventory | done | `Net.broadcast_ship_scrap` |
| death and spectator mode | done | `NetSync._follow_crewmate` |
| crew coordination | done | crew monitor, radar, voice |
| host-controlled sessions | done | `Net.host_game` |
| real multiplayer, not fake | done | two real processes over ENet; never a fake remote body |

## 4. Procedural facilities

| bullet | state | note |
| --- | --- | --- |
| random room layouts | done | `FacilityGenerator` |
| corridors and intersections | done | `_carve_corridor` |
| locked doors | done | `Door.gd` + lockpicker |
| security doors | done | `SecurityConsole.gd` |
| storage rooms, laboratories | done | `RoomType.STORAGE`, `RoomType.LAB` |
| underground areas | done | `_build_basement` |
| staircases | done | `Cell.STAIR`, stair builder |
| random loot locations | done | `_scatter_scrap` |
| random monster spawns | done | `World` spawn pass |
| emergency exits | done | `RoomType.EXIT`, `FacilityExitDoor.gd` |
| connected, navigable layout | done | connectivity check before a layout is accepted, plus `NavGrid` |

## 5. Monster AI

| bullet | state | note |
| --- | --- | --- |
| several unique monsters | done | Stalker, Mimic, Brute, Watcher, plus Crawler and Lurker |
| Stalker patrol, detect, chase, search last known | done | `Stalker.gd` on `MonsterBase` |
| Mimic imitates sounds and voices, lures players | partial | imitates environmental sounds and copies a crewmate's voice line; it does not imitate a named crewmate's speech |
| Brute slow, guards valuables, pursues when disturbed | done | `Brute.gd` |
| Watcher inactive under conditions, dangerous when ignored | done | `Watcher.gd` |
| navigation, perception, pathfinding, state machines | done | `MonsterBase` (A* over `NavGrid`, 6-state machine, staggered think ticks) |

## 6. Scrap system

| bullet | state | note |
| --- | --- | --- |
| values, weights, sizes | done | `ScrapDatabase.gd` |
| different carrying animations | partial | one carry pose for every item; the hold offset changes for two-handed pieces, the pose does not |
| physics interactions | done | RigidBody scrap, drops and throws |
| random spawn positions | done | facility and surface scatter |
| selling mechanics | done | ship hold + terminal |

## 7. Horror atmosphere

| bullet | state | note |
| --- | --- | --- |
| dark environments | done | low ambient, fog per moon |
| flickering lights | done | `FlickerLight.gd` |
| distant noises | done | `AmbientDirector.gd` |
| random environmental events | partial | only the ambience table fires; nothing changes the world (a door slamming shut, lights dying in a corridor, a machine starting up) |
| procedural ambient sounds | done | `AudioDirector` synthesises every sound; no audio files |
| fog | done | per-moon fog colour and depth |
| limited flashlight visibility | done | spotlight with a narrow cone |
| unexpected monster encounters | done | spawn placement off the player's line |
| abandoned machinery | done | crates, barrels, pipes in `FacilityBuilder` |
| environmental storytelling | missing | no props that tell a story: no logs, no workstations mid-shift, no blood trails, no warning signs |
| not only jumpscares | done | dread comes from ambience and monster behaviour |

## 8. Spaceship

Terminal, navigation, scrap storage, crew monitor, doors, battery charger,
mission and quota readouts: all present (`ShipTerminal`, `TerminalUI`,
`ShipStorage`, `CrewMonitor`, `CrewMap`, `ShipDoor`, `ShipCharger`, HUD).

## 9. Quota and economy

Randomised quota, rising difficulty, selling, moon fuel cost, equipment
purchases, mission progression, termination on a missed quota: all present in
`GameState.gd`, `MoonDefs.gd`, `TerminalUI.gd`, `ReportUI.gd`.

## 10. Equipment

Flashlight, walkie-talkie, shovel, stun device, lockpicker, radar, med kit and
protective gear all exist in `EquipmentDefs.gd` with real effects wired in
`Player.gd` and `World.gd`.

## 11. Graphics and performance

| bullet | state | note |
| --- | --- | --- |
| 3D first-person graphics | done | |
| realistic industrial environments | partial | flat, untextured-looking surfaces; this is the weakest visual area |
| atmospheric lighting | done | per-moon lighting, head lamp, flicker |
| optimised shadows | partial | shadows can be turned off in settings; no distance-based shadow budget |
| occlusion culling | missing | the chunk culler is frustum-based only (`Culler.gd`); nothing tests whether a chunk is hidden behind a wall |
| frustum culling | done | `Culler.gd`, pixel-identical to unculled |
| level of detail | missing | one mesh per object at all distances |
| efficient physics | partial | scrap is a RigidBody each; no sleeping policy beyond Godot defaults |
| object pooling | missing | scrap and props are instanced and freed |
| optimised AI updates | done | staggered think ticks |

## 12. Game quality

Main menu, settings and graphics options, keyboard and mouse, sound effects,
win and lose conditions, saved settings: done. No placeholder buttons or dead
controls found in a code sweep (`grep` for todo/placeholder/stub returns only a
text-field placeholder string). Error handling: `push_error` paths exist for
missing assets and failed network starts; not systematically audited.

## 13. Development rules

Modular (36 scripts, no god script), reusable systems, 103 automated checks that
run headless, original or CC0 assets only, and the gaps above are listed rather
than hidden. The rule "do not leave important mechanics unfinished" is the one
still failing: see the missing and partial rows above.

## The cheap fixes this audit points at

1. Environmental storytelling props (section 7): warning signs, a toppled
   workstation, a clipboard with a shift log, blood trails. Geometry only, so
   they cost draw calls, not assets.
2. Random environmental events beyond the ambience table (section 7): a door
   slamming somewhere in the facility, corridor lights dying for a few seconds,
   a machine spinning up. These reuse systems that already exist.
3. Per-size carry poses (section 6): the pose is one animation; two-handed and
   heavy pieces should change the arm angles.
4. Occlusion culling, LOD and pooling (section 11) are the expensive ones and
   stay on the list as known gaps, not cheap fixes.
