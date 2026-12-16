# Ultimate Light Rail

**Release 2.0.0 · mod revision 83 · Station APIs v1 and v2**

[Open the Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/)

The additive UI integration (revision 52) has been tested in-game alongside Undo. Turnback is available on through stations at all three elevations. It adds a 30 m crossover at each end. See [UI integration](docs/ui-integration.md).

Build tram and railway routes in Transport Fever 3 from the Light Rail construction menu. The Light Rail filter identifies lines serving built-in or API-registered ULR stations and their assigned vehicles. Tram or Train alone excludes these services. The shared tram depot appears under both Tram and Light Rail.

## Native Light Rail builder

**Light Rail Track** uses the native railway drawing tool with **Tracks: Double / Single**.
Double defaults to 5 m centers, with an extra live preview and a separately validated
second placement. New Light Rail has **no automatic fences**. Place or remove its
fence using the dedicated entry in **Light Rail > Tools**. **Tram Track** and
existing stations retain their original network and fence options.

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track. Vehicle routing across the transition remains unverified.

**Light Rail > Tools** lists the fence and railway signals; signals also remain
in Rail. Native placement limits apply. In-game checks confirmed the fence
thumbnail and successful placement and operation of native signals and BOStrab
Signals revision 3 from Tools.

Nick accepted the integrated main mod's functionality and latest icons and previews
in-game. Independent source/package QA and local installation checks passed. See
[implementation and limits](docs/native-light-rail.md).

## Playing

Open **Light Rail**, between Road and Rail. The tram depot, **Tram Track**, **Light Rail Track** and participating stations share one searchable catalogue.

UI translations cover English, Dutch and Simplified Chinese (`zh_CN`). The new
Chinese translation passed focused automated QA; in-game menu/font checks remain pending.

| Setting | Choices |
| --- | --- |
| Location | Underground / Surface / Elevated; Surface selected by default |
| Station type | Through / Terminus |
| Platform length | 40 / 60 / 80 / 100 / 120 metres |
| Depth | Underground only: −18 / −36 / −54 / −72 m; defaults to −18 m |
| Fences | No / Yes; disabled underground |
| Platform access | Surface through stations only. Underpass (default) / Crossing at both platform ends |
| Street alignment | Underground: Perpendicular (default) / Parallel. The entrance stays aligned with the road. Elevated: Parallel (default) / Perpendicular. |

Each track accommodates 35 waiting passengers per 20 m of platform length. An 80 m platform accommodates 140 passengers per track. The same rule applies independently to each Interchange layer.

Bundled stations and the public light rail track become available in **1925**, matching the native modern tram track. The tram depot retains its native availability dates.

The configurable Surface and Elevated station supports one to six tracks. Underground levels and standard v1 interchanges use two tracks per level. Terminus and Through with Turnback support reversing without a visible turning loop. Use tram vehicles and native electric tram track. Vehicles must fit the selected platform length because overlong vehicles can keep a crossover occupied. Select terminals or add waypoints when you need a particular track assignment.

A door-side correction applies to bidirectional station lanes at fixed and
variable terminus stations and through stations with Turnback, preserving the
stop center. Focused independent automated QA passed; Nick tested and confirmed
the door-side correction in game.
Forward-only routes, including non-Turnback variable island layouts, are unchanged.
Station catenary uses a 4.82 m contact wire and 5.17 m support-arm underside above
the local track base, with a 0.35 m isolator. Automated assembly QA passed; Nick
confirmed main Terminus and Arcspan wire joins to Tram Track and mast connections
in game on 2026-12-14.

Surface stations have low platforms, furniture and a landscaped forecourt at the terminus end. Through stations have a pedestrian underpass. Elevated stations include a concrete structure, canopies and one central street-level entrance; tracks are at +12m. Underground tracks default to −18 m, with a fixed hall and a street-level entrance connected by stairs. ULR Tram preserves native tram traffic behaviour and its original fence options; native Light Rail is fence-free by default.

Underground stations use a maintenance base of **30,000** (about **$180,000/year at the previously tested settings**), matching the rebalanced vanilla underground stop. No separate cost mod is required for ULR stations. A saved, one-time migration updates player-owned bundled underground stations still using the previous base of 180,000. The migration also adjusts bundled elevated stations on the old default rate. It retains station geometry, lines and accrued charges. Already adjusted or nonstandard costs are skipped. Migration changes remain in the save after removing a mod; no automatic refunds or reversions are performed.

### Underground Interchange

Choose **Underground Interchange Station** in the Light Rail menu. Build an Underground Interchange with one to four layers. Choose a platform length of 40–120 m and an angle of 0°, 45°, 90° or 135° per layer. Each layer has Turnback crossovers. A shared street entrance and internal stairs connect all platforms. Track depths are −18, −36, −54 and −72 m. The default is two 80 m layers at 0° and 90°.

[Maintenance and existing stations](docs/maintenance.md) · [Installation](docs/installation.md) · [Validation and limitations](docs/validation.md)

## Creating stations

In API v1, creators supply modules and players can configure a station. In API v2, creators define a fixed building, its entrances and passenger paths. The configurable v1 builder supports one to six tracks on a single Surface or Elevated level. In v2, creators can choose that range independently on both levels of one station and combine them with two-track underground levels. [In-game checks](docs/variable-station-core.md#validation) confirmed the modular example's roofs and native editing and the fixed example's ground finish.

Set `revisionMin=83` for new v1 configurable stations and v2 layers with `layout`. Existing profiles retain their earlier requirements. The 2–4–4 example provides a starting point for connecting platforms across three levels.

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
python scripts/test_station_contract.py
python scripts/test_native_layout.py
& 'C:\Program Files\Teal\0.24.8\tl.exe' run tests/test_ui.lua
& 'C:\Program Files\Teal\0.24.8\tl.exe' run tests/test_maintenance_migration.lua
python scripts/check_ui.py
python scripts/package.py
python scripts/package_contract_example.py
python scripts/package_sdk.py
```

These commands build the core, classic example and legacy v1 kit. Follow the [Creator Hub build guide](publication/landing/README.md) for the current kit and multi-track examples. The UI is part of the core. Native GUI adapters are generated from the installed game's sources; source hashes are included in the build manifest. [Architecture](docs/architecture.md) · [Credits](CREDITS.md).

## Publishing

The [publication package](publication/README.md) contains the English mod.io page copy, GitHub release text, a gameplay-based cover layout and the final screenshot capture list. It also records the remaining year-boundary and public-download checks.
