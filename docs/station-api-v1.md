# Station API v1 — Ultimate Light Rail

Station API v1 supports passenger stations only. Core introduced the built-in Cargo and Combined stations in revision 84. The API exposes no freight terminal or cargo track settings.

The public API builds tram-based passenger stations. `buildStation()` builds one station at one level. [`buildInterchange()`](multi-level-stations.md) builds one station with multiple connected levels. The core owns geometry, the transport network, terminals, entrances and pedestrian routes; a design supplies visual components.

## Compatibility commitment

Updates and extensions within API v1 remain backward compatible with its documented public contract. Existing conforming v1 add-ons will continue to work without being rewritten for each core update. New v1 features are additive and optional for existing callers.

If a breaking change is necessary, it will be introduced in a new, explicitly versioned API alongside v1. The v1 module and contract will remain available and supported. Existing callers will not be silently switched to new behaviour or forced to migrate. Core release versions and API versions are independent. See the [compatibility policy](compatibility.md) for the complete commitment and scope.

## Dependency

Include this in your own `mod.json`:

```json
"dependencies": [{
  "mod": {"modId": "mrnickert_ultimate_metro", "revisionMin": 49, "revisionMax": -1},
  "modInfo": {"displayName": "Ultimate Light Rail"},
  "loadBefore": true,
  "optional": false
}]
```

Use `revisionMin=78` if your add-on uses `level`, `buildInterchange()` or the underground asset roles. The minimum revision identifies the required feature set; it is not an API version. Leaving `revisionMax=-1` allows later compatible core revisions.

## Construction description and shared menu

Use the lightweight menu helper in your `.con.lua`; it does not load station builders:

```lua
local menu = require "mrnickert_ultimate_metro::/station_menu.lua"
function data()
 return {
  availability={yearFrom=1925,yearTo=0},
  description={name="My Light Rail Station",description="My station design.",
   icon="my_mod::/station.tga"},
  menuCategory=menu.getMenuCategory(1100),
  params={},
  updateScript={fileName="my_mod::/station.script@updateFn"},
 }
end
```

`getMenuCategory(order)` returns a fresh table with the shared `ulr_stations` category and the `passenger` and `station` filters. `order` is optional, defaults to 1000 and must be a nonnegative integer. The same helper is available as `station_api_v1.getMenuCategory`. Prefer the lightweight module in resource descriptions. The menu recognises the category regardless of your mod ID; do not modify the core. Calling `buildStation()` alone does not register a menu item.

Availability belongs to the construction description, not to `buildStation`. Bundled stations and examples use 1925 to match the native modern tram track. Creators choose their own `yearFrom` and `yearTo`; the API does not impose an introduction year on third-party designs.

## Player-configurable stations

Use a **new construction ID** for a modular station where the player chooses the layout. The creator supplies a component kit. Core generates the tracks, platforms, approaches, stops, waiting lanes, access and structural supports. This route accepts a single Surface or Elevated station. Existing `buildStation()` and `buildInterchange()` calls keep their two-track profiles, including all underground levels.

