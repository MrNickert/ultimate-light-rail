# Variable standard stations and creator profiles

Surface and Elevated support one to six tracks for Passenger and Cargo, and two to six for Combined. Connections per open end are fixed at one for up to three tracks, selectable from one to two for four tracks and one to three for five or six. Native visibility callbacks show the applicable row. Underground keeps two tracks per level.

## Cargo and Combined stations

`cargo_station_config.lua` reuses the standard station rows. Combined reads the numeric value of `ulrCombiTracks` as the total. Only the matching `ulrCargoTracksN` row appears, with choices from one to N−1. Two tracks fix the cargo count at one. Combined Through forces Turnback to provide bidirectional access.

`cargo_station.lua` calls `station_config_util.lua` and adapts the fresh result. Cargo uses every terminal. Combined assigns the selected number of highest-numbered terminals to cargo, leaving the lower-numbered terminals for passengers. Each freight terminal has a native `CARGO` lane in 10 m segments, capacity equal to platform length in metres and a `UNIVERSAL` transfer rule with load speed modifier 1. Its vehicle edges exclude approaches. `cargo_platform.lua` applies the freight finish. These catalogue controls are internal. [Station API v2](station-api-v2.md#freight-tracks) uses the same terminal helper with an explicit track selection per level. The creator supplies the freight platform models.

## Compatibility

The existing `light_rail_station.con.lua` resource and nine parameters remain
intact for saved stations and external integrations. The catalogue prefers
`configurable_light_rail_station.con.lua` when present. Its default two-track,
one-connection, no-island layout delegates to the original API/core path.
No automatic station rebuild, migration, command or save editing is introduced.
The [v1 configurable builder](station-api-v1.md#player-configurable-stations)
and [v2 fixed layouts](station-api-v2.md#fixed-layouts-with-one-to-six-tracks)
also use the shared planner. Both opt-in routes use it even for two tracks.
The original API entry points and profiles retain their two-track layouts.
In v2, Ground and Elevated can each opt into their own layout in one fixed
station. Original two-track profiles can share the station with those layouts.
Every underground level keeps its original two-track profile.
Creator mods should import only the public APIs and lightweight menu helper.

## Shared operational layout

`station_variable_network.lua` and `station_track_curves.lua` incorporate the
validated POC layout, now without a dependency on any testmod. Natural track
pairs attach at staggered points on a double-track spine. Terminus balances
connection groups when pair preservation would create more than one track of
imbalance: six tracks/two connections use 3+3. Groups are independent. Standard
native reservation flags, terminal identities, 5m external double-track ports
and explicit shared crossing nodes remain core-owned. Approaches are at most
45m, plus their 10m native external connection segment. Internal construction
lanes use the existing core's native 80/40 speed conventions.

At one-track Through, existing Turnback controls the operation: without
Turnback the single direction supports loops; with Turnback the track is
bidirectional. The side platform is on the road-facing local negative-Y side.
No extra direction or platform-side control is added. Both platform styles use
2 platforms at three tracks and 3 platforms at five tracks. A shared platform
can serve two terminals, each passenger terminal holding 35 waiting passengers per 20 m.

## Architecture and access

`station_variable_access.lua`, `station_variable_structure.lua` and
`station_variable_geometry.lua` build presentation and routes around the same
network. Surface retains underpass/crossing selection and closed-head Terminus
access. Island underpasses have an outboard public stair plaza so entry never
requires walking across a tram track. Elevated reuses +12m track height, the
18m/61-tread stair convention, actual platform openings, continuous supported
track beds, plaza-centred pier rhythm and cleared road corridor. Every platform
has stair access to one ground-level plaza. Mandatory guards remain at elevated
platform/stair openings, independent of optional approach fencing. Native-height
catenary arms retain roof clearance.

`station_placement_snap.lua` contains the existing placement policy: Surface
Through parallel to the outer platform edge; Surface Terminus at the closed
head; Elevated parallel/perpendicular to its ground entrance. Wider layouts
adjust the frontage setback to their footprint. Tram ports retain free/snap
end nodes for post-placement network connections and maxNodeSnapAngle=0 during
construction, including elevated bridge approaches.

### Pedestrian connections in revision 87

**Connections** controls track groups at each open end. Core places pedestrian
entrances automatically, including for configurable Station API v1 stations.

- Surface Through (with or without Turnback) and Terminus stations have three
  street links per outside platform, one near each end and one in the middle.
  The classic two-track Through layout already provides these links.
- When a Through layout has no outside platform on the placement side, it
  keeps its separate access via the crossing or stair plaza. Termini keep
  their head entrance. An island alone adds no street link across the tracks.
- Standalone Elevated stations also connect the opposite side of the
  ground-level plaza to the shared stair passage.

The primary placement snap stays in place. Mixed interchanges and Underground
stations keep their existing entrances. Station API v2 creators continue to
define their own street connections in `access.entrances`.

## Validation

In revision 87, the owner confirmed pedestrian access from both parallel streets on four- and six-track Surface stations with underpasses and level crossings. The in-game checks also passed for Terminus, standalone Elevated stations, Arcspan and saving and reloading.

See [revision 84 validation](validation.md) for Cargo, Combined and platform furniture. The results below cover earlier profiles.

Automated v2 checks covered 2–4–2, 2–4–4, 0–2–4, 0–4–4 and 2–6–6
(Underground, Ground, Elevated, with 0 meaning absent), plus a six-level
station. All 72 legacy results matched baseline `815a5b1` byte for byte.
The historical snapshot comparison showed the same 27 differences before
and after this change. The in-game check confirmed functional behaviour for
the 2–4–4 test station. The game log listed local validation mod revision 1
and Core revision 82. This check covered the local build only.
That earlier test showed visible deck texture artifacts. The revised example
uses Core’s elevated deck finish and updated stair geometry. Nick confirmed both
visual changes in game on R2 with local Core revision 82. The earlier test covered only the 2–4–4 layout.

The single-level API extension was checked against baseline `b4b2cad`.
The focused checks passed with the following coverage.

- `python scripts/test_station_api_profiles.py` exercised 126 profiles per API
  using native helpers, including terminal and landing references, rotated
  connections, menu options and rejected layouts.
- `python scripts/test_variable_station_layouts.py`: 488 native configurations,
  terminal/route access, all lengths/connections, Turnback, platform access,
  orientation, real stair openings, canopy coverage, native mast height,
  defaults and exactly three additional visible logical settings.
- `python scripts/test_legacy_layout_parity.py --baseline <frozen checkout>`:
  byte-for-byte comparison of all 72 complete default/legacy station results.

All 72 results matched the baseline byte for byte. The general
`test_native_layout.py` run stops at its TGA length check on the baseline
fence artwork before it reaches the Lua station tests. The focused results
above do not establish a pass for that general suite. The earlier
`test_station_contract.py` snapshot discrepancy also predates this extension.

On local build `303afd0`, the product owner accepted the modular example's
roofs and native editing, plus the fixed example's ground finish in TF3.
The game log listed both preview mods and reported general availability
of Configure for editable ULR stations. The earlier check on `87402ee` covered placement only for
Arcspan revision 8 and Skyfold revision 6.

Further in-game checks include road snapping, Surface access, elevated stairs
and guards, switch geometry, parallel and perpendicular placement, native
bridge connections, boarding, transfers, conflicting movements and saved
line assignments after reloading.
