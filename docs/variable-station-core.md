# Variable standard stations (integration, pending in-game validation)

The standard builder supports one to six tracks for Surface and Elevated.
Only three new logical settings are visible: Tracks, Connections and Island
platforms. Connections use native visibility callbacks so only one matching
row appears: fixed one for 1-3 tracks, 1-2 for four, 1-3 for five/six. The
separate internal save keys keep a stale unsupported selection out of the UI.
All new controls are hidden underground. The existing Underground builder,
interchanges, Station API v1 and Station API v2 are unchanged.

## Compatibility

The existing `light_rail_station.con.lua` resource and nine parameters remain
intact for saved stations and external integrations. The catalogue prefers
`configurable_light_rail_station.con.lua` when present. Its default two-track,
one-connection, no-island layout delegates to the original API/core path.
No automatic station rebuild, migration, command or save editing is introduced.
The public v1 contract still accepts its existing two-track specifications;
these new layout options are an internal standard-builder route, not a public
v1/v2 contract extension.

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

No pre-existing tests or fixtures were changed. New tests are separate:

- `python scripts/test_variable_station_layouts.py`: 488 native configurations,
  terminal/route access, all lengths/connections, Turnback, platform access,
  orientation, real stair openings, canopy coverage, native mast height,
  defaults and exactly three additional visible logical settings.
- `python scripts/test_legacy_layout_parity.py --baseline <frozen checkout>`:
  byte-for-byte comparison of all 72 complete default/legacy station results.

The existing native geometry and UI suites pass. The historical
`test_station_contract.py` snapshot comparison already failed on the frozen
pre-integration checkout; its snapshots were deliberately not updated. The
new direct 72-result parity check establishes no change from that checkout.

In-game validation is still required: default placement/road snapping, all new
Surface accesses, elevated platform stairs/guards/canopies, supported switch
geometry, parallel/perpendicular placement, native bridge connections,
boarding/transfers and simultaneous conflicting movements. No release or
publication has been performed.
