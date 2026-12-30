# Additive UI integration

The core retains the native `GameBar` and `ConstructionListWindow`. It does not replace either root recipe or register a second Construction tool. There is no Undo-specific branch in runtime code.

## Construction bar

In normal and sandbox play, ULR tightens spacing only when it inserts Light Rail into the native Road/Rail group and the resulting group has 3–10 buttons. Both the group and button recipes must still be native. ULR skips this spacing adjustment if another mod has already wrapped either recipe. The adjustment leaves button sizes unchanged.

The Light Rail button follows Rail visibility in the station module editor and module bulldozer. Two scoped style rules target the full `menu.construction.light_rail` ID. Leaving these modes restores the usual construction bar.

A checked descriptor identifies the two native leaf recipes for construction button groups and individual construction buttons. The descriptor is generated from installed game sources, using exported recipe anchors and their source registration order. Runtime installation checks the anchor span and expected callable slots before changing anything.

The group adapter shallow-copies the button descriptor list and inserts Light Rail before the existing Rail entry only when Road and Rail are present. Existing descriptors and unrelated groups remain intact. Any earlier wrapper is called through, including its extra controls. Unrelated button calls pass through unchanged, including references and arguments. Keyboard actions are forwarded to the retained child group.

## Construction categories

The category adapter uses TF3's shared lazy state and construction catalogue helpers. It adds Light Rail when an initializer calls the catalogue helper and returns a construction category list. The catalogue wrapper is scoped to initialization and restored even after an error. The active window keeps its renderer, APIs and categories. The adapter does not use a construction recipe ID or registration offset, so replacement windows using the same helpers can receive the category.

The Light Rail button requests `light_rail` by category ID. The category adapter resolves its current index when opening it. No fixed Light Rail tab number is stored. Availability notifications are translated by category ID while the native notifications remain intact.

The catalogue moves the Light Rail Depot from Rail buildings into Light Rail. The original tram depot stays in its native menu. Light Rail shows a copy of the native depot only if the dedicated depot definition is missing. Both hall entrances belong to one construction. Its five parameters use TF3's native **Configure** action. Layout determines which controls are visible.

## Tools

The Light Rail catalogue has a separate **Tools** tab containing a clone of the
exact existing native ULR fence entry. Placement still uses the native tool; no
placement-engine behaviour changes. Nick confirmed the ULR Tools entry working in
game. The ULR fence entry has been removed from **Rail Tools**; other native tools
remain unchanged. Independent QA passed for the Tools-only catalogue change.
The cloned entry becomes available no earlier than 1925 or its native introduction
year, whichever is later.

Tools lists the ULR fence, **Third Rail**, **Overhead Wires** and railway
signals. The two power tools use the Light Rail Track upgrader. Stations
have their own **Power supply** setting. Signals also remain in Rail.
Automatic discovery looks for `rail_tools`
or `rail_signals`, `ACTION_STREET_TERMINAL_BUILDER` and a `oneWay` or namespaced
`_oneway` parameter, case-insensitively. This matches the observed two native eras
and French/BOStrab samples, but does not guarantee every mod; unrelated waypoints
without that parameter are excluded. Native placement limits are unchanged.
In-game checks confirmed the fence thumbnail. Native signals and BOStrab Signals
revision 3 appeared in Tools and worked when placed from that menu.

## Line manager

The Light Rail filter adds a control next to Tram in the native line manager. A line matches when it serves a built-in or API-registered Light Rail station. ULR lines, assigned vehicles and ULR station groups are excluded when native Tram or Train alone is selected. Combined carrier selections form a union of ULR and ordinary native matches; no selection shows all. Search, capacity and visibility constraints still apply. The adapter retains the existing search, visibility filter and selection controls and applies the Light Rail predicate to both the list and bulk selection. If the required native helpers cannot be wrapped, the adapter skips the filter and logs the reason.

The extracted shared classifier passed independent QA: a Light Rail line serves
a built-in or registered add-on station; a vehicle matches through its assigned
Light Rail line. Classification does not scan the track route or create a separate
native carrier type.

## Overview filters

The implemented UI-only extension retains existing Line Manager controls and adds Light Rail
filtering to the four native Statistics carrier overviews: lines, vehicles,
stations and depots. Stations match their ULR construction, including empty
stations. The Light Rail depot filter recognises both the dedicated Light Rail
Depot and the native tram depot. The native tram depot remains in both Light Rail and Tram statistics filters. Finance is deferred.
Native search, capacity, visibility and sorting remain alongside the carrier
filter; native line counts and bulk selection use the same carrier predicate.
No separate manager or right-panel selectors are added. Developer focused tests
and independent UI/filter/package QA passed. Nick confirmed line filtering in
game: ordinary Tram line 54 appears under Tram but not ULR. The earlier identical
lists contained only ULR lines. Nick confirmed the Vehicles, Stations and Depots
filters working in the active r3 diagnostic build. Its log confirmed that the
unpack range was ignored, returning two values; returning a single boolean directly
avoids passing the `pcall` success flag as the predicate result. This acceptance
applies to the r3 baseline. Nick subsequently confirmed the exclusive carrier
filters in game. Counts,
Select All and refresh still need practical validation.

## Limits and engine coupling

The engine does not expose a public construction-category extension point. The bar integration uses checked native recipe registry entries, and the catalogue integration uses shared TF3 helpers. A bar layout mismatch skips the affected hook and writes a diagnostic. A replacement catalogue using a different state structure or ignoring the native tab-selection event can still be incompatible.

## Diagnostics and verification

Short messages prefixed `[ULR UI]` report hook installation, retained prior wrappers, actual button/category insertion, open requests and ID resolution. Each message category is logged once per UI session. No world scans or every-frame log output are introduced.

`tests/test_ui.lua` covers catalogue and year behaviour. `tests/test_additive_ui.lua` checks foreign controls, reference forwarding, idempotent setup, category shifts, catalogue isolation and helper restoration after errors. If the installed Undo mod is available locally, its real button-wrapper code is exercised in both setup orders; the foreign source is not copied into the mod or developer kit. Engine rendering and input still require in-game verification.
