# S04 station power supply test

Surface passed in-game review in S02f (revision 121) and Elevated in S03
(revision 122). The TF3 session log confirmed Ultimate Light Rail
(`mrnickert_ultimate_metro`) revision 123 for S04. The Underground third rail
passed visual review at the tunnel approach, crossover, centre plinth and
supports in the layout inspected. This review covers only those observations.
Use a copy of a save for further checks.

## Underground test

1. Select **Underground** and **Third rail**. Test two-track Passenger, Cargo
   and Combined stations at all four depths (−18, −36, −54 and −72 m). Vary
   the station angle. Check straight Through, Through with Turnback at both
   ends and Terminus.
2. In Underground Interchange, mix angles and platform lengths across levels.
   Check that the selected power supply applies to both tracks on every level.
3. Inspect the native centre plinth between the platform tracks. It should
   remain intact. Each third rail sits 1.36 m from its track centre, with
   the support foot pointing towards the track. Check that the 12 cm footing
   reaches the bed without floating or cutting into the plinth.
4. Inspect the existing pillar-free switch shell. Check that no pillars,
   rails or supports obstruct the switch paths. Follow a vehicle through
   at low speed and check wheel and body clearance at the supports and
   where the platform hall meets the switch area.
5. Compare the same layout with **Overhead wires** selected. Check the
   plinth, switch shell and vehicle paths again. Look for leftover third
   rails, support feet or footings.

## Elevated turnout reference (S03)

Select **Elevated** and **Third rail**. Compare each layout with its Surface
counterpart on a Terminus and at both ends of a Through station with Turnback.

- Check the single-track split and the classic two-track side-platform layout
  in the configurable station. Follow the rails from the deck to the approach.
- With five tracks and island platforms, try two and three connections per
  end. Check the left switch group against the Surface reference below.
- With six tracks, check both side and island platforms with one connection.
  Inspect the short inner sections and the outer edges of the deck.

Look from above, from the side and beneath the deck. Check that each support
foot rests on the deck, stays clear of the guardrail and does not protrude
through the underside. Check the clearance of passing vehicles at the split.

## Surface turnout reference (S02f)

Select **Surface** and **Third rail**. Check each layout on a **Terminus**
and at both ends of a **Through** station with **Turnback** enabled.
The directions below use the Terminus view with
platforms at the top and the approach at the bottom. For Through, keep
the camera orientation fixed. The far end mirrors the near end along the
station length. The rail stays on the same physical side of the station.
If you rotate the camera 180° at the far end, left in these checks appears
on the right of the screen.

### Five tracks with island platforms

Compare the left switch group against revision 120. Only these two
connection layouts should change.

- **Two connections per open end.** Check that the middle platform rail
  continues for 15 m. Look for two short legs forming a V with a clear
  gap between their tips.
- **Three connections per open end.** At the left split on a Terminus,
  check the outer section at x = 7.5–22.5 m and the inner section at
  x = 0–25.5 m. On Through, check that both spans shorten in proportion
  to the 20 m switch area.

### Single-connection controls

Set one double-track connection per open end. Compare with revision 120,
including the sections on the right (local −Y) and inside the switch area.

| Island tracks | Sections to retain from revision 120 |
|---|---|
| 3 and 4 | Right outer rail from 0 to 21 m. The left outer rail should remain. |
| 3 only | Two short interior diagonals at 1.5–7.5 m and 16.5–20 m. |
| 6 | Upper-right inner section at 1.5–7 m. |

| Platforms | Tracks | What should remain unchanged from revision 120 |
|---|---|---|
| Side | 4 | Two short additional sections on the inside. |
| Side | 5 | One short section on the outside left. The gap between routes is too narrow for it. |
| Island | 5 | Only the left outer flank has a third rail. |
| Island | 6 | The isolated middle stub is gone. Check for a diagonal section and a nearly vertical section on the left. |

Check that rails and supports clear vehicles, switch paths, fences and
pedestrian crossings. Compare six tracks with side platforms and other
multi-connection layouts against revision 120. These controls should look
unchanged. S03 leaves Surface and Underground layouts unchanged.

## Broader regression checks

1. Before connecting any track, check that **Power supply** defaults to
   **Overhead wires**. Use **Configure** to switch to **Third rail**, back to
   overhead and then to third rail. Check the entire station after each change.
   Also build directly in third-rail mode.
2. Test the bundled configurable Passenger, Cargo and Combined stations in
   both Through and Terminus layouts. Vary platform length, Turnback, access,
   covers and fences where available. For Combined, vary the cargo allocation.
3. On Surface and Elevated, cover one to six tracks for Passenger and Cargo
   and two to six for Combined. Try side and island platforms where offered.
   Test one connection per open end, two on four to six tracks and three on
   five or six tracks.
4. Test two-track Underground stations at each depth. For Underground
   Interchange, try one to four levels with Compact, Plaza and Central Hall
   entrances. Mix lengths and angles. One power setting should apply to every
   level, including the deepest and rotated platforms.

## Inspect and run

- Check rail placement opposite the platform. On narrow outer sides, inspect
  the 1.36 m offset from track centre and the inward-facing support feet.
  Compare with the usual 1.62 m offset. Look for contact with vehicles,
  platform edges, walls or fences.
- Inspect the single-track ramp and both ends of each multi-track connection.
  Check bed height, rail continuity and wheel contact. Look for floating
  supports on elevated decks and clipping into the tunnel hall plinth below
  ground. Check for clear gaps at switches and pedestrian crossings.
- Check for leftover overhead equipment in third-rail mode and leftover rails
  or supports when switching back. Ordinary tram track outside the station
  should retain its original appearance.
- Run ordinary and electric trams on compatible lines. Verify arrivals,
  departures, transfers, passenger access and cargo handling as applicable.
  Save and reload in both modes. Check older stations without a saved choice
  retain overhead wires. Check legacy and Station API v1 and v2 creations
  retain their previous menus and layouts.

Report connected-station **Configure** failures and parallel builder issues
separately. For any discrepancy, record the layout, level, end, connection
type and power setting. Include a close-up and a wider view of the approach.
