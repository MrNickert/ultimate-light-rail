# Component Kit v1 — Ultimate Light Rail 1.3.0

For creators of visual station designs. The original component interface requires Core revision 49. Configurable stations using `buildConfigurableStation()` require ULR Core 2.0.0 (revision 83) or later.

Updates and extensions within API v1 remain backward compatible with the documented contract. Breaking changes will use a new API version alongside v1, leaving existing conforming v1 add-ons supported. Read the [compatibility policy](compatibility.md).

## Responsibilities

Creators supply their own mod, construction description, update script and any models replacing the standard appearance. Use `station_menu.lua.getMenuCategory()` to join the shared Light Rail menu. See the [API and example code](station-api-v1.md).

Core supplies the track plan, crossovers, stopping positions, terminals, entrances, stairs, pedestrian routes, structural supports and safety features. Do not copy this logic into an asset mod.

## Configurable station modules

Use the [player-configurable builder](station-api-v1.md#player-configurable-stations) for one to six tracks on a single Surface or Elevated level. The following rules apply to that builder. The original two-track component guide follows below.

- Use `platform`, `canopy` and `shelter` for side platforms. Use `islandPlatform`, `islandCanopy` and `islandShelter` for any physical platform shared by two tracks. Standard layouts with three or more tracks also have shared platforms. Each island role uses the same model profile as the corresponding side role.
- An omitted island role uses Core's placement default. Setting a side shelter or canopy to `false` also disables its omitted island counterpart. Specify an island variant explicitly to override that choice. Supply the same symmetric module under both keys to reuse it. Keep both boarding faces clear.
- Floor and canopy modules declare `moduleLength=20`. Core fills incomplete floor sections unless you allow `scaleLength`. Narrow floor strips need `scaleWidth`. On Surface Through stations with an underpass, Core revision 85 keeps the native stairs and the central 40 m of paving together. Both `buildStation()` and `buildConfigurableStation()` reserve this section even when `scaleLength` and `scaleWidth` are enabled. A 40 m platform uses native paving throughout. On longer platforms, custom paving can continue on either side.
- `stairStripModel` fits an 18 m × 1.3 m Elevated stair strip. A side platform's `terminusHeadModel` fits a Surface head exactly 18 m wide. Other head widths use a length-fitted platform if enabled, or the standard head. Canopies repeat in whole 20 m sections.
- Benches, bins and lights share the same component keys across platforms. The variable builder has no tree, planter or entrance-bench positions. Kits can contain `trees`, `planters` and `benches.entranceModel` without placing those models.

## Multi-level designs

Assign a separate `design` to each layer using the [multi-level API](multi-level-stations.md). Surface and elevated levels accept the component kits below. The underground hall has fixed structural geometry. Its bench and ticket-machine models can be replaced through the [underground asset roles](station-api-v1.md#asset-roles).

## Three choices per component

| Value | Meaning |
| --- | --- |
| Omitted or `"default"` | Context-dependent standard component |
| `false` | Omit an optional component |
| `{model="my_mod::/model.mdl"}` | Use a custom model at the fixed positions |

`platform` and `canopy` also require `moduleLength=20`. A platform cannot be omitted. `true`, bare model strings, callbacks and custom positioning fields are not supported.

```lua
design={apiVersion=1,id="my_station",components={
 platform={model="my_mod::/platform20.mdl",moduleLength=20},
 canopy={model="my_mod::/roof20.mdl",moduleLength=20},
 shelter=false, trees=false, planters=false,
 benches="default", bins="default", lights="default",
}}
```

## Components

| Key | Placement |
| --- | --- |
| `platform` | Straight 20m platform sections outside fixed stair and infill sections |
| `shelter` | Fixed shelter positions; elevated stations provide positions for a custom shelter |
| `canopy` | 20m canopy modules, both surface and elevated |
| `trees` | Surface terminus forecourt or elevated entrance plaza |
| `planters` | The same fixed plazas |
| `benches` | Platform benches and the elevated entrance bench |
| `bins` | Fixed platform bin positions |
| `lights` | Fixed platform light positions |

A custom bench can optionally specify `entranceModel="my_mod::/entrance_bench.mdl"` for a separate elevated entrance model. Without it, the entrance uses the same custom bench model.

`trees=false` also removes tree beds; a custom tree retains the bed. `planters=false` also removes associated shrubs; a custom planter retains those shrubs and must fit them. Catenary, safety fences, structural pillars and canopy supports remain core-owned.

Defaults depend on context: surface stations have no canopy by default; elevated stations do. Choose an explicit canopy model table for a surface canopy. Selecting a component does not create new positions: a surface through station, for example, has no terminus forecourt for trees.

## Required 20m modules

Ordinary straight platform and canopy models are exactly **20m long**. `moduleLength=20` is the creator's declaration. The API does not measure external meshes automatically. By default, the core repeats custom models unscaled in the boarding area, and uses its standard visuals for the remaining pieces.

Set `scaleLength=true` independently on a custom `platform` or `canopy` to also fit that model to shorter sections and elevated approach/end sections. This permits local X scaling only. A surface Terminus head uses the platform model rotated 90° and shortened to 18m along local X. The core repeats whole modules where possible and may distribute a short remainder across the last two pieces.

For platforms, add `scaleWidth=true` alongside `scaleLength=true` to allow local Y scaling as well. The core can then fit the same platform model around elevated stair openings and across the elevated Terminus head. The narrowest fitted strip is 1.3m wide. Platform height and the walking plane stay fixed. A plain, repeatable deck is best suited to automatic fitting. A model with baked-in tactile strips or thick edging may suit only the full-width pieces.

Two optional qualified model IDs on `platform` take precedence over automatic fitting. Both have their origin at track/deck height and a walking floor at local z=0.25m.

| Field | Footprint and placement |
| --- | --- |
| `stairStripModel` | Elevated only. x=0..18m, y=−0.65..0.65m. The same strip is used on each side of each 2.4m-wide stair opening. |
| `terminusHeadModel` | Surface x=0..5m, y=−9..9m. Elevated x=0..4m, y=−4..4m, between the side platforms. One model per Terminus, supplied by the design for that placement. |

When a fit is disallowed and there is no override, ULR uses its standard infill. Surface Through stations with an underpass keep the complete native 40 m section regardless of scaling permissions. Core owns stairs, supports, pedestrian routes and clearances. Canopies can span above the elevated stairs at the normal roof height. Keep supports and other low-hanging decoration clear of stair openings. Match seams between pieces and keep boarding-edge markings beside the track.

The supplied reference wrappers use native 40m visuals internally at half length. Independently authored 20m assets do not need this internal scaling.

## Model dimensions

| Component | Local model space |
| --- | --- |
| Platform | x=0..20m, y=-2.5..2.5m; walking floor z=0.25m; origin at track/deck level |
| Canopy | x=0..20m; reference width approximately 5.29m; roof z=3.1499..4.385m above the platform floor; origin at platform floor |
| Canopy supports | Supplied by the core; do not include fixed columns in the roof model |
| Shelter | Follow the origin and safe envelope of native `small_new.mdl` |
| Trees, planters, furniture | Follow reference poses and scales; no custom placement coordinates |

A reference roof may extend a few centimetres beyond its nominal length. Keep stairs, walking space, contact wires and canopy beams clear. Use appropriate colliders. Do not add transport providers, terminals or additional pedestrian/vehicle lanes to models.

## Fixed boundaries

- Two platform tracks for `buildStation()` and each interchange layer. All builders offer lengths of 40/60/80/100/120 m.
- Platform width 5m; walking floor 0.25m above local track/deck level.
- Fixed entrance, stair, underpass and route positions.
- Fully fixed underground hall: components may only be omitted or `"default"`. Custom models and `false` are rejected.

Core owns the platform height, track coordinates and stair positions. The configurable builder lets the player choose among Core profiles.

## Availability

Set introduction and retirement years in your construction description. Bundled stations and examples use 1925, matching the modern native tram track. API v1 does not restrict third-party station dates.

## Supplying and testing a mod

```text
my_station_mod/
  mod.json
  _metadata/modinfo.json
  content/
    station.con.lua
    station.script.lua
    platform20.mdl
    roof20.mdl
    ... custom meshes, materials and textures
```

Use your own mod ID and namespace. Declare the [minimum Core revision for your chosen features](station-api-v1.md#dependency). Test menu discovery, short and long stations, through and terminus layouts, stair clearance, street and track connections, boarding, crossovers and save/reload with both mods enabled. A valid schema does not prove that an arbitrary external model fits in the engine.
