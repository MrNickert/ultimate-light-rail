# Architecture — Ultimate Light Rail 2.5.0

## Runtime

Bundled configurable stations opt into `station_power_row.lua`. Their update scripts apply `station_surface_power.lua` when `ulrPowerSupply` is 2. Underground Interchange applies the choice to each level before rotating and assembling the levels. Missing values retain overhead wires. The station approaches remain electric STREET connections. The free-track tools operate separately on ULR Light Rail Track. Neither Station API exposes this setting.

The catalogue uses `configurable_light_rail_station.con.lua` for passenger stations. The legacy `light_rail_station.con.lua` remains available for existing stations. The Cargo and Combined resources use `cargo_station_config.lua` for settings and `cargo_station.lua` to adapt terminals on a fresh station layout. See [variable stations](variable-station-core.md) for the shared planner and service split. Station API v1 serves passengers. The fixed v2 builder applies `cargo_terminal.lua` to selected terminals after assembling all levels, when the final lane indices are known. The catalogue stations use the same helper. Each freight terminal keeps its rail stop and gets its own storage lane.

For fixed v2 approaches that used the native double tram template, Core selects `station_v2_double.street_template`. It retains the native tram profile and gives the parallel builder a recognisable port across creator mods. Single lanes and existing ULR approach profiles keep their resource IDs. This identification does not establish that TF3 renders every join flush.

`station_surface_architecture.lua` adds visual models to the bundled Surface passenger result after layout generation. The catalogue enables canopies and the Terminus hall for new placements. The construction descriptor defaults both options to off for older saves with missing values. Passenger underpasses can request Compact access through a private build flag. Neither public API exposes these choices.

`station_standard_kit.lua` selects explicit 20m models for bundled designs. `station_menu.lua` provides a lightweight, standalone category helper for construction descriptions. External asset mods use the same public helpers.

## Public API stability

The documented v1 API and model interface remain backward compatible across updates and extensions. Breaking changes require a new, separately versioned API alongside v1. Internal builders and GUI recipes are implementation details, not extension points. See the [compatibility policy](compatibility.md).

## UI

The core uses the native pre-UI setup phase to install small additive adapters. `GameBar` and `ConstructionListWindow` remain native. The button adapter calls existing wrappers through and inserts Light Rail beside Rail; the scoped construction adapter appends a category and restores helper functions after the native callback. Named routing resolves the category's current index rather than storing a fixed tab number. See [UI integration](ui-integration.md).

`content/gui/catalog.lua` collects the Light Rail Depot, the custom track and constructions in `ulr_stations`. The native tram depot retains its ordinary menu entry. The GUI build generates checked native recipe-layout descriptors and source hashes, without copying the complete native renderers or styles. Engine-internal coupling is isolated and checked; arbitrary mods that bypass native recipes still require separate compatibility investigation.

## Maintenance

The shared underground builder sets maintenance to 30,000 builder units; elevated construction and maintenance costs are 120% of their surface equivalents. A single production game script performs the saved, owner- and baseline-checked maintenance migration for existing bundled underground and elevated stations. It sends only maintenance-component commands and preserves accrued charges. No station reconstruction or geometry changes are submitted. See [maintenance](maintenance.md).

## Build

Generate the GUI and transparent 30×30 menu icon before packaging. `package.py` uses an explicit runtime file list, checks local resources and translations and writes only the core mod. The example mod and developer kit have separate ZIPs. Test files are not included in the core package.

## Underground depth

The standard station menu maps its depth selection to a logical level. The public API passes that optional level to the underground builder. The core shares the level-to-height mapping, geometry transforms and stair generator with Interchange. At deeper levels the builder keeps the native entrance and terrain alignment at street level and extends the pedestrian route to the shifted hall.

## Underground interchange

The native construction settings select one to four consecutive layers. Each active layer has an independent angle (0, 45, 90 or 135 degrees) and platform length (40, 60, 80, 100 or 120m). Track depths are fixed at 18m intervals. The construction update builds the geometry for the native placement preview from the current settings.

The core uses Station API v1 to build each underground through layer with Turnback. It centres and combines the layers into one station, with a shared entrance building and two stair flights between each adjacent pair of concourses. The default two-layer layout preserves the earlier fixed configuration. The separate four-level test resource remains loadable for existing saves.

The built-in Underground Interchange reads `entranceType` independently of the layer settings. Compact, Plaza and Central Hall provide one, four and eight external pedestrian connections respectively. Each external node has a 200 m catchment radius. A missing parameter preserves the original entrance. The entrance choice leaves terminal capacity and the public Station API v1 and v2 contracts unchanged.
