# Station API v2

Station API v2 builds a fixed station from external architecture and standard Ultimate Light Rail track profiles. An asset mod supplies the building, the level frames, platform walking lines, entrances and passenger paths. ULR creates the vehicle network, track visuals, turnback switches, terminal references, platform capacity and links to the public street network. Station API v1 remains the entry point for modular stations.

## Entry points

Import `mrnickert_ultimate_metro::/station_api_v2.lua`.

- `buildFixedStation(spec, capture, params)` returns a TF3 construction result with one station. Forward the construction update arguments for the engine callback signature. The layout is taken entirely from `spec`.
- `describeLayout(layers)` returns the resolved rail and platform geometry in station coordinates. It accepts the same layer array as the builder and requires no models or access description.

Give each fixed layout its own construction resource and declare an empty `params = {}` in its construction description. Use `station_menu.lua.getMenuCategory()` to place it in the shared Light Rail menu. The player can still position and rotate the whole construction. Declare the ULR mod dependency using the first distributed revision that includes v2.

## Coordinates and track profiles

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

An interchange uses one entry per logical level. The levels may use different lengths, orientations and operations. V2 gets its passenger paths and layer positions from the specification, including when levels are vertically aligned. The canonical terminal order is level 0, +1, −1, −2, −3, −4, skipping unused levels, then track 1 and 2. Keep an existing construction's level and terminal assignments stable to preserve line stops. A materially different station layout should have a new construction resource ID.

## Specification

| Field | Shape |
| --- | --- |
| `apiVersion` | The number `2`. |
| `models` | Nonempty array of `{id, position = {x,y,z}, yaw}`. Use mod-qualified `.mdl` IDs. Models are placed once and should contain no transport providers, terminal data or pedestrian lanes. |
| `layers` | Nonempty array of `{level, center = {x,y}, yaw, operation, platformLength, platformWalkY = {track1Y, track2Y}}`. |
| `access.nodes` | Map of named points in construction coordinates, `id = {x,y,z}`. Add points at real landings and changes of direction. |
| `access.landings` | Map of named platform joins, `id = {level, track, along}`. The signed `along` runs from −L/2 to +L/2. ULR inserts a matching point into the platform walking lane. Each track needs a reachable landing. |
| `access.paths` | Array of `{kind = "walk" or "stairs", via = {nodeId, ...}}`. Paths are bidirectional. Both regular nodes and platform landing IDs are valid references. Supply horizontal run for every segment, including stairs. |
| `access.entrances` | Array of `{node, streetYaw, snap}`. The node must be in `access.nodes` at Z = 0. Set `snap = true` on exactly one entrance. `streetYaw` points along the road, and its right-hand side points out of the station. ULR adds a 1m public link and uses its outer endpoint for primary street snapping. |
| `site` | Optional table. `pads` accepts `{min = {x,y}, max = {x,y}, material = "my_mod::/terrain/plaza.gtex"}`, with optional `material`. `openings` accepts `{min = {x,y}, max = {x,y}}`. `blockers` accepts `{min = {x,y,z}, max = {x,y,z}}`. Pads grade to Z = 0, openings cut the terrain surface and blockers produce construction boxes. |

Use a native reference such as `::/stations/shared/industry_floor_high_priority.gtex` or a mod-qualified reference such as `my_mod::/terrain/plaza.gtex`. For a custom texture, ship the corresponding `.gtex.lua` resource and refer to it with the `.gtex` suffix. To suppress terrain-generated grass and plants, use a fully covered ground texture whose mapped terrain materials have no grass definition. ULR paints only the pad footprint and excludes declared openings. Pads without a material only grade the terrain. [TF3 ground textures](https://wiki.transportfever3.com/doku.php?id=modding:constructions:groundtextures) · [TF3 terrain materials](https://wiki.transportfever3.com/doku.php?id=modding:environment:terrainmaterials)

Every entrance must reach every declared platform landing. The builder checks shape, ranges and graph connectivity. The model must provide real floor, clearance and geometry at the declared positions. Walk and stair segments both become TF3 `PERSON` lanes. Use sloped segments following the stair flights, with separate points on landings. Decorative lifts and escalators can be part of the model. Use walk or stair paths for the functional route. Verify physical clearances, collisions, street attachment and any terrain openings in the game.

`describeLayout()` returns layers in canonical order. Each result includes `level`, `operation`, `platformLength`, `trackZ` and `platformZ`. Its two `tracks` each expose `start`, `finish`, `stop`, `platformStart` and `platformEnd` as XYZ points. The first two points delimit the boarding interval on the rail axis. Each `approaches` entry has `side` (`"start"` or `"end"`), `position` (external snap point), `join` (inner end of the connecting edge) and a unit `outward` vector. Each `switchZones` entry gives `start` and `finish` on the centreline of the 30m crossover.

See the [TF3 construction documentation](https://wiki.transportfever3.com/doku.php?id=modding:constructions:basics#subconstructions) for the engine's model, terrain, collider and lane representation.
