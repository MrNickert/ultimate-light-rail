# Ultimate Light Rail Developer Kit

This kit contains station guides, example source files and reference declarations for Transport Fever 3. Install Ultimate Light Rail Core separately. Keep the kit outside the game's active mod folders.

For a fixed freight or mixed station, select freight tracks in the v2 Layout Explorer and set `revisionMin=140` in your mod. For example, `cargoTracks={2}` on a two-track level assigns track 2 to freight and leaves track 1 for passengers. Number tracks from 1 on each level and connect every landing. See the [v2 freight guide](docs/station-api-v2.md#freight-tracks). API v1 remains passenger-only.

**Compatibility** — The modular and fixed track examples require ULR Core 2.0 or later. Set `revisionMin=83` for v1 configurable layouts and v2 layers with `layout` unless you also use `cargoTracks`. Existing two-track profiles keep their earlier requirements. Core release numbers and Station API versions are independent.

## Pick a starting point

| Design | Example | Guide |
| --- | --- | --- |
| Player-configurable modules | [Modular tracks](examples/modular_tracks/) | [Station API v1](docs/station-api-v1.md) |
| A fixed building around a Core layout | [Fixed tracks](examples/fixed_tracks/) | [Station API v2](docs/station-api-v2.md) |
| Three parallel termini with 2, 4 and 4 tracks | [Mixed tracks](examples/mixed_tracks/) | [Station API v2](docs/station-api-v2.md) |
| A classic two-track add-on | [Contract station](examples/contract_station/) | [Asset kit](docs/asset-kit-v1.md) |
| Connected levels | [Multi-level station](examples/multi_level/) | [Multi-level stations](docs/multi-level-stations.md) |

In v1, players configure one Ground or Elevated level with one to six tracks. In v2, creators choose one to six tracks independently on Ground and Elevated, even in a shared station. Underground levels always have two tracks. For underground designs in v1, use `buildStation()` or `buildInterchange()`. The v2 explorer combines −1, 0 and +1 in a plan, 3D view and Lua `layers` table. Level −1 uses `platformWalkY` without `layout`. Supply your own models and connected passenger paths. The original v2 profiles support levels −4 through +1. See the [Core layout notes](docs/variable-station-core.md) for geometry and validation details.

Use the 2–4–4 example as a starting point for shared access across three levels. The R2 deck and stairs passed a visual check on local Core revision 82. Check the deck and both stairways again after adapting the structure to your design.

## Build your first add-on

1. Start a separate mod and require `mrnickert_ultimate_metro` with `loadBefore=true` and `optional=false`. Follow the dependency guidance in the matching API guide.
2. Follow the README for your example to copy its construction description and update script into your mod. Mixed tracks also requires `structure.mdl`. Keep Core resource references intact.
3. Give each new layout its own construction ID. Keep existing construction IDs available to saved games. Read the [compatibility policy](docs/compatibility.md) before changing an existing add-on.
4. For v1, check your modules against the dimensions in the asset kit. For v2, use `describeLayout(layers)` to position your models and routes, then pass the same layers to `buildFixedStation()`.
5. Check the station in the Light Rail menu. Build a working line, test pedestrian access, boarding and freight transfers as applicable, inspect switches and overhead wires, then save and reload. For configurable stations, check edits after placement too.

The [reference folder](reference/) includes the platform and canopy declarations, standard station kit and shared menu helper for inspection. The game loads the runtime and its assets from Core.
