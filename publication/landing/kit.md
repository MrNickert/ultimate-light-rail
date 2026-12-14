# Ultimate Light Rail Developer Kit

This ULR 2.0 kit contains station guides, example source files and reference declarations for Transport Fever 3. Install Ultimate Light Rail Core separately. Keep the kit outside the game's active mod folders.

**Compatibility** — The modular and fixed track examples require ULR Core 2.0 or later. Set `revisionMin` to the numeric mod revision of the 2.0 release. Core release numbers and Station API versions are independent.

## Pick a starting point

| Design | Example | Guide |
| --- | --- | --- |
| Player-configurable modules | [Modular tracks](examples/modular_tracks/) | [Station API v1](docs/station-api-v1.md) |
| A fixed building around a Core layout | [Fixed tracks](examples/fixed_tracks/) | [Station API v2](docs/station-api-v2.md) |
| A classic two-track add-on | [Contract station](examples/contract_station/) | [Asset kit](docs/asset-kit-v1.md) |
| Connected levels | [Multi-level station](examples/multi_level/) | [Multi-level stations](docs/multi-level-stations.md) |

The new layouts support one to six tracks on a single Ground or Elevated level. Underground and multi-level stations retain two tracks per level. For underground designs in v1, use `buildStation()` or `buildInterchange()`. The v2 explorer shows level −1 using `platformWalkY` without `layout`. The original v2 profiles support levels −4 through +1. See the [Core layout notes](docs/variable-station-core.md) for geometry and validation details.

## Build your first add-on

1. Start a separate mod and require `mrnickert_ultimate_metro` with `loadBefore=true` and `optional=false`. Follow the dependency guidance in the matching API guide.
2. For the modular or fixed example, follow the included README to copy the construction description and update script into your mod. Keep Core resource references intact.
3. Give each new layout its own construction ID. Keep existing construction IDs available to saved games. Read the [compatibility policy](docs/compatibility.md) before changing an existing add-on.
4. For v1, check your modules against the dimensions in the asset kit. For v2, use `describeLayout(layers)` to position your models and routes, then pass the same layers to `buildFixedStation()`.
5. Check the station in the Light Rail menu. Build a working line, test pedestrian access and boarding, inspect switches and overhead wires, then save and reload. For configurable stations, check edits after placement too.

The [reference folder](reference/) includes the platform and canopy declarations, standard station kit and shared menu helper for inspection. The game loads the runtime and its assets from Core.
