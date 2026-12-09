VOIDSHIFT
=========

You land on a dead moon, haul scrap out of an abandoned facility, and try to
meet the quota before whatever is inside finds you. It plays solo, and it is
meant to be played with friends once co-op is in.

HOW TO PLAY
  1. You start inside the ship. Walk to the hatch and press E to leave.
     The HUD tells you how far the facility entrance is.
  2. Inside, look for scrap. Press E on a piece to pick it up. Q drops it.
  3. Carry it back to the ship's scrap bay and press E to deposit it.
  4. Use the terminal in the ship to sell the scrap and start the next day.
  5. Meet the quota before the days run out, or you are fired.

CONTROLS
  W A S D    move
  Shift      sprint
  Ctrl       crouch
  Space      jump
  E          interact: pick up, open, deposit, leave
  Q          drop what you are carrying
  F          flashlight
  Tab        scan
  Esc        pause and settings

Heavy scrap takes both hands, so you move and see less while carrying it.

If it runs badly on an older machine, open Esc, Settings, and lower the
resolution or turn shadows off. The game is built to run on a GeForce GT 210.

CO-OP
Co-op is in the build and not finished. The menu's CO-OP panel hosts a crew or
joins one by address. Hosting, joining, and both players loading the same run
on the same seed work, and each player sees the other's crew member. A full
run played together has not been tested yet, so solo is still the fully tested
path. Play solo first.

PERFORMANCE
The game opens with shadows off and 3D drawn at half resolution, scaled up to
fill the window, because that is what runs smoothly on an older card. If it runs
well for you, Esc, Settings, "Render scale" raises it back to 100%, and Shadows
can go back to Low or High. Every boot writes the adapter, driver, window size,
render scale and a frame-time sample to perf_log.txt in the folder printed at
the top of that file.

The sky is a flat dark colour rather than a drawn sky: on an older card the sky
shader was 15-20% of the frame in every scene, and it is the cheapest thing to
give up. You lose the faint gradient and the sun glow above the horizon.

The flashlight is a single light. It used to be two, the beam plus a wider dim
spill, and the second one cost 11-14% of the frame for a glow you can barely
see; the beam's edge is now carried by its own falloff instead.

LAYOUT
Every panel fits the window at render scales from 50% to 100% in the default
1280x720 window. A panel taller than the window scrolls up and down. On a very
small window (1024x600 at 50%) the ship computer's destination rows also scroll
sideways, because three columns of text and a button do not fit in 512 pixels.

No music, by design. Sound only.
