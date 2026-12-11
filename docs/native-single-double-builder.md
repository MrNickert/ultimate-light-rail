# Native ULR Single/Double Track Builder

## Player behavior

ULR Light Rail is first in the existing ULR catalogue. It uses the native TF3
rail-drawing action. Its toolbar has **Network type: Light Rail / Tram** and, for
Light Rail, **Tracks: Double / Single**. Light Rail + Double are the defaults on a
fresh selection; settings remain in the native toolbar during consecutive builds.
ULR Tram remains a supported catalogue entry and keeps its STREET resource ID.
Selecting Tram delegates to the original native tram builder and hides Tracks.

Double uses the accepted `ulr_light_rail.street_template` for both rails, at 6 m
center spacing. Single delegates to the native rail action without an extra plan,
viewer, validation subscription result or build command. No station API, vehicle
mode, track style, fence mesh or overhead-line geometry was changed by this feature.

## Native interaction, preview and placement

`gui/ulr_builder/menu.lua` wraps the shared native construction helpers only for
the two ULR resource IDs. It adds native toolbar parameters and delegates to the
native TRACK/STREET builder. It does not create a selector, input handler, drawing
window or custom construction. Other construction definitions are returned intact.

The native `getProposalStringsFn` supplies the live proposal. The planner copies
positions/tangents into owned data and calculates one right-hand parallel using
Hermite offsets, adaptive subdivision (4 cm fit tolerance) and tangent/curvature
guards. Unchanged geometry reuses its plan; validation/reference checks are paced.
An extra native `builtin.ProposalViewer` is inserted in the existing action
descriptor. The first rail retains the normal native preview. The extra viewer
uses the complete plan for engine collision/cost assessment; it may therefore
render the primary rail alongside its native preview as Parallelism does.

`planner.lua` constructs a fresh `SimpleProposal`, renumbering temporary nodes and
edges into disjoint negative IDs. The primary proposal's existing-node configs are
copied before remapping; the live proposal is never edited. Guards reject missing,
moved or orphan nodes, duplicate edges, zero-length/invalid/reversing tangents,
too-tight offsets and ambiguous/non-open endpoint snaps before engine validation.
The planner preserves native bridge/tunnel type and index, electrical modes,
ULR street style, edge decorations and parallel-strip distance.

`runtime.script.lua` subscribes to native `builder.proposalCreate` and
`builder.proposalApply` events. Before placement it asks
`api.engine.util.proposal.makeProposalData()` to judge both rails. Errors, critical
states and collisions reject the primary action using `errorMessages`.

The actual placement is deliberately sequential:

1. The native builder places the primary rail.
2. A bounded pending job waits until matching ULR rail geometry exists in the world.
3. The second rail is re-planned against that world and engine-validated again.
4. One `makeWorldBuildProposalCmd` adds only the second rail.

The combined validation/preview proposal is **never submitted as the build command**.
The event handler ignores other builder IDs and inactive/Single/Tram actions.
Duplicate applies are suppressed, jobs/seen entries are bounded, waiting is bounded,
and script-driven secondary placement does not re-enter the native builder path.

## Failure, rollback, undo and compatibility

If the second rail fails or completion times out, a notification explains that the
first rail remains. There is no automatic retry and no destructive rollback. The
native first action may have connected to or reshaped existing infrastructure;
its newly created IDs alone cannot prove a rollback would affect only new work.

The documented `makeWorldBuildProposalCmd(proposal, context, ignoreErrors,
playerInitiated, doDust)` API has no documented undo-group identifier. This code
does not promise one atomic undo/redo step for the two actions. Native/external
undo tools may record them separately, or may capture only builder events. Actual
undo and redo behavior must be tested with the user's active tools before release.

An action descriptor permits at most one ProposalViewer. The adapter tracks viewer
constructors and refuses the ULR Double action if another preview occupies that
slot, instead of introducing a known fatal second-viewer combination. Single and
Tram remain available. Full coexistence with every possible wrapper is not proven.

Known Parallel Tracks / Parallelism count parameters are set to one on a copy of
the **ULR action's arguments only**, and their extra controls are omitted from this
ULR toolbar. No foreign stored settings/resources are edited. Other tracks/roads
retain their original arguments. This prevents a second duplication system from
turning the requested pair into three or more rails; verify active-mod coexistence
in TF3. No dependency on either mod is introduced.

The abandoned fixed double-track construction is hidden from the catalogue. Its
resource IDs/helpers remain load-only for savegames containing old experimental
pieces. No save migration or automatic rebuilding/removal is performed.

## Scope limits

The first implementation supports open native ULR draw chains, straight/curved
offsets, height profiles and unambiguous compatible open railway ends. It safely
refuses branching/disconnected/closed draw proposals, movement of existing
junction nodes, mixed STREET/TRACK proposals and ambiguous endpoint situations.
Complex crossing/junction reconstruction is not imported from Parallelism; Single
continues to expose the standard native behavior. These are implementation scope
limits, not claims that TF3 can never support them.

Native parallel-strip grouping now governs middle-fence suppression and multi-track
overhead visuals. The accepted single-track assets remain unchanged. The earlier
fixed construction's explicit fences/supports are not used by this drawing tool.
Their native appearance on a drawn pair still needs in-game confirmation.

## Reuse and attribution

Reference: [Parallelism](https://github.com/Imsvale/parallelism), pinned commit
`7099a0122e26e87651ea72679b27c7a4936c39d7` (MIT, copyright 2026 Imsvale).
Selected pure geometry functions are adapted in `geometry.lua`. Native preview,
redraw, event-validation and deferred-build mechanisms follow the inspected menu
patch/game script. The general planner, road building, arbitrary counts/distances,
network overlay, debugging UI and full junction replacement were not imported.
The complete license ships at `content/licenses/parallelism.txt`; credits identify
the source and revision. There is no third-party runtime dependency.

## Verification

Automated checks cover straight/curved offsets, chain continuity, geometry guards,
one lane per native TRACK segment, unique temporary IDs, collision refusal, endpoint
snapping/stale refs, waiting for primary insertion, exactly one secondary-only
command, failed callbacks, duplicate applies, default Double, native Tram dispatch,
network parameter switching and scope isolation. The existing native suite, 488
variable-station cases and 72 full legacy station snapshots remain regression gates.
An audit checks that unrelated baseline files and accepted rail assets are unchanged.

These mocks/table comparisons do not run the C++ drawing engine. Required TF3 tests:

1. Fresh Light Rail selection defaults to Double. Straight and curved drags show
   both rails; cancel builds neither; one confirmation builds exactly two.
2. An obstacle affecting only rail two refuses the whole drag before rail one builds.
3. Continue a pair onto two existing open ends; test elevations, native signals,
   reversible Light Rail vehicles and the already demonstrated tram/rail transition.
4. Switch to Single: only native first-rail behavior, no second preview/command.
5. Switch Network type to Tram and back. Check native toolbar options, continued
   builds, fresh-selection defaults, original tram track and existing ULR stations.
6. Check outside-only fences, both 5.20 m contact wires and native multi-track poles.
7. Test with Parallel Tracks/Parallelism and other preview mods enabled; no extra
   third rail, duplicate viewer or game crash. Exercise clear/error notifications.
8. Undo/redo after both rails, after a failed second rail, and after cancellation.

No version bump, mod.io publication or claim of completed in-game acceptance is made.
