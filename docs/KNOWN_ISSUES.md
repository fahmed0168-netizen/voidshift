# Known issues

Open defects and gaps, newest first. Each entry says what was tried, so nobody
repeats a dead end.

## Facility: bright grey strips along floor and ceiling (open)

Thin light-grey strips run in a grid along the facility floor and across the
ceiling. Visible in every facility frame since v1.9.0; they are not the wall
trim (they persisted after the trim geometry was removed).

What has been ruled out:

- **Sky or gap leak.** The world sky was set to pure red and the facility
  re-shot. Only 7 red pixels in a 1280x720 frame, so nothing is showing through
  a hole in the floor or ceiling.
- **Floor and ceiling side faces z-fighting at tile seams.** Floor tiles were
  reduced to their top face and ceiling tiles to their bottom face, removing
  every coincident side face. The count of local brightness maxima (pixels
  brighter than all four neighbours by more than 25 levels) went 295 -> 326,
  i.e. no change. Change reverted.
- **Floor and ceiling albedo too high.** Floor bright colour 0.52 -> 0.34 and
  ceiling 0.40 -> 0.22. Frame mean luminance fell 34.2 -> 18.5 and the local
  maxima count stayed at 347, so the strips are not diffuse floor or ceiling
  brightness. Change reverted; the room was too dark to play at that level.
- **The ceiling light lenses.** Their emission energy went 1.6 -> 0.7 -> 0.32.
  Frame p90 luminance fell 74 -> 37, so the lenses are a real part of the peak
  brightness, but the strip count did not fall. The 0.32 version was reverted
  because the room lost too much light; 0.7 with metal housings is what shipped
  in 8b6c66e.

**Settled test (decisive):** every facility lamp was set to energy 0 and the
player flashlight switched off, then the same camera was shot. The strips are
gone and the frame is flat ambient (mean 25.3, p90 31, no banding anywhere). So
the strips are lit geometry, not emissive or unshaded meshes, and the cause is
the lamp setup: lamps sit at WALL_H - 0.45 with base energy 6.0 and range 11, so
wall faces right beside a lamp blow out while the rest of the room stays dark.
The fix is lamp falloff (energy, range or attenuation), not the meshes, and it
must be done while keeping the room bright enough to play.

Also ruled out since: the light housings (they were the brightest material in the
room, metal at 0.62 albedo; switched to the ceiling tone in 0e1b596, which cut
frame p90 from 74 to 56 but left the strips), and leftover trim geometry (repo
wide, "trim" appears only in its MaterialLibrary definition, no call site).

Identified by eye at full frame size: the strips are wall panels lit to
saturation by the ceiling lamps, not separate meshes. Same speckled texture as
the surrounding walls, crisp horizontal edges, at ceiling-top height and near
floor level, which is where each lamp sits closest to a wall face. Lamps are at
WALL_H - 0.45 with energy 6.0 and range 11. Fix belongs with the trim step:
smooth the falloff or cap the wall tops rather than dimming the room.

Next idea, untried: the strips survive a 45% darkening of the room, which points
at geometry that is lit independently of the room - a mesh with its own
material override outside the MaterialLibrary keys, or a mesh emitted by
FacilityGenerator rather than the wall loop. A full dump of every MeshInstance
under the facility root with its material albedo, emission and AABB would settle
it in one pass.

## Facility: no skirting or chest rail (open)

The dark skirting and chest-height rail were removed while hunting the strips
above and not yet re-added. A dark trim was never the cause of the bands, so
this is safe to put back.

## Draw calls 50 above the v1.9.0 baseline (open, accepted for now)

Culler-on: 255 draw calls against a 205 baseline, with vertices slightly below
baseline (66,564 vs 67,464) and frame time flat (143.9 ms vs 143.8 ms p50). Part
of the gap is the per-panel light housings added in 8b6c66e.