For `buildConfigurableStation()`, set `revisionMin` to `83` (ULR Core 2.0.0). The v1 Layout Explorer covers Ground (0) and Elevated (+1) on this route. Use `buildStation()` or `buildInterchange()` for underground designs. The older dependency examples above cover existing calls only. The [in-game check](variable-station-core.md#validation) covered the modular example's roofs and native editing.

1. In the construction description, use `menu.getConfigurableStationParams(capabilities)` for `params` and keep `menu.getMenuCategory()`. The helper returns a fresh table. It is also available on the v1 API.
2. In the update script, forward the engine arguments to `station.buildConfigurableStation(spec, capture, params)`. Use the same capability settings in both files. Omitting them in both enables all supported layouts.

The [native Configure action](station-reconfiguration.md) is available for player-owned, slotless stations in `ulr_stations` when both `ulrPlacement` and `ulrTrackCount` have `postConstructionModifiable=true`. Keep both helper-generated flags to allow edits after placement. TF3 checks each replacement against the surrounding infrastructure.

```lua
local capabilities = {maxTracks=4, islandPlatforms=true, multipleConnections=true}
local spec = {
  apiVersion=1, capabilities=capabilities,
  design={apiVersion=1, id="city", components={
    platform={model="my_mod::/side.mdl", moduleLength=20},
    islandPlatform={model="my_mod::/island.mdl", moduleLength=20},
    islandShelter=false,
  }},
}
-- Inside updateFn
return station.buildConfigurableStation(spec, capture, params)
```

Only `apiVersion=1` is required. Omit `design` for standard architecture. A supplied design requires `apiVersion=1`, a lowercase identifier and `components`. Use the existing two-track builder for `assets`. See [module fitting and island variants](asset-kit-v1.md#configurable-station-modules).

| Capability | Default | Effect |
| --- | --- | --- |
| `maxTracks` | `6` | Integer from 1 to 6. The player starts with two tracks, or one when capped at one. |
| `islandPlatforms` | `true` | Enables the alternative island arrangement from two tracks. Standard layouts with three or more tracks also include shared platforms. |
| `multipleConnections` | `true` | Allows up to two groups at four tracks and three groups at five or six. Otherwise each active end has one group. |

The player chooses the operation, length (40–120 m in 20 m steps), connections, fences and applicable access options. The helper uses `ulrPlacement` index 1 for Surface and 2 for Elevated. Use that index if you select a different kit per placement. Leave the other menu indices to Core. Do not mix in legacy placement, depth or layer fields. A single through track runs one way unless the player enables Turnback. Each track gets a separate terminal even when two tracks share an island.

Use the paired files in the repository's `examples/modular_tracks/` as a starting point. Verify stair openings, boarding on both sides of islands, approach clearances and saved line assignments in TF3 before distribution.

## Two-track update script

```lua
local station = require "mrnickert_ultimate_metro::/station_api_v1.lua"
function data()
 return {updateFn=function(capture,params)
  return station.buildStation({
   apiVersion=1, placement="surface", stationType="through",
   platformLength=80, platformTracks=2, fence=true,
   design={apiVersion=1,id="my_design",components={
    platform={model="my_mod::/platform20.mdl",moduleLength=20},
    canopy={model="my_mod::/roof20.mdl",moduleLength=20},
    shelter=false, trees=false, planters=false,
   }},
  },capture,params)
 end}
end
```

The return value is directly usable as the construction update result. `capture` and `params` are optional tables; the API does not mutate caller-owned tables.

## Station fields for buildStation

| Field | Contract |
| --- | --- |
| `apiVersion` | Required; exactly 1 |
| `placement` | `surface`, `underground` or `elevated`. Required unless `level` is supplied. |
| `level` | Optional logical level `-4` through `1`. When combined with legacy placement/depth fields, their values must agree. |
| `stationType` | Required: `through`, `terminus` |
| `platformLength` | Required: 40, 60, 80, 100 or 120 metres |
| `platformTracks` | Optional, defaults to 2; only 2 is accepted |
| `fence` | Optional boolean; defaults to true, effectively false underground |
| `turnback` | Optional boolean for through stations. Defaults to false. |
| `undergroundLevel` | Optional integer for underground stations: `-1`, `-2`, `-3` or `-4`. Defaults to `-1`. |
| `design` | Optional; omitting it uses the standard kit |

A terminus includes one crossover. A through station adds two crossovers when Turnback is enabled. Locations are named values, not menu indices. Unknown fields and invalid values produce an API error.

## Logical levels

| Level | Placement | Track height |
| --- | --- | --- |
| `-4` | Underground | −72 m |
| `-3` | Underground | −54 m |
| `-2` | Underground | −36 m |
| `-1` | Underground | −18 m |
| `0` | Surface | 0 m |
| `1` | Elevated | +12 m |

The core resolves track height. Legacy `placement` and `undergroundLevel` calls remain valid, including the default of −18 m when an underground depth is omitted. The numeric `level` field and the [multi-level builder](multi-level-stations.md) require core revision 78 or later.

## Placement snapping

The core applies the same road snapping to built-in and add-on stations. Surface through stations align along the platform side, and surface termini align at the end plaza. Elevated stations use their street entrance. The track ends remain available for connecting tram track after placement.

## Designs and helpers

A design contains `apiVersion=1`, a lowercase `id` and exactly one of `components` or `assets`. Prefer `components` for new designs. The [component guide](asset-kit-v1.md) covers longitudinal fitting, opt-in width fitting for platforms, and overrides for elevated stair strips and Terminus heads.

On Surface Through stations with an underpass, Core revision 85 keeps the native stairs and the central 40 m of paving together. Both `buildStation()` and `buildConfigurableStation()` reserve this section even when `scaleLength` and `scaleWidth` are enabled. A 40 m platform uses native paving throughout. On longer platforms, custom paving can continue on either side.

- `getContract()`: module length, platform dimensions, supported components, logical levels and fixed layout responsibilities.
- `getDefaultKit()`: fresh context-dependent default selections.
- `getDefaultKit(placement)`: the concrete standard surface/elevated kit; an empty component kit for the fixed underground hall.
- `getDefaultDesign()`: a fresh standard configuration using asset roles.

Model references are mod-qualified: `my_mod::/model.mdl` or a native `::/model.mdl`. Do not supply callbacks, custom transforms or transport metadata in a design.

## Asset roles

As an alternative to components, `assets` supports replacement of these roles. Missing roles retain their standard model. The core preserves all transforms, including scaling; use this form for visual replacements matching the exact reference profile.

| Role | Reference model, prefixed with `mrnickert_ultimate_metro::/` unless stated otherwise |
| --- | --- |
| `platformSurface` | `surface_platform.mdl` |
| `headSurface` | `surface_head_tile.mdl` |
| `shelter` | native `::/stations/street/small_stops/small_new.mdl` |
| `elevatedRoof` | `elevated_platform_roof.mdl` |
| `elevatedEntranceBench` | `elevated_entrance.mdl` |
| `entrancePaving` | `elevated_paving.mdl` |
| `undergroundBench` | native `::/assets/buildings/res/grd_frn/bench_c_metal.mdl` (underground only) |
| `undergroundTicketMachine` | native `::/assets/stations/street/tickets_era_c_1.mdl` (underground only) |

A role applies only where the builder places that model. The platform role uses local x=0..40m, y=-2.5..2.5m with its reference floor around z=1.1m before core transforms. The terminus forecourt uses x=-5..0m, y=-5..5m. The entrance pavement is a local 3×3m plane at z=0. Preserve the origin, clearance and complete reference profile. Use `components` for 20m modules and opt-in fitting.

## Boundaries

`buildStation()` and each `buildInterchange()` layer support exactly two tracks. Only `buildConfigurableStation()` offers a variable track count. Core controls platform width and floor height, entrances, stairs and supported lengths. The underground hall is a fixed assembly. The API validates schemas and model paths. Creators must check external meshes and colliders in the game.

These fixed model interfaces and supported public calls are covered by the compatibility policy. Internal builder modules and generated UI recipes are not public extension points. Bug fixes and improvements must preserve the documented v1 contract; changes that cannot do so require a new API version.

The core sets each terminal capacity to 35 waiting passengers per 20 m of platform length from revision 66. Existing API v1 station specifications use the new capacity when built.

The core converts `undergroundLevel` to a track depth of −18, −36, −54 or −72 m. The entrance stays at street level. The option applies to single through and terminus stations. Existing callers may omit it to keep the original depth.

## Turnback for buildStation

With core revision 58 or later, pass `turnback = true` for a through station at any placement. This adds a 30 m scissors crossover at each end while retaining both external connections. The option defaults to false. Use a vehicle that fits the platform when reversing, and select terminals or waypoints if the line needs a specific track.
