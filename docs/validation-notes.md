# Release validation notes

See [revision 84 validation](validation.md) for cargo and platform furniture. The notes below record earlier checks.

The additive adapters contain no tool lookup at module load and register no second native Construction tool. UI installation is deferred to the engine setup callback. The native GameBar and ConstructionListWindow remain in use. See `ui-integration.md` for engine coupling and diagnostics.

## Mixed tracks SDK example

The 2–4–4 station functioned in the earlier in-game test with local validation mod revision 1 and Core revision 82. The deck showed visible texture artifacts. The subsequent change to the SDK example uses Core’s world-mapped deck finish and revises both stairways. Nick confirmed the revised R2 deck and stairs visually in game with local Core revision 82. This evidence applies to the local example only.

## Tram Track endpoints

Nick confirmed Double placement with SNAP-R2 (planner checksum prefix `A76011F8`). He started at each open ULR Tram Track end and built inward to the existing Light Rail section. Logs showed both rails sharing the tram node at each start, with 5 m between them. Vehicle routing across these joins remains unverified. In either Single or Double, ending a drag on an open Tram Track endpoint may fail to snap.

## Door-side correction and Simplified Chinese

Focused independent automated QA passed for both changes. Nick tested and confirmed
the door-side correction in game; Chinese menu and font rendering remain untested
in game. The
door-side correction covers bidirectional station lanes at fixed and variable terminus
stations and through stations with Turnback, with the stop center preserved.
Forward-only routes, including non-Turnback variable island layouts, are unchanged.
The separate station catenary correction is tracked below.

- Build new stations in the covered layouts and check both tracks: doors open
  toward the platform, the stop center is retained and Turnback still works.
- Check the English, Dutch and Simplified Chinese (`zh_CN`) UI; inspect Chinese
  menus, track names, tooltips and font rendering.

## Station catenary

The design uses a 4.82 m contact wire, 5.17 m support-arm underside and 0.35 m
isolator above the local track base, with the hanging point at local Y = 2.9 m.
It adapts the contributed original wire mesh and native cable material, including
crossover support. Nick confirmed the main Terminus and Arcspan wire joins to
Tram Track and mast connections in game on 2026-12-14. This confirms those observed
connections, not a global native world-space wire height measurement. The previous
5.20 m candidate passed automated checks but failed visually.
Automated assembly, mesh, native LOD and resource/package QA passed. Canopy heights,
platform/roof/terminal positions and API fields remain unchanged. Loose
**Tram Track** and **Light Rail Track** types are untouched.

Roof clearance, including elevated stations, passed automated assembly checks;
broader in-game coverage is not implied by the observed connections above.

## Native texture compression warnings

The Mod Hub may report four BC3/DXT5-versus-BC1/DXT1 recommendations:

| Mod model | Referenced native texture |
| --- | --- |
| `elevated_entrance.mdl` | `::/assets/buildings/res/mat/tex/assets_res_add_albo.dds` |
| `elevated_platform_roof.mdl` | `::/stations/rail/era_c/mat/tex/era_c_rail_station_perron_atlas_albo.dds` |
| `platform_roof20.mdl` | The same native canopy atlas |
| `tram_paving.mdl` | `::/infrastructure/street/tram/mat/tex/new_medium_tram_metal_gloss_ao.dds` |

These are native game resources referenced by model adapters. No replacement copies are distributed, and no base-game files are modified. They are compression recommendations, separate from Lua errors. The actual game validation report remains authoritative for upload readiness.
