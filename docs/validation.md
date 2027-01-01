# Validation status — 2.5.0 · revision 140

## Revision 140 — Fixed v2 stations

In-game acceptance is pending. Place a passenger-only v2 station with the field omitted, a freight station and a mixed station with freight on a shared platform. Check boarding, loading, unloading, street access, transfers and stop assignments after saving and reloading. Check the built-in Cargo and Combined stations as controls.

Build Double from and towards a v2 station on level and elevated approaches. Check both rails, the snap indicator, the visible height at the join and a running tram separately. Compare the same connection on a standard ULR station. A working line alone does not establish a visually level join.

## Revision 138 — Model detail

Revision 138 adjusts the levels of detail for four models flagged by Mod Hub. Run `python scripts/check_model_lods.py` with Teal 0.24.8 or Lua 5.4, then repeat Mod Hub validation to confirm the remaining warnings. The new warning count is pending.

## Revision 137 — Light Rail Depot

Only the Light Rail hall requests the native `TRAM_TRACK` and `ELECTRIC_TRAM_TRACK` modes. TF3 determines vehicle compatibility. Compare a street-only tram and a rail-compatible tram at each hall, including in the combined layout.

The owner reported success in revision 137 and confirmed the Light Rail hall purchase list. The Mod Hub screenshot showed 22 warnings, including four for oversized levels of detail. For regression checks, use a separate save. Check the Light Rail menu from 1940, the thumbnail and preview, and the original tram depot in its native menu. Place all three layouts. Verify that each available entrance can dispatch and receive trams on a connected route.

Use an empty, disconnected depot for layout changes. Open **Configure**, change the layout and inspect the resulting halls and entrances. Check each hall's siding count, the Light Rail power supply and the rear road. Reopen **Configure** and reload the save to verify that the selections and physical layout agree. Preservation of vehicles and connected routes during layout changes is unverified.

## Revision 135 — Station approaches and icons

The station supplies a sloped gravel bed and a continuous third rail along
the final 10 m of the approach. Both visual models use a `NONE` collider
to address the red hover indicator at a valid connection point.

The owner connected track and accepted the transition in the layout tested
with R11. The owner also accepted the toolbar and line filter icons in variant B.
These observations cover the preview builds and the inspected layout only.
Check the hover indicator before clicking and verify both tracks after building
on the final candidate. Confirm the transition and supports at other entrances
and reload an existing station. A previous validation run reported seven
warnings for native textures. This evidence covers the station approach and icons only.

## Revision 131 — Station connections

Version 2.3.1 was uploaded to mod.io. Its Double connection update retained
the third rail on the last 10 m of the station approach and omitted the extra
raised bed. That approach could show a step or gaps beneath the supports.

## Revision 123 — Third rail

The owner accepted the station visuals in the layouts inspected on Surface
(revision 121), Elevated (122) and Underground (123). The Underground check
covered the tunnel approach, crossover, centre plinth and supports. The TF3
session log confirmed revision 123 for that check. See the [station checklist](station-third-rail-s02.md)
for the wider test matrix. Mod Hub validation of the release candidate is pending.

- **Connected stations.** TF3 has rejected changes in Configure after track
  was attached, including settings unrelated to power supply. Choose the
  power supply before connecting track. This issue remains open.
- **Parallel connections.** Double placement uses two commands. Check both
  tracks at the join and test vehicle routing separately. The [builder limits](native-single-double-builder.md)
  still apply. The station visual checks do not establish that both tracks connect.

## Revision 94 — Light Rail bridge decks

The owner tested the 4 m profile on revision 93 before packaging revision 94. The curved bridge decks appeared continuous. The owner also tested a level crossing and switches and confirmed that the native upgrade tool converted older track. These observations cover the layouts tested. Check mast support on other bridge types and run Mod Hub validation on the final package.

## Revision 93 — Construction bar

In normal and sandbox play, compare the Road/Rail group width before and after adding Light Rail. Click the left and right sides of the bulldozer button, then both edges of Road and Air. Each click should activate only the intended tool. In-game verification is pending.

## Revision 92 — Underground Interchange walking routes

