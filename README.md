# Ultimate Light Rail

**2.5.0 · mod revision 140 · Station APIs v1 and v2**

Choose third rail or overhead wires for Light Rail Track and built-in configurable stations. Set the station and its connecting track separately.

[Open the Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/)

Choose a passenger, cargo or combined station. [Installation and first line](docs/installation.md) · [UI integration](docs/ui-integration.md)

Build tram and railway routes in Transport Fever 3 from the Light Rail construction menu. The Light Rail filter identifies lines serving built-in or API-registered ULR stations and their assigned vehicles. Tram or Train alone excludes these services. The shared tram depot appears under both Tram and Light Rail.

## Native Light Rail builder

**Light Rail Track** uses the native railway drawing tool with **Tracks: Double / Single**.
Double defaults to 5 m centers, with an extra live preview and a separately validated
second placement. New Light Rail has **no automatic fences**. Place or remove its
fence using the dedicated entry in **Light Rail > Tools**. **Tram Track** and
existing stations retain their original network and fence options.

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track. Vehicle routing across the transition remains unverified.

**Light Rail > Tools** also lists railway signals. Signals remain available in Rail.

See [implementation and limits](docs/native-light-rail.md).

## Power supply

For **Light Rail Track**, open **Light Rail > Tools**.

- Use **Third Rail** and select the side where the rail should run. This replaces overhead wires and sets the track speed limit to 110 km/h.
- Use **Overhead Wires** from either side to remove the third rail and restore the 100 km/h limit. Both tools keep existing fences.

For a configurable **Passenger**, **Cargo**, **Combined** or **Underground Interchange** station, choose **Power supply** in the build menu. **Overhead wires** is the default. **Third rail** applies to the whole station, including every interchange level. Station speeds stay the same.

Choose the setting before connecting track. TF3 can reject later changes in [Configure](docs/station-reconfiguration.md) on connected stations. Legacy station options and Station APIs v1 and v2 are unchanged.

## Playing

Open **Light Rail**, between Road and Rail. The **Light Rail Depot**, **Tram Track**, **Light Rail Track** and participating stations share one searchable catalogue.

