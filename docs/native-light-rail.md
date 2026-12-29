# Native ULR Light Rail builder

## Implementation

**Tram Track** keeps its existing STREET resource and identifiers. **Light Rail Track** uses
the accepted single-lane native TRACK resource, railway signals and native railway
routing. Double is the default, Single remains available, and centers are fixed at
5 m. The ULR toolbar adds only Single/Double; **Tram Track** remains a separate catalogue entry.
Known parallel-builder controls are hidden for ULR while their native indices are retained.
Their extra jobs are disabled only while this ULR rail is selected.

From revision 94, newly built Light Rail Track uses a 4 m profile. The outer mast foot remains 3 m from the track center, so its support depends on the surrounding terrain or bridge deck. Existing track can keep its wider profile. If you see a step in the track bed where old and new sections meet, use the in-game upgrade tool on the older section.

The implementation adapts Parallelism at commit
`7099a0122e26e87651ea72679b27c7a4936c39d7` (MIT, copyright 2026 Imsvale):

- The planner, geometry and chain helpers retain the upstream geometry/graph
  algorithms. ULR adds proposal identity and validation safeguards around them.
  Road-building UI, overlays and experimental selectors are absent.
- Native menu definitions are augmented in place and the native action receives
  its selected definition and parameter references unchanged.
- Live geometry is planned against the native proposal. The joined preview uses
  the builtin ProposalViewer, strong node registries and stale-reference checks.
  Its cache identity includes 3D geometry, native settings, topology and node
  configuration, with periodic refresh for nearby world changes.
- Before confirming a Double build, the runtime synchronously asks the engine to
  judge the current complete proposal, including a simple straight drag. A late
  preview verdict cannot authorize placement; missing plans, failed checks and
  incomplete engine verdicts refuse the build.
- The action wrapper guards duplicate viewers/renderables while preserving foreign
  children-table metatables. A protected table that cannot be guarded keeps its
  original state; ULR omits its additional preview and reports unsupported preview
  interoperability. This is not a guarantee of compatibility with every UI mod.
- Native proposal events validate and place the primary. The imported lifecycle
  waits for insertion and builds the single extra rail separately. ULR settings
  events are scoped to this rail resource, capped at two, with fixed left side
  and 5 m centers. Single, other rails and Tram never start a parallel job.
  These remain two build actions: failure of the second can leave only the drawn
  rail, and a single atomic undo step is not guaranteed.
- The profile's lane configurations, road style and distance are carried through
  by the planner. The integrated appearance follows the accepted standalone ULR
  bed, rail, junction and native mast configuration. It does not modify vanilla
  railway defaults.

## Fences and native catenary

New native Light Rail is fence-free. There is no automatic fence postprocessing
or deferred fence queue. Use the dedicated ULR fence in **Light Rail > Tools** to
place or remove fences manually. The tool is scoped to ULR Light Rail; original
ULR Tram and station fence options remain available. Native tools manage the
fence with its track, including removal when the associated track is removed.

Manual fences are not a junction-outline solution: overlap or unwanted fence
segments at switches and splits remain a known limitation. No partial native
fence trimming or automatic outer contour is promised. A future ULR shortcut is
outside this integration.

Native mast and wire placement is the accepted policy. A shared double-track
catenary and identical rendering of adjacent Singles and Double were earlier
research goals, not current acceptance blockers. The native arrangement does not
promise one shared overhead structure for every pair.

Full attribution is in `content/licenses/parallelism.txt`, `credits.txt` and
`CREDITS.md`; upstream file hashes are in `parallelism-provenance.json`.
Parallelism need not be installed. Temporary selection probes and diagnostic
profiles have been removed from the runtime package and installer.

## Validation and remaining manual checks

`python scripts/test_native_builder.py --baseline <baseline-directory>` exercises the
actual imported planner on the ULR profile, native-action identity, collision
verdicts, duplicate-preview guards, count/spacing limits and deferred placement.
It also runs the upstream geometry/chain tests and derives the tram arm height
reference from the installed native mesh. Regression cases cover missing or stale
preview verdicts, failed engine/planner checks, 3D/native-setting identity and
foreign metatable handling. These are Lua API fixtures and configuration/geometry
checks, not a simulation of TF3's C++ rendering, routing or reservation engine.

Earlier builder fixture and UI checks covered proposal safeguards, but their
historical passes do not validate this production port. Nick accepted the
standalone straight/curve/junction appearance, native mast placement and
fence-free continuation in both Single and Double. Current independent
source/package QA passed for the native builder, Light Rail, UI, crossings and
package checks. The main mod is locally installed and post-install QA passed.
Nick subsequently accepted the integrated main mod's functionality, including its
UI, manual fence tool, Single/Double continuation and latest icons and previews,
in-game.

Known limitations remain separate from that acceptance: manual fences do not
guarantee clean contours at splits or junctions. Second-build failure
can leave the primary rail; placement and undo remain non-atomic.

## Joining ULR Tram Track to Light Rail Track

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track.

For Double, the native builder must first attach the drawn rail to the
endpoint. The planner accepts a matching two-lane ULR Tram Track edge or
a compatible two-track ULR station approach. For a standard tram street,
the planner also checks that a supported ULR station owns the edge. It
checks alignment and a 2.5 m offset from the centre node, then reflects
the first lane position across that node and checks the position of the second
rail. A match lets both rails share the tram node while keeping separate
positions 5 m apart. This check cannot supply a missing native snap.

In the SNAP-R2 test, the player built Double from each tram end towards the
existing Light Rail section. The logs showed the shared node and 5 m spacing
at both starts. This confirms placement in that setup. Vehicle routing across
the transition remains unverified.
