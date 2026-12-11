# Native ULR Light Rail builder

## Implementation

ULR Tram keeps its existing STREET resource and identifiers. ULR Light Rail uses
the accepted single-lane native TRACK resource, railway signals and native railway
routing. Double is the default, Single remains available, and centers are fixed at
5 m. The ULR toolbar adds only Single/Double; ULR Tram remains a separate catalogue entry.
Known parallel-builder controls are hidden for ULR while their native indices are retained.
Their extra jobs are disabled only while this ULR rail is selected.

The implementation adapts Parallelism at commit
`7099a0122e26e87651ea72679b27c7a4936c39d7` (MIT, copyright 2026 Imsvale):

- The planner, geometry and chain helpers retain their upstream algorithms; only
  module paths and copyright headers differ. Generic graph helpers are kept as
  dependencies; road-building UI, overlays and experimental selectors are absent.
- Native menu definitions are augmented in place and the native action receives
  its selected definition and parameter references unchanged.
- Live geometry is planned against the native proposal. The joined preview uses
  the builtin ProposalViewer, strong node registries, stale-reference checks and
  the upstream children-table guard against duplicate viewers/renderables.
- Native proposal events validate and place the primary. The imported lifecycle
  waits for insertion and builds the single extra rail separately. ULR settings
  events are scoped to this rail resource, capped at two, with fixed left side
  and 5 m centers. Single, other rails and Tram never start a parallel job.
- The profile's lane configurations, road style, edge decorations and distance
  are carried through by the upstream planner. ULR meshes, materials, paving,
  original rail meshes and single-track mast remain in use. The rail-only fence
  offset is 0.65 m (Tram stays 0.15 m); multi-track catenary uses a bare native
  tram mast and thin support-wire tails joined to the central span.

Full attribution is in `content/licenses/parallelism.txt`, `credits.txt` and
`CREDITS.md`; upstream file hashes are in `parallelism-provenance.json`.
Parallelism need not be installed. Temporary selection probes and diagnostic
profiles have been removed from the runtime package and installer.

## Validation and remaining manual checks

`python scripts/test_native_builder.py --baseline ../baseline` exercises the
actual imported planner on the ULR profile, native-action identity, collision
verdicts, duplicate-preview guards, count/spacing limits and deferred placement.
It also runs the upstream geometry/chain tests. The baseline files outside
this feature, including stations/API remain identical; the native rail profile/style now use 5 m spacing and a thin tram support wire.
These tests use Lua API fixtures; they do not simulate TF3's C++ UI/network engine.

Before release, fully restart TF3 and check selecting ULR Light Rail, a straight
and a curved Double drag (both previews and both placed rails), extending an open
pair, collision refusal, switching Single/Tram, railway signals, and vehicles.
Inspect shared outer fences and catenary for the pair, as well as bridge/tunnel
appearance. The old selection crash is not considered fixed until this build
passes the in-game selection check. No version bump, publication or save
migration is part of this change.


## Mixed Tram endpoint limitation

`planner.isPlanned` accepts only the planned network kind. `findLooseEnd` and
`findEdgeAt` use that filter; a STREET edge is treated by separate level-crossing
rules, not as the opposite lane of a tram-track endpoint. The primary native
builder can make its mixed connection, but the scripted parallel does not inherit
that operation or the lane configuration of its shared STREET base node. This
explains a limitation of this imported planner; it does not establish an engine
inability to connect the second rail. Automatic mixed-endpoint connections are
not changed in this refinement. Do not equate overlapping geometry with routing.
