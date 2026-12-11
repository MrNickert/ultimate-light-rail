> Historical experiment notes. The active implementation is now the [native Single/Double builder](native-single-double-builder.md). The fixed construction is load-only for existing test pieces.

# ULR native Light Rail: implementation and test status

## Scope

The saved `lightrail_fenced.street_template` remains byte-identical. Only its
localized visible name changes to **ULR Tram**. Its modes, style, fences, costs,
speed, availability, geometry and resource ID remain unchanged. No station,
Station API v1/v2, reconfiguration, migration or saved station parameter changed.

The new resource is `ulr_light_rail.street_template`, displayed as **ULR Light
Rail** next to ULR Tram by `gui/catalog.lua`. It retains the native definition's
`ACTION_TRACK_BUILDER_UPGRADER`; it is not a custom construction or street builder.
It has `roadType="TRACK"`, one centered lane per native segment, 100 km/h,
and the native electrified railway modes `TRAIN`, `ELECTRIC_TRAIN`, `TRAM_TRACK`,
`ELECTRIC_TRAM_TRACK`. Ordinary `TRAM`/`ELECTRIC_TRAM` modes are intentionally absent.

The user has already demonstrated native train-track connections to current ULR
stations/tram infrastructure in game. That existing functionality is a prerequisite,
not an unresolved general network-transition question. The new profile itself
still needs a driving test through such a connection.

## Installed native code inspected

* `infrastructure/track.zip`: `track/standard/standard_catenary.street_template.lua`
  supplies the supported rail/tram-train modes and native railway shaping limits.
* `track/standard/standard.street.lua`: railway geometry and catenary style keys.
* `infrastructure/street.zip`: `street/tram/tram_new.street_template.lua` is the
  existing ULR Tram baseline; `tram_new.street.lua` supplies the existing finish.
* `gui.zip`: `gui/construction/construction_react_util.tl`,
  `getTrackDefinitions()` creates railway builder definitions from TRACK templates.
  Its native action creation uses `builtin.type.ConstructionAction.TrackEdgeBuilder`.
* `base/tealdef/scripts/builtin.d.tl`: that builder has no documented track-count
  property. `api/tealdef/api/type.d.tl`: StreetTemplate exposes `laneConfigs` and
  `trackDistance`; neither documentation nor native examples prove multi-lane
  TRACK shaping or independent signal placement.

## Visual reuse

`ulr_light_rail.street.lua` uses the native TRACK shaper, standard gauge, embedded
rail height and ULR's existing native tram paving material. Straight pieces repeat
the existing `tram_ribbon.msh` without stretching its UVs; no duplicate meshes or
textures are shipped. Curves/switches use the railway shaper's native rail geometry.
The existing `lightrail_fence.edge` provides both outer fences and already suppresses
matching fences inside parallel strips. Sleeper/girder adapters are empty visual
models; they contain no transport metadata or reservations.

`ulr_rail_models.lua` adapts native tram crossbar meshes to the rail pole convention
with a rigid quarter-turn. After the single-track in-game test confirmed a mast on the track centre, the outer pole adapter moves its foot to the 3 m shoulder and points its arm back towards the wire. Actual native mesh vertices confirm the foot at X=2.85..3.15 m and the arm reaching X=0. Mast vertical scale remains 1. Native railway catenary
generation uses the tram cable material with zero upper-wire separation. Its
contact-wire base is 5.20 m, measured from the median Z of the installed native
tram crossbar endpoint vertices, replacing the incorrect 6.447 m railway default.
The user accepted the pole position before this height-only correction; the pole
adapters, track template and electrical modes are unchanged by this correction. This is
visual configuration, not a change to the electrical transport modes. Contact-wire
alignment, multi-track pole positioning and the zero upper-wire configuration must
be inspected in game, including curves, bridges and tunnels.

The signal icon is generated from the existing ULR track preview using the built-in
image generator. Prompt: preserve the double track, low fences, tram overhead wires,
angle and materials; add two compact native-looking colour-light railway signals
(red/green), no text, transparent background. The original icons are unchanged.

## Confirmed engine restriction and crash correction

The first in-game placement crashed on 10 December 2026 at 12:38:21 UTC:
`StreetShapeFactory.cpp:1116`, `CreateConnectionCtx`, assertion
`(segment.laneConfigs.size())==(1)`, actual `2 != 1`.
The loaded staging profile matched the two-lane test candidate. This is a direct
ULR profile error, not evidence of a conflicting mod. The Lua tests incorrectly
accepted two TRACK lane configurations; they did not exercise the C++ shaper.

The corrected profile contains one centered rail lane of width 6 m, offset 0,
forward=true (the native railway convention), with unchanged electrical modes and
style. Cost/maintenance are now 120/20 per single track, equivalent to 240/40 for
the proposed pair. `trackDistance=6` remains the intended parallel spacing.
No visual/network properties other than the invalid lane arrangement were changed.
The new test explicitly rejects multiple lanes in this TRACK profile. Existing
tram/station resources and original regression tests remain untouched.

**Automatic default double-track construction is not implemented.** Two separate
native segments are required. The installed third-party Parallel Tracks mod uses
post-build proposals, rather than a native builder track-count field. Its code was
inspected for that distinction only; it was not copied and is not a dependency.
Do not treat `trackDistance` as automatic construction of the second track.

## Automated evidence and important boundary

The added tests check resource IDs, TRACK mode, exactly one configured rail lane, 6 m
spacing, native electrical/tram-train modes, reused assets, unscaled masts, menu
adjacency/idempotence, icon dimensions/transparency, and byte-identical preservation
of every original file except the catalogue, packaging list and visible track name.
Original test files are unchanged. Existing native/station and 488 variable-layout
regressions pass, as does the UI validator. Package validation includes native
resource existence, complete dependencies and English/Dutch localization.

**These are configuration checks, not a simulation of the C++ railway builder.**
The rejected two-lane approach cannot provide default double track. The corrected
single-track profile was accepted in game by the user: placement and rail appearance
work. The corrected outer pole placement still requires an in-game check. No STREET
network has been substituted. The requested automatic second segment remains open.

## Required manual TF3 checks before release

1. In a separate test save, enable the updated ULR and open its build menu: ULR Tram
   and ULR Light Rail are adjacent, retain their correct builder actions and have
   distinct icons. Existing ULR Tram geometry/connections work as before.
2. First draw one straight ULR Light Rail section: verify placement no longer hits
   the lane-count assertion. Then test a curve and a separately built parallel track
   at 6 m. Verify both are selectable/connectable and usable by railway vehicles;
   check directionality and native turnouts. The profile does not auto-build a pair.
3. Place native railway signals on **each** track, in both directions. Run controlled
   occupied/free block tests and verify independent reservations. Visual signal
   placement alone is not proof of working railway protection.
4. Inspect the continuous paving, switch/curve finish, outside-only fences, mast bases,
   cable height and absence of railway gantries/raised ballast. Repeat on bridge and
   in tunnel; no tunnel fences or inappropriate above-ground poles should appear.
5. Drive a known rail-capable Light Rail vehicle across an existing tram/rail connection
   onto this new profile and back. Check electrical compatibility, pantograph height,
   depot access and route calculation. Ordinary trams are not a supported test vehicle.
6. Load an existing save with ULR stations and tram track; check existing lines and
   station settings. Station code/API resources were not modified.

No version bump, publication or automatic save migration is included. Once built in
a save, the new rail resource is a dependency; use a test save until validation ends.
