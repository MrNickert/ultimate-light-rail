# Station API v2

Station API v2 supports fixed passenger, freight and mixed stations. Passenger service is the default. To assign freight tracks, use [`cargoTracks`](#freight-tracks) and require Core 2.5.0 or later (`revisionMin=140`).

Station API v2 builds a fixed station from external architecture and standard Ultimate Light Rail track profiles. An asset mod supplies the building, level frames, entrances and passenger paths. The original profiles require platform walking lines. A Ground or Elevated layer with `layout` can derive them automatically. ULR creates the vehicle network, track visuals, turnback switches, terminal references, platform capacity and links to the public street network. Station API v1 remains the entry point for modular stations.

## Entry points

Import `mrnickert_ultimate_metro::/station_api_v2.lua`.

- `buildFixedStation(spec, capture, params)` returns a TF3 construction result with one station. Forward the construction update arguments for the engine callback signature. The layout is taken entirely from `spec`.
- `describeLayout(layers)` returns the resolved rail and platform geometry in station coordinates. It accepts the same layer array as the builder and requires no models or access description.

Give each fixed layout its own construction resource and declare an empty `params = {}` in its construction description. Use `station_menu.lua.getMenuCategory()` to place it in the shared Light Rail menu. The player can still position and rotate the whole construction. Set `revisionMin` to the earliest numeric Core revision supporting the features you use.

## Fixed layouts with one to six tracks

For a new construction, select an existing Core profile with `layer.layout`. The creator fixes the entire layout. Keep the construction's `params={}` empty. Use a new construction ID even for an explicit two-track layout, since the variable planner can change the approaches. For `layer.layout`, set `revisionMin` to `83` (ULR Core 2.0.0). The [in-game check](variable-station-core.md#validation) covered the fixed example's ground finish.

```lua
local layers = {{
  level=0, center={0,0}, yaw=0, operation="terminus", platformLength=80,
  layout={tracks=4, platforms="island", connections=2},
}}
local geometry = station.describeLayout(layers)[1]
```

Pass the same `layers` to `buildFixedStation()`. The repository's `examples/fixed_tracks/` includes the building modules, entrance and paths for this example. The example has two physical islands and four separate terminals.

| Layout field | Allowed values |
| --- | --- |
| `tracks` | Required integer from 1 to 6. |
| `platforms` | `"standard"` (default) or `"island"` from two tracks. Standard begins with a side platform and shares the inner platforms between tracks 2–3, 4–5 and so on. Island pairs tracks 1–2, 3–4 and so on. An unpaired final track gets a side platform. |
| `connections` | Number of independent groups per active end. Defaults to 1. Maximum 1 for 1–3 tracks, 2 for 4 tracks and 3 for 5–6 tracks. |

Choose `layout` independently for Ground (0) and Elevated (+1). Either or both can use one to six tracks in the same station. Mix these with original two-track profiles on any other level. Underground levels −1 through −4 always require two tracks and `platformWalkY` without `layout`. Keep the existing length and operation choices. A single through track runs one way unless you choose `throughTurnback`. Core controls the track spacing, grouping and switches. Use the actual geometry when modelling your building.

Coordinates are in metres. The track bundle is centred on `center` at the midpoint of the boarding length. Local X runs along the tracks. Local Y increases with track number. The local boarding interval is −L/2 to +L/2. A positive `yaw` rotates the layer counterclockwise in degrees. Platform floors sit 0.25 m above the track base.

Omit `platformWalkY` for default waiting lines 1.5 m from each platform centre towards the served track. To override them, supply one local Y per track strictly inside its 5 m platform band. Each island line must stay on the half nearest its own track. Provide a reachable landing for **each track**. A shared stair may use one landing node with authored paths branching to both track landings. Core creates one terminal per track. Passenger terminals have 35 waiting places per 20 m.

### Freight tracks

Add `cargoTracks` to a layer alongside `level` and `operation`. For example, this station receives freight on tracks 1 and 3. Tracks 2 and 4 serve passengers.

```lua
local layers = {{
  level=0, center={0,0}, yaw=0, operation="throughTurnback", platformLength=80,
  layout={tracks=4, platforms="island", connections=2},
  cargoTracks={1,3},
}}
```

In your construction description (`.con.lua`), set `description.cargoTypeSet.cargoClassesIncluded` to `{"PASSENGERS","UNIVERSAL"}` for the mixed example or `{"UNIVERSAL"}` if every level carries only freight. When adapting the passenger example, set `configureHudIconsScript.params.cargo=true` for the native cargo HUD. Keep the service split in the layer definitions.

- Number tracks from 1 independently on each level, including the original two-track and underground profiles. Use a dense array of distinct integers within the level’s track count. Array order does not change terminal order.
- List every track for a freight-only level. Omit the field for passenger service. An empty array also selects no freight tracks and still requires revision 140.
- Keep a reachable landing for every track, including freight. Supply the platform models and keep the loading areas clear. Core creates a separate storage lane with one unit per metre, so each freight track in the example holds 80 units. A track serves one service type at a time.
- Pass the same layers to both entry points. `describeLayout()` validates the selection and returns the usual geometry. Read service assignments from your input. `buildFixedStation()` applies them after joining the levels.
- Use a new construction ID for a different service split. Check line stops, freight transfers and passenger access in TF3, then save and reload.

Core automatically identifies eligible double tram approaches with a dedicated v2 template. Use the returned connection positions and leave the approach resources to Core.

### Combine levels in one building

In the v2 Layout Explorer, select any combination of −1, 0 and +1. Set each level’s centre, yaw, operation and length, then choose the track and platform arrangement for each Ground or Elevated level. Check the combined plan and 3D view before copying the Lua `layers` table. Select any freight tracks on each level before exporting. The explorer supplies the layer definitions. Add your own models and connect every track landing to the shared access network, including routes between levels.

The mixed tracks example in `examples/mixed_tracks/` combines three parallel 80 m termini. Its 2–4–4 label describes two underground tracks, four at ground level and four elevated. Terminal positions follow Core order, so Ground comes first, then Elevated, then Underground. Use this example as a starting point for connecting all ten boarding positions to one entrance. Adapt the building and passenger paths together when moving a level.

### Reading the layout

`describeLayout(layers)` takes the same layers as the builder. Results follow canonical level order (0, +1, −1, −2, −3, −4), skipping unused levels. Match results by `level` when your input order differs. The table below describes layers with `layout`. XYZ points use construction coordinates after translation and rotation. Scalar Y offsets below use the layer's local frame. Indices start at 1.

| Result | Use |
| --- | --- |
| `trackZ`, `platformZ`, `wireZ` | Track base, walking floor and internal wire heights in construction coordinates. Allow separate room for arms, supports and roof geometry. |
| `tracks[i]` | `start`, `finish` and `stop` locate the rail. `platformStart` and `platformEnd` delimit its walking line. `y`, `walkY`, `platform` and `group` identify offsets and assignments. `direction` is +1 for increasing X, −1 for decreasing X or 0 for bidirectional travel. |
| `platforms[i]` | Local centre `y`, edges `minY` and `maxY`, served `tracks` and four floor `corners`. Model each physical platform once. |
| `approaches[i]` | Connection `group`, `side`, external snap `position`, inner `join` and unit `outward` vector. |
| `switchZones[i]` | `start` and `finish` reserve the approach run for a `group` and `side`. These corridors can include straight sections. They do not locate individual switch points. |
| `footprint` | Four corners at track height enclosing the operating area including external ports. Allow extra space for your building, access paths and colliders. |

## Original two-track profiles

Omitting `layout` keeps the original two-track contract and geometry. Supply `platformWalkY` for both tracks. The v2 Layout Explorer uses this profile for Underground (−1) and offers independent `layout` options for Ground (0) and Elevated (+1). The full API accepts original profiles at every level from −4 through +1.

All coordinates are in metres. Models and access nodes are expressed relative to the same construction origin. Z points up. Each level's `center = {x, y}` is the midpoint of its two platforms. Local X runs along the track, and `yaw` rotates it counterclockwise in degrees. All three operations place their two vehicle stops at the midpoint. Track 1 is on local Y = −2.5m and track 2 is on Y = +2.5m, for a **5.0m track-centre spacing**. Rail gauge is 1.435m.

The profiles have two straight tracks and outside platforms. Boarding lengths are **40, 60, 80, 100 or 120m**, in 20m increments. The platform runs from local X = −L/2 to +L/2. Keep the walking line on the correct side, inside the reference platform bands of −9 to −4m and +4 to +9m. ULR uses 35 waiting passengers per 20m per track. Leave room for the ULR rail and contact-wire visuals inside the building. The internal contact wire is at 4.82m above the local track base; the support-arm underside is at 5.17m, with a 0.35m isolator. Automated assembly QA passed. Nick confirmed main Terminus and Arcspan wire joins to Tram Track and mast connections in game on 2026-12-14; this is not a measurement of global native world-space wire height. The core supplies the wire; external masts remain the responsibility of the asset creator. This correction adds no API fields or version; platform, roof and terminal positions and API entries are unchanged. The asset supplies architectural supports, masts as needed inside the assembly, platform surfaces, stair geometry and safety barriers.

| Level | Track Z | Platform walking Z | External approach |
| --- | ---: | ---: | --- |
| −4 | −72m | −71.65m | Tunnel |
| −3 | −54m | −53.65m | Tunnel |
| −2 | −36m | −35.65m | Tunnel |
| −1 | −18m | −17.65m | Tunnel |
| 0 | 0m | +0.25m | Surface |
| +1 | +12m | +12.25m | Concrete bridge |

Keep the following **longitudinal space beyond the boarding platforms** clear. Each active end includes a 10m native connecting edge outside the internal run. Track connections are for electric tram infrastructure.

| `operation` | Internal extra at the start | Internal extra at the end | External snap ports |
| --- | --- | --- | --- |
| `through` | 10m straight | 10m straight | Both ends, 20m beyond each platform end |
| `terminus` | 30m scissors crossover | Track ends at the platform end | Start only, 40m beyond the start of the platform |
| `throughTurnback` | 30m scissors crossover | 30m scissors crossover | Both ends, 40m beyond each platform end |

An interchange uses one entry per logical level. The levels may use different lengths, orientations and operations. V2 gets its passenger paths and layer positions from the specification, including when levels are vertically aligned. The canonical terminal order is level 0, +1, −1, −2, −3, −4, skipping unused levels, then ascending track number within each level. Keep an existing construction's level and terminal assignments stable to preserve line stops. A materially different station layout should have a new construction resource ID.

## Specification

| Field | Shape |
| --- | --- |
| `apiVersion` | The number `2`. |
| `models` | Nonempty array of `{id, position = {x,y,z}, yaw}`. Use mod-qualified `.mdl` IDs. Models are placed once and should contain no transport providers, terminal data or pedestrian lanes. |
| `layers` | Nonempty array of `{level, center = {x,y}, yaw, operation, platformLength, platformWalkY = {track1Y, track2Y}}`. On each layer using a [Ground or Elevated layout](#fixed-layouts-with-one-to-six-tracks), add `layout` and omit or adapt `platformWalkY`. |
| `layers[].cargoTracks` | Optional array of one-based track numbers local to this level. Requires Core revision 140. See [freight tracks](#freight-tracks). |
| `access.nodes` | Map of named points in construction coordinates, `id = {x,y,z}`. Add points at real landings and changes of direction. |
| `access.landings` | Map of named platform joins, `id = {level, track, along}`. The signed `along` runs from −L/2 to +L/2. ULR inserts a matching point into the platform walking lane. Each track needs a reachable landing. |
| `access.paths` | Array of `{kind = "walk" or "stairs", via = {nodeId, ...}}`. Paths are bidirectional. Both regular nodes and platform landing IDs are valid references. Supply horizontal run for every segment, including stairs. |
| `access.entrances` | Array of `{node, streetYaw, snap}`. The node must be in `access.nodes` at Z = 0. Set `snap = true` on exactly one entrance. `streetYaw` points along the road, and its right-hand side points out of the station. ULR adds a 1m public link and uses its outer endpoint for primary street snapping. |
| `site` | Optional table. `pads` accepts `{min = {x,y}, max = {x,y}, material = "my_mod::/terrain/plaza.gtex"}`, with optional `material`. `openings` accepts `{min = {x,y}, max = {x,y}}`. `blockers` accepts `{min = {x,y,z}, max = {x,y,z}}`. Pads grade to Z = 0, openings cut the terrain surface and blockers produce construction boxes. |

Use a native reference such as `::/stations/shared/industry_floor_high_priority.gtex` or a mod-qualified reference such as `my_mod::/terrain/plaza.gtex`. For a custom texture, ship the corresponding `.gtex.lua` resource and refer to it with the `.gtex` suffix. To suppress terrain-generated grass and plants, use a fully covered ground texture whose mapped terrain materials have no grass definition. ULR paints only the pad footprint and excludes declared openings. Pads without a material only grade the terrain. [TF3 ground textures](https://wiki.transportfever3.com/doku.php?id=modding:constructions:groundtextures) · [TF3 terrain materials](https://wiki.transportfever3.com/doku.php?id=modding:environment:terrainmaterials)

Every entrance must reach every declared platform landing. The builder checks shape, ranges and graph connectivity. The model must provide real floor, clearance and geometry at the declared positions. Walk and stair segments both become TF3 `PERSON` lanes. Use sloped segments following the stair flights, with separate points on landings. Decorative lifts and escalators can be part of the model. Use walk or stair paths for the functional route. Verify physical clearances, collisions, street attachment and any terrain openings in the game.

For original profiles, `describeLayout()` returns layers in canonical order. Each result includes `level`, `operation`, `platformLength`, `trackZ` and `platformZ`. Its two `tracks` each expose `start`, `finish`, `stop`, `platformStart` and `platformEnd` as XYZ points. The first two points delimit the boarding interval on the rail axis. Each `approaches` entry has `side` (`"start"` or `"end"`), `position` (external snap point), `join` (inner end of the connecting edge) and a unit `outward` vector. Each `switchZones` entry gives `start` and `finish` on the centreline of the 30m crossover.

See the [TF3 construction documentation](https://wiki.transportfever3.com/doku.php?id=modding:constructions:basics#subconstructions) for the engine's model, terrain, collider and lane representation.