The owner accepted Plaza and confirmed the routes in the Alt+F overlay. The active build path was not independently verified. No pedestrians were directly observed crossing without using a train. Mod Hub validation for revision 92 is pending. See the [remaining checks](#plaza-and-central-hall-shortcuts).

## Revision 90 — Surface stations and editing

The owner accepted the Surface passenger station designs, night lighting and revised Configure panel in TF3 during revision 90 testing. The owner also confirmed the construction button fix in build R6. The owner uploaded revision 90 to mod.io.

## Revision 89 — Filters and distant entrance models

Plaza and Central Hall now use simpler models when viewed from a distance. The close-up models are unchanged. Light Rail filtering uses the native `filterLineCarriers` function and no longer calls the deprecated `line_util.filterLine` function.

Plaza switches to its distant model at 180 m and Central Hall at 230 m. Both distant models extend to 1,500 m.

The owner confirmed the Light Rail and Tram filters and the entrance model transitions in TF3 on revision 89. Mod Hub reported zero errors and five warnings, all related to base-game texture references.

## Revision 88 — Underground Interchange glass textures

The Compact, Plaza and Central Hall entrances now use two shared 64 × 64 glass textures. This resolves six Mod Hub validation errors while keeping the glass material settings unchanged. Station layouts, pedestrian routes and both Station APIs are unchanged.

Mod Hub reported zero errors and eight warnings. Five refer to texture formats in the base game, two concern the mesh size at the lowest level of detail for Plaza and Central Hall, and one flags the deprecated `line_util.filterLine` function.

## Pedestrian access

In revision 87, the owner confirmed pedestrian access from both parallel streets on four- and six-track Surface stations with underpasses and level crossings. The in-game checks also passed for Terminus, standalone Elevated stations, Arcspan and saving and reloading.

## Underground Interchange entrances

QA simulated 240 Underground Interchange configurations. In game on 86c, the owner confirmed that grass no longer showed through the entrance and that pedestrian connections worked. A slightly jagged sidewalk edge was accepted. This check did not cover every entrance change or save and reload combination.

### Plaza and Central Hall shortcuts

Automated checks passed for 240 layouts, obstacle clearance at both levels of detail and 198 stair samples. Whether pedestrians use the shortcuts in game remains unverified.

Connect streets on opposite sides so that walking through the entrance shortens a trip between two buildings. Follow pedestrians who neither board nor leave a train.

- **Plaza** — Check all four street links. Follow both straight paths and verify that pedestrians clear the matching 16 m planters.
- **Central Hall** — Check all eight street links. Follow the diagonals to the ring around the fountain. Verify that pedestrians stay clear of the fountain and other obstacles and that passengers can take the branches to the stairs.
- **Both entrances** — Follow passengers from the street to the platforms and back to confirm that platform access still works.

## Surface underpass stairs

The owner confirmed visible stairs in Arcspan revision 8 with Core 85-R1. Simulations covered 20 Arcspan configurations and 30 configurable v1 layouts. Surface Through underpasses used the complete native assembly with no extra platform floor over the openings. The simulations found no change to passenger routes. The in-game confirmation covers stair visibility in Arcspan only.

## Cargo, Combined and platform furniture

- In the initial cargo prototype, the owner confirmed loading and unloading on Surface, Elevated and Underground. This test predates the final configurators.
- In revision 84 testing, the owner accepted the Cargo platform appearance and the corrected Combined track count. Two tracks with one cargo track produced one passenger track and one cargo track.
- The 359 simulated Cargo and Combined cases passed, including furniture checks on variable Surface and Elevated platforms. Visual confirmation remains open for passenger platforms in variable passenger and Combined stations. Check shelter and furniture placement along the platform at both heights and confirm cargo faces retain their freight finish.
- In-game checks still needed on the final build include passenger and freight routing at the same Combined station, loading and unloading after reconfiguration, and [save and reload checks](station-reconfiguration.md#remaining-checks). Verify an existing passenger save separately.

## Earlier UI checks

The new Light Rail **Tools** tab clones the existing native ULR fence entry;
native placement is unchanged. Nick confirmed ULR Tools working in game. The ULR
fence entry is now removed from **Rail Tools**, with other native tools preserved;
independent QA passed for that catalogue change.

Independent QA verified the extracted shared classifier: lines serve built-in
or registered add-on ULR stations, and vehicles match through assigned ULR lines.
It does not scan track routes or introduce an independent carrier type.

The extension to existing manager controls and all four native Statistics carrier
overviews is implemented; Developer focused tests and final independent
UI/filter/package QA passed. Nick confirmed line filtering in game: ordinary Tram
line 54 appears under Tram but not ULR; the earlier identical lists contained only
ULR lines. Nick confirmed Vehicles, Stations and Depots filtering in the active r3
diagnostic build. Its log recorded `first=true second=false count=2`: the unpack
range was ignored. The predicate now returns one boolean directly, avoiding the
`pcall` success flag. In-game acceptance covers r3; source diagnostic removal is
separate. Nick subsequently confirmed the exclusive carrier filters in game.
Tools-only catalogue code passed QA, but removal from Rail Tools is not
yet confirmed in game.
Automated passes do not prove engine acceptance. Counts,
Select All and refresh still need practical validation.
Its station filter includes empty ULR constructions. The depot filter originally
matched the shared native tram depot. Revision 136 adds the Light Rail Depot. Finance is deferred.
The new carrier rule excludes ULR lines, their assigned vehicles and ULR station
groups from native Tram or Train alone. Combined selections form a union; no
selection shows all. Shared tram depots remain in both ULR and native Tram
statistics filters. The ULR line classification rule is unchanged; Nick confirmed
these carrier semantics in game.

Tools now lists the fence with a dedicated icon, followed by railway signals;
signals remain available in Rail. The automatic signal heuristic matches observed
native eras and French/BOStrab samples, not every possible mod. Native placement
limits are unchanged. In build `20261214-ulr-tools-signals-test`, Nick confirmed
the fence thumbnail and visibility of native signals and BOStrab Signals
revision 3 in **Light Rail > Tools**. He also confirmed that both could be
placed from this menu and worked in game.
Earlier results below do not validate this new extension.

For the current UI test build, check:

- After the catalogue change, confirm ULR fence visibility only in Tools and
  continued isolation from vanilla track.
- All four Statistics overviews, combining ULR with native filters and search.
- Line rename/delete and vehicle reassignment for both tram and rail lines;
  native counts and Select All must follow the displayed filter.

Chinese font rendering remains unconfirmed in game.

## Automated checks

Run `python scripts/test_station_contract.py` to compare raw station output
with the released v2.3.2 reference (revision 135, commit `c263dba`) in
`tests/fixtures/stations-2.3.2.json`. All 72 cases have a full comparison
and a functional comparison. The latter excludes only `sub.models`. Both
retain snap and terrain data. Separate checks cover construction and
maintenance costs, capacity, terminal references and passenger access.

For a mismatch, use the reported case ID (placement, type, length and
fence setting, or a defaults or legacy case) to compare the affected output
with the release. If only `full` differs, inspect the models. If `functional`
differs, check the station data, including connections and terrain. Investigate
the cause before considering a reference change. Never regenerate fixtures
just to clear a failure. Keep the 0.14.2 and 0.16.0 references archived.

- Surface platform crossings are checked across all five platform lengths and both fence and Turnback settings. Both crossings connect to each platform.
- Native resources, mesh buffers, platform/canopy coverage, fixed stairs, clear pole zones, fences and all supported lengths are checked.
- Bundled and example station descriptions are checked against the public track introduction year, 1925.
- API validation, default selections, model replacement and unchanged caller-owned tables are tested.
- GUI tests cover one combined catalogue, depot eras, external category discovery, repeat construction without loss or duplication, resource `data()` and both UI replacements.
- Stylesheet functions execute with test dependencies; global animation names and references are checked. The construction window is tested without an active Construction tool.
- Packaging validates runtime file lists, local resource references, translations, the transparent icon, ZIP contents and CRC.

These checks support the [API v1 compatibility commitment](compatibility.md). They do not make undocumented internals part of the public contract.

The line-filter tests cover callable engine bindings, station and add-on recognition, the existing carrier filters and the read-only API fallback. They verify that the line list and bulk selection use the same predicate.

The public multi-level API has a separate test suite for numeric levels, the independent SDK example, per-layer designs, connected terminals and correct track ends. The mixed six-level stack is covered by generated-network checks. See [multi-level validation status](multi-level-stations.md#validation-status) for the limits of that evidence.

## In-game confirmation by the user

All three station locations have been placed and confirmed working. All platform lengths have been placed for visual inspection. Testing includes boarding/alighting, native connections, reversing, multiple lines/vehicles, crossing movements and save/reload. Independent component examples have been placed at 40m/80m with and without roofs; boarding and crossovers were confirmed for two variants.

The surface through station with crossings was confirmed in-game by the user. The user also confirmed the new station snapping and the fixed Interchange street entrance.

The dedicated Light Rail button, compact icon and combined catalogue containing the tram depot, track and station have been confirmed in-game. The user also confirmed the Light Rail line filter and its 18 px icon on Windows with revision 73.

The fixed two-layer interchange was tested in-game, including a passenger transfer. The four-layer prototype was placed and connected to working lines at all four depths. Its generated pedestrian network passed all 56 directed inter-platform checks. The configurable station settings were confirmed in-game. Automated tests cover one to four layers, all adjacent angle pairs and mixed platform lengths. The final upload candidate still needs Mod Hub validation and a visual check of the tile and settings.

## Scope

The integrated 1.0.0 core has been used to build a working light rail line in an existing save, as confirmed by the user.

The introduction-year adjustment still needs an in-game boundary check: the bundled stations and track should be unavailable in 1924 and available in 1925. The native depot keeps its own availability. Existing stations are not removed when a construction introduction year changes.

Not every combination of length, vehicle and external model has been tested individually in the engine. Automated checks do not replace that practical testing. Overlong vehicles can block terminus crossovers. External colliders can block pedestrian routes. Other UI-replacement mods and future game updates require separate checks.
