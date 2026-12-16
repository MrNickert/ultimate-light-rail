# Variable standard stations and creator profiles

The standard builder supports one to six tracks for Surface and Elevated.
Only three new logical settings are visible: Tracks, Connections and Island
platforms. Connections use native visibility callbacks so only one matching
row appears: fixed one for 1-3 tracks, 1-2 for four, 1-3 for five/six. The
separate internal save keys keep a stale unsupported selection out of the UI.
All new controls are hidden underground. The existing Underground builder
and interchange layouts remain unchanged.

## Compatibility

The existing `light_rail_station.con.lua` resource and nine parameters remain
intact for saved stations and external integrations. The catalogue prefers
`configurable_light_rail_station.con.lua` when present. Its default two-track,
one-connection, no-island layout delegates to the original API/core path.
No automatic station rebuild, migration, command or save editing is introduced.
The [v1 configurable builder](station-api-v1.md#player-configurable-stations)
and [v2 fixed layouts](station-api-v2.md#fixed-layouts-with-one-to-six-tracks)
also use the shared planner. Both opt-in routes use it even for two tracks.
The original API entry points and profiles retain their two-track behaviour.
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
can serve two terminals, each with 35 waiting passengers per 20m.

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

## Validation

Automated v2 checks covered 2–4–2, 2–4–4, 0–2–4, 0–4–4 and 2–6–6
(Underground, Ground, Elevated, with 0 meaning absent), plus a six-level
station. All 72 legacy results matched baseline `815a5b1` byte for byte.
The historical snapshot comparison showed the same 27 differences before
and after this change. The in-game check confirmed functional behaviour for
the 2–4–4 test station. The game log listed local validation mod revision 1
and Core revision 82. The packaged revision 83 needs its own final check.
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
