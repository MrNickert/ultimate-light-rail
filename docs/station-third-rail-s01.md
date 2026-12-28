# S01f station power supply test

This checklist covers the local Ultimate Light Rail revision 114 candidate.
In-game validation is pending. Use a copy of a save and confirm the active
mod ID `mrnickert_ultimate_metro` and revision in the session log.

## What S01f tests

S01d showed a dark vertical ballast edge on the station approaches.
The gravel shoulders in S01e looked too shallow in the in-game test.
In S01f, each shoulder drops 0.5 m over a horizontal width of 0.8 m,
giving a slope of 1:1.6. Compare it with the native ballast profile in the game.
The parallel track builder and the connected-station configuration issue
remain separate from this visual test.

In the S01b in-game test, the third rail met the raised ULR track at the
correct height and no overhead wires were visible in third-rail mode.
The native running rails already followed the slope on the short STREET
approaches, and the wheels followed those rails. S01c added a sloped track
bed beneath the native rails. Vehicle paths stayed unchanged. The station
setting does not add a third rail to ordinary tram track outside the station.

In S01b, **Configure** still worked on a standalone station and failed after
connecting track. Earlier tests showed that several settings failed to
apply, including on connections to ordinary native tram track. The cause
remains unknown. Test this separately from the visuals.

## Build and configure

1. Select the bundled configurable passenger station, **Surface**, two tracks
   and two side platforms. Check that **Power supply** defaults to **Overhead
   wires**. Build one station with each setting.
2. Test **Through** with Turnback off and on, then **Terminus**. Cover lengths
   of 40, 60, 80, 100 and 120 m. Vary fences and canopies, the Terminus hall
   and the Through station's underpass or pedestrian crossing.
3. Before connecting any track, use **Configure** to change the whole station
   to **Third rail** and back to **Overhead wires**. Separately toggle the
   canopy to check whether the station accepts another setting.
4. Repeat each change with ordinary tram track attached, then with ULR Light
   Rail Track attached. For **Through**, try one connected end and then both.
   For **Terminus**, use the open end. Record each accepted or rejected change.
   If a change fails, build a fresh station in the desired mode to inspect the
   visuals separately. The free-track upgrade tools are outside this test.

## Inspect the result

- **Inspect both gravel shoulders first.** Look along each side of the
  approach at ground level. Compare the slope and texture with the adjacent
  native ballast. Check the station and free-track ends for gaps, steps or
  exposed vertical faces. Repeat in sunlight and shadow, with fences on and
  off. Check for dark strips, floating fence posts and gravel covering the mesh.
- From above, follow each running rail across
  the full 10 m approach, from the station to the free track. Compare the
  strip width and rail alignment at both joins. Sight along the track at a low
  angle and look for breaks, sideways shifts or stretched or repeated markings.
- Inspect the track bed at the start, middle and end of each
  slope from the side and above. The bed should fill the gap beneath the
  native running rails. Check that both rail heads stay visible, with no
  clipping or flicker. Watch a tram enter and leave at low speed to confirm
  that the bed stays clear of the wheels.
- Check the rail and its supports between the tracks at close range and from
  above. Look for floating supports, gaps at joints or overlap with platforms.
  Keep the switch paths and pedestrian crossings clear.
- Check for leftover masts, arms, insulators and wires. Inspect the short
  electric STREET approaches separately for native wires. Record the exact
  point where any wire starts or ends relative to the station boundary.
- Inspect both tracks from the side at both Through ends and the Terminus
  entrance. On raised ULR track with a third rail, look for a continuous
  transition without a step, gap or floating support. With ordinary tram track,
  check that the station rail ends at the boundary and adjacent track keeps its
  original appearance.
- On switching back, check that overhead equipment returns and the station's
  third rails disappear. Compare adjacent free track with its original state.
- Repeat on an existing connected station with nearby roads and buildings.
  Check for construction conflicts, lost stops or changed line assignments.
  Run an ordinary tram and an electric tram on compatible routes. Check that
  both can enter, serve the platforms and leave. Verify passenger access.
- Save and reload in each mode. Check the selected setting, appearance and
  service. An older station without a saved choice should retain overhead wires.
- Check that island platforms, other track counts, Elevated, Underground,
  Cargo, Combined, legacy stations and Station API v1 and v2 creations retain
  their existing menus and layouts.

For any failure, record the layout, track type, connected ends, previous and
requested settings, preview, any construction error and the actual setting
after confirmation. Include the session log and a screenshot showing both
the station and its connection to the approach.
