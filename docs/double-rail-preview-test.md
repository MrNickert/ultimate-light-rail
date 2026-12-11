> Historical experiment notes. The active implementation is now the [native Single/Double builder](native-single-double-builder.md). The fixed construction is load-only for existing test pieces.

# Straight ULR double-track preview test

## In-game test

Close TF3, run `Install-Double-Rail-Preview.ps1`, restart and open ULR's build menu.
Choose **ULR Light Rail - Double Track Test** (Dutch: **Dubbelspoortest**).
The accepted **ULR Tram** and **ULR Light Rail** choices remain available.

1. Select 80 m and hover over flat empty terrain. The single preview should show
   two parallel railway tracks, with no central fence and shared overhead supports.
2. Confirm once. Both tracks should be built together, with no extra third/fourth
   track even when Parallel Tracks is enabled. Cancel another preview to confirm
   neither of its tracks is added.
3. Check both native longitudinal contact wires at 5.20 m, the two outside mast
   rows and the thin transverse support spanning both tracks. No native train
   gantries or duplicate automatic poles should appear.
4. Connect ordinary native railway track to all four endpoints. Place a native
   railway signal on each test track, including within the placed section.
   Run rail-capable vehicles separately in both directions. Check actual stopping
   and reservation behavior; seeing signals is not sufficient.
5. Try 40/120/160/240 m and rotated placement. Put one side over an obstacle:
   the complete preview should be rejected, with no partial track built.
6. Recheck the accepted single-track appearance and existing tram/stations.

## Implementation

This is a fixed straight, level construction section, not the final free-drawing
double-track tool. Its normal native construction preview handles placement,
rotation, collisions and confirmation. No GUI recipe replacement, build-event
subscription, post-build duplication or second build command is introduced.

`ulr_double_rail_test.con.lua` registers the temporary item in the already registered
ULR category. `gui/catalog.lua` places it immediately after the single native rail.
`ulr_double_rail_test.script.lua` calls `ulr_double_rail_test.lua`, which returns one
construction result with two separate `TRACK` edge lists. Each list has a two-point
straight curve, both endpoints in `snapNodes` and `freeNodes`, and a template with
exactly one native train/tram-train lane. Centers are -3/+3 m. There are no stations,
terminals or internal vehicle/person lanes.

The previously accepted single-track style/profile now come from shared factories
`ulr_rail_style.lua` and `ulr_rail_profile.lua`. Full returned-table equality with
the pre-extraction baseline is tested. The hidden test profile uses the same rail
geometry, speed, electrical modes and paving. It suppresses automatic fences and
pole models only; native longitudinal contact wires remain enabled.

For this bounded visual test, fences and shared supports belong to the placement
construction. Fences reuse `station_variable_geometry.fence` and the existing ULR
model, at Y=-6.15/+6.15 only. Unscaled native tram crossbar models sit at Y=-6/+6,
arms inward. The transverse support reuses the native thin-rail adapter already
used by the ULR station builder; its top meets the 5.20 m contact-wire height.
These are decorations; all vehicle routing remains on real native TRACK edges.

This explicit decoration arrangement intentionally avoids relying on unverified
parallel-strip grouping. It does not establish that general native track grouping
automatically removes inside fences or builds the desired shared overhead supports.
If the freely editable track edges are later moved, deleted or curved, the test
construction's fixed decorations do not follow. That lifecycle and native grouping
must be resolved for the final drawing tool. The test item is not release-ready.

Native references inspected: `constructionutil.addEdges()` and serialized `EdgeList`
support `TRACK`, `snapNodes` and `freeNodes`. The native construction builder previews
the whole returned construction. Whether TF3 actually releases these edges for
signal placement and produces both contact wires is specifically an in-game check;
Lua output checks cannot prove those C++ outcomes.

The installed Parallel Tracks mod filters its duplication path to track-builder
actions. This POC uses a construction action instead, and contains no hook into
that mod. Its actual coexistence still needs the in-game count check above. No
third-party mod code or assets were copied and no dependency was added.

## Checks and boundaries

The new test covers all five lengths, independent one-lane edge lists, free/snap
endpoints, 6 m spacing, outside-only fences, rigid mast placement, shared support
height, deterministic output, invalid parameter fallback, catalogue order and
unchanged accepted single-track resource results. The native regression suite,
UI validator, packaging/resource checks and 72 complete default/legacy station
snapshot comparisons also run. Original station regression tests remain unchanged.

Trace prefix: `[ULR DOUBLE POC]`, once per selected length per script context.
No version bump, publication or station/API change is included.

## Focused shared-port experiment

In the same item, choose **Connection test: Shared tram/road ends** (Dutch:
**Aansluitproef: Gedeelde tram-/wegaansluiting**). The default remains the accepted
separate railway ends. The central double-track section is visually unchanged.
Each end adds a 30 m transition and a 10 m ordinary ULR Tram stub, exposing one
STREET connection instead of two TRACK endpoints. Both train branches meet the
same STREET base-node coordinate. Each TRACK segment still has exactly one lane.

This specifically tests whether TF3 resolves that mixed junction into valid lane
connections; coordinate equality in Lua is not proof of correct engine topology.
Build on empty flat ground, connect normal tram track/road with tram tracks to the
single stub at each end, then drive a known rail-capable Light Rail vehicle across
both transitions in both directions. Check route errors, which rail is selected,
visual convergence and collision/crash behavior. The transition decoration is not
finished; this test is for connectivity. Trace includes `connections=STREET`.
