# Validation status — release 1.3.0

## Current UI work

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
Its station filter includes empty ULR constructions; its depot filter
uses the shared native tram depot already in the catalogue. Finance is deferred.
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

- 72 functional station cases are compared with recorded reference outputs; routing, terminals and other non-visual build data remain unchanged.
- 27 fixed underground/internal layouts also have complete-output comparisons.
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
