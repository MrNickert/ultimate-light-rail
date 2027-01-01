# API compatibility policy

**Ultimate Light Rail · Station API v1 and v2**

## Our commitment to add-on creators

Updates and extensions within API v1 will remain backward compatible with its documented public contract. An add-on that follows that contract will continue to work with API v1 without requiring a rewrite whenever Ultimate Light Rail is updated.

New features within v1 will be additive: new optional capabilities may be introduced, but existing documented calls, valid inputs and their documented meaning will remain supported. A new optional setting will not become a requirement for existing v1 callers.

If a feature requires a breaking change, it will be introduced in a new, explicitly versioned API, for example `station_api_v2.lua` with `apiVersion=2`. API v1 will remain available and supported alongside it. Existing add-ons will not be switched to the new contract automatically or forced to migrate to use a core update. API v1 will not be silently repurposed or replaced.

## What the public v1 contract covers

- The `station_api_v1.lua` module and its documented methods, including `buildStation`, `buildInterchange`, `getContract`, `getDefaultKit`, `getDefaultDesign` and `getMenuCategory`.
- The lightweight `station_menu.lua.getMenuCategory` helper and registration in the shared Light Rail menu.
- The optional `getConfigurableStationParams()` and `buildConfigurableStation()` route for player-configurable Surface and Elevated stations using component kits.
- Documented station fields, accepted values, component choices and supported asset roles.
- The documented 20m module interface, reference profiles and fixed layout responsibilities.
- The documented handling of optional fields and independent caller-owned tables.

This includes both supported design forms, `components` and `assets`. Existing valid v1 designs remain supported when new features are added.

## Choosing a layout without changing saved stations

Station API v2 is a separate fixed-building contract. Existing `buildFixedStation()` and `describeLayout()` calls without `layout` retain the original two-track geometry and terminal order. Existing v1 `buildStation()`, `buildInterchange()` and `getContract()` calls retain their original meaning.

Use a new construction resource ID to opt into either API's variable track profiles. Even a two-track profile can change the approach geometry. The configurable v1 route uses one Surface or Elevated level. In v2, each Ground and Elevated level can independently select a Core layout with one to six tracks. Original two-track levels can share that station. Underground levels always retain two tracks. Keep terminal assignments stable in level order 0, +1, −1, −2, −3, −4 and then ascending track number. Keep the existing IDs and scripts available for saved stations and their assigned lines.

## Version numbers and dependencies

The core's release number, numeric mod revision and station API version have different purposes. A newer core release does not by itself require a new API version or an add-on rewrite.

Use `revisionMin` to require the first core revision containing the features your add-on uses. The 1.0.0 developer kit requires revision 49. `revisionMax=-1` leaves later compatible core revisions available. When opting into a new v1 feature, increase the minimum revision only if that feature requires it. State the required minimum in your add-on documentation. The numeric level and v1 multi-level builder require Core revision 78. Set `revisionMin=83` for `buildConfigurableStation()` in v1 or `layer.layout` in v2. Original profiles keep their existing requirements.

Set `revisionMin=140` for any v2 layer that declares [`cargoTracks`](station-api-v2.md#freight-tracks), even an empty array. Omitting the field keeps every track on that level in passenger service. Core does not automatically convert existing stations to freight. Keep each track’s service and terminal assignment stable for saved lines. Give a different service split a new construction resource ID and retain the original construction and script for existing saves.

## Scope of the promise

Compatibility concerns documented API behaviour and model interfaces; it does not freeze every visual detail of the standard kit. Standard decorations and implementation details may receive fixes or improvements while preserving the v1 contract and reference profiles. Use explicit custom component models when a design needs its own fixed appearance.

Internal builders, generated GUI recipes, native engine hooks and undocumented implementation details are not extension points. Add-ons should call the public API instead of importing or modifying them. Engine updates, other UI-replacement mods and invalid external model geometry require their own testing; they are distinct from an intentional breaking change to the public station API.

## Verification

Core changes are checked against station-output regressions, public API validation, component layout tests and independent example consumers. Add-on creators should also test their own models and colliders in the game. These checks support the compatibility commitment; they do not replace it.