From 1940, choose **Tram**, **Light Rail** or **Combined** in the [depot settings](docs/installation.md#light-rail-depot). Both halls dispatch trams. The Light Rail hall requires rail-compatible trams.

| Station | Surface and Elevated | Underground |
| --- | --- | --- |
| Light Rail Station | 1–6 passenger tracks | 2 passenger tracks |
| Light Rail Cargo Station | 1–6 cargo tracks | 2 cargo tracks |
| Light Rail Combined Station | 2–6 tracks split between both services | 1 passenger and 1 cargo track |

At a Combined station, **Tracks** counts all tracks. **Cargo tracks** reserves the highest-numbered tracks for freight and leaves at least one passenger track. With two tracks and one cargo track, track 1 serves passengers and track 2 serves cargo. With four tracks and two cargo tracks, tracks 3 and 4 serve cargo. Combined Through stations always use Turnback so both services can approach from either end. Other Through stations offer Turnback as an option.

On Surface stations, each outside platform has three pedestrian connections to the adjacent street. A station with outside platforms on both sides can serve two parallel streets. Standalone Elevated stations have access from both sides of the plaza below the tracks. **Connections** controls track groups at each open end.

UI translations cover English, Dutch and Simplified Chinese (`zh_CN`).

| Setting | Choices |
| --- | --- |
| Location | Underground / Surface / Elevated; Surface selected by default |
| Station type | Through / Terminus |
| Platform length | 40 / 60 / 80 / 100 / 120 metres |
| Station hall | Surface passenger termini only. Yes by default on new builds |
| Platform canopies | Surface passenger stations only. Yes by default on new builds |
| Depth | Underground only: −18 / −36 / −54 / −72 m; defaults to −18 m |
| Fences | No / Yes; disabled underground |
| Platform access | Surface through stations only. Underpass (default) / Crossing at both platform ends |
| Street alignment | Underground offers 0°, 45°, 90° (default) and 135°. The entrance stays aligned with the road. Elevated offers Parallel (default) and Perpendicular. |

Each passenger terminal accommodates 35 waiting passengers per 20 m of platform length. Each cargo terminal has one unit of storage per metre. At 80 m that gives 140 passengers per passenger terminal and 80 cargo units per cargo terminal.

Bundled stations and the public light rail track are available from **1925**. The native tram depot keeps its own availability dates and remains in its original menu.

Surface and Elevated offer one connection per open end for up to three tracks, up to two for four tracks and up to three for five or six tracks. Terminus and Through with Turnback support reversing without a visible turning loop. Use tram vehicles that fit the platform length. Overlong vehicles can block crossovers. Select terminals or add waypoints for a specific assignment. See [reconfiguring stations](docs/station-reconfiguration.md).

Bidirectional Terminus and Turnback lanes use a door-side correction that preserves the stop centre. Station catenary uses a 4.82 m contact wire and a 5.17 m support-arm underside above the local track base, with a 0.35 m isolator.

Surface Through stations offer an underpass or crossings. Passenger underpasses use a Compact entrance where the street side lacks an outside platform. Surface passenger platforms have night lighting with or without a canopy. Glass halls and the three Underground Interchange entrance designs also light up at night. Elevated tracks sit at +12 m above a shared entrance plaza. Underground stations use a fixed hall with stairs to street level.

Underground stations use a maintenance base of **30,000** (about **$180,000/year at the previously tested settings**), matching the rebalanced vanilla underground stop. No separate cost mod is required for ULR stations. A saved, one-time migration updates player-owned bundled underground stations still using the previous base of 180,000. The migration also adjusts bundled elevated stations on the old default rate. It retains station geometry, lines and accrued charges. Already adjusted or nonstandard costs are skipped. Migration changes remain in the save after removing a mod; no automatic refunds or reversions are performed.

### Underground Interchange

Choose **Underground Interchange Station** in the Light Rail menu. Build an Underground Interchange with one to four layers. Choose a platform length of 40–120 m and an angle of 0°, 45°, 90° or 135° per layer. Each layer has Turnback crossovers. Internal stairs connect all platforms. Track depths are −18, −36, −54 and −72 m. The default is two 80 m layers at 0° and 90°.

Choose **Entrance type** independently of the layer count.

| Entrance type | Footprint | Street stairways | Pedestrian connections |
| --- | --- | --- | --- |
| Compact | 16 × 16 m | 1 | 1 |
| Plaza | 32 × 32 m | 2 | 4 |
| Central Hall | 48 × 48 m | 4 | 8 |

Two straight paths cross Plaza. In Central Hall, diagonal paths meet a ring around the fountain, with branches to the stairs.

Use the yellow guides to connect pedestrian paths. Each access point has a 200 m catchment radius. Choosing a larger entrance adds access points without increasing platform capacity. Existing interchanges without an entrance choice keep their original entrance.

[Maintenance and existing stations](docs/maintenance.md) · [Installation](docs/installation.md) · [Validation and limitations](docs/validation.md)

## Creating stations

Station API v1 creates modular passenger stations. Station API v2 supports fixed passenger, freight and mixed stations. In v1, creators supply modules and players configure the station. The configurable v1 builder supports one to six tracks on one Surface or Elevated level. The separate [v1 multi-level profile](docs/multi-level-stations.md) uses two tracks per level. In v2, creators define a fixed building, entrances and passenger paths. Ground and Elevated each support one to six tracks independently, alongside two-track underground levels.

Set `revisionMin=83` for new v1 configurable stations and v2 layers with `layout`. To assign freight tracks on any v2 level, use [`cargoTracks`](docs/station-api-v2.md#freight-tracks) and set `revisionMin=140`. Existing profiles retain their earlier requirements. The 2–4–4 example provides a starting point for connecting platforms across three levels.

- [Developer kit and Layout Explorer](https://mrnickert.github.io/ultimate-light-rail/landing/)
- [Classic v1 developer kit](docs/developer-kit-readme.md)
- [20m components and model dimensions](docs/asset-kit-v1.md)
- [Station API v1 and the shared menu](docs/station-api-v1.md)
- [Station API v2 for fixed station buildings](docs/station-api-v2.md)
- [Standalone example mod](examples/contract_station/README.md)
- [Player-configurable example files](examples/modular_tracks/README.md)
- [Fixed four-track terminus example files](examples/fixed_tracks/README.md)
- [Fixed three-level interchange example files](examples/mixed_tracks/README.md)

Use `station_menu.lua` in your construction description to register stations in the Light Rail menu. Your own namespace requires no changes to the core mod.

## API compatibility commitment

Updates and extensions within API v1 will remain backward compatible with its documented public contract. Existing conforming API v1 add-ons will continue to work without being rewritten for each core update. If a change must break that contract, it will be introduced in a new API version alongside v1; it will not silently change or replace API v1. Core release numbers and API versions are independent. See the [compatibility policy](docs/compatibility.md) for the supported interface and boundaries.

## Building and checking

You need Windows, Python 3, PowerShell, Teal 0.24.8 and an installed Steam copy of Transport Fever 3. VS Code can use the supplied `all_def.tl`. Use `tlconfig.example.lua` as the basis for your local configuration.

```powershell
python scripts/build_ui.py
./scripts/convert_ui_icon.ps1
python scripts/test_cargo_config.py
python scripts/test_station_contract.py
python scripts/test_native_layout.py
& 'C:\Program Files\Teal\0.24.8\tl.exe' run tests/test_ui.lua
& 'C:\Program Files\Teal\0.24.8\tl.exe' run tests/test_maintenance_migration.lua
python scripts/check_ui.py
python scripts/check_model_lods.py
python scripts/package.py
python scripts/package_contract_example.py
python scripts/package_sdk.py
```

Both CI jobs run the model level-of-detail check. To run it locally, use Teal 0.24.8 or Lua 5.4.

Check that the revision pinned in `scripts/package.py` matches the Core manifest before packaging. These commands build the core, classic example and legacy v1 kit. Follow the [Creator Hub build guide](publication/landing/README.md) for the current kit and multi-track examples. The UI is part of the core. Native GUI adapters are generated from the installed game's sources; source hashes are included in the build manifest. [Architecture](docs/architecture.md) · [Credits](CREDITS.md).

## Publishing

The [publication package](publication/README.md) contains the English mod.io page copy, GitHub release text, a gameplay-based cover layout and the final screenshot capture list. It also records the remaining year-boundary and public-download checks.
