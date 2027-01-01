![Ultimate Light Rail — terminus stations for Transport Fever 3; promotional artwork](https://raw.githubusercontent.com/MrNickert/ultimate-light-rail/main/publication/media/cover.png)


## Your city. Your light rail.

Build your network at street level, above the city or underground. Ultimate Light Rail lets you choose one to six tracks on configurable Ground and Elevated stations. Each underground level keeps two tracks.



- **Three locations:** Underground, Surface and Elevated.

- **Two layouts:** through stations and termini with an integrated scissors crossover.

- **Five platform lengths:** 40, 60, 80, 100 and 120 metres.

- **Native tram connections:** use your existing electric tram infrastructure and vehicles.

- **One menu:** depot, Tram Track, Light Rail Track, Tools for fences and railway signals, bundled stations and compatible station packs. Filter ULR services separately in line management, vehicle management and statistics.

**Stations and track from 1925.** Stations and Tram Track follow the native modern tram track's introduction year. The native tram depot keeps its own availability dates.

## Light Rail Depot

From 1940, you can build a Light Rail Depot with a Tram hall, a Light Rail hall or both. Connect the Tram hall to a street with tram tracks and the Light Rail hall to Light Rail Track. Both halls dispatch trams. TF3 checks which trams can run on rail when you buy vehicles for the Light Rail hall.

Choose up to two decorative sidings per hall, select overhead wires or third rail for the Light Rail hall and add an optional rear access road. Change the layout only when the depot is empty and disconnected.



## Change ends. Keep your network moving.

Terminus stations include the crossover needed for reversing operations, without a visible turning loop. Through stations keep both ends open. Through stations can add a crossover at each end with Turnback. Choose your platform length and optional approach fences; underground stations use a fixed hall, elevated stations include a concrete structure and central stair access.



## Underground Interchange

Build an Underground Interchange with one to four layers. Choose a platform length of 40–120 m and an angle of 0°, 45°, 90° or 135° per layer. Each layer has Turnback crossovers. Internal stairs connect all platforms. Choose Compact, Plaza or Central Hall for one, four or eight pedestrian connections respectively. Follow the yellow guides to connect paths. Each access point has a 200 m catchment radius.

## Built for players. Open to station creators.

![Station API v1 — modular station visuals and core-managed transport logic; illustrated overview](https://raw.githubusercontent.com/MrNickert/ultimate-light-rail/main/publication/media/api-overview.png)

With Station API v1, supply platform and canopy modules on a 20 m grid. Players can choose one to six tracks on a single Ground or Elevated level. Core handles terminals, switches, access and pedestrian routes.


With Station API v2, design a fixed building and connect its passenger paths. Choose one to six tracks independently on Ground and Elevated, and combine them with two-track underground levels. Configurable v1 stations and v2 layers with layout require Core revision 83. From revision 140, use cargoTracks on any v2 level to select freight tracks. Remaining tracks serve passengers.


**A stable dependency:** updates and extensions within the documented API v1 contract remain backward compatible. Breaking changes will introduce a new API version alongside v1. Existing conforming v1 station packs remain supported.


[Open the Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/) for interactive layouts, both API guides and the developer kit. The separate 2–4–4 SDK example shows how to connect three station levels to one street entrance.
[Classic v1 kit](https://github.com/MrNickert/ultimate-light-rail/releases/download/v1.0.0/ultimate-light-rail-developer-kit-1.0.0.zip) · [Classic v1 example](https://github.com/MrNickert/ultimate-light-rail/releases/download/v1.0.0/ultimate-light-rail-contract-example-1.0.0.zip) · [Read the v1 guide](https://github.com/MrNickert/ultimate-light-rail/blob/main/docs/station-api-v1.md)



## In the game

![Actual gameplay: an elevated Ultimate Light Rail station in a working city](https://raw.githubusercontent.com/MrNickert/ultimate-light-rail/main/publication/media/gameplay-elevated.png)

![Actual gameplay: native tram vehicles using fenced light rail track and a road crossing](https://raw.githubusercontent.com/MrNickert/ultimate-light-rail/main/publication/media/gameplay-fenced-crossing.png)

The cover and API overview are illustrative promotional artwork. These two screenshots show the current in-game assets.



## Start building


- Enable Ultimate Light Rail and load your game.

- Open **Light Rail** between Road and Rail on the construction bar.

- Place a station, connect electric tram track and a compatible depot.

- Create a line and assign tram vehicles that fit the platform length.

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track. Vehicle routing across these joins remains unverified.

Select terminals or add waypoints when you need a particular track assignment. Overlong vehicles can keep a terminus crossover occupied. No additional vehicle fleet is included.



## Compatibility and credits

Keep Ultimate Light Rail and any required station packs enabled while their infrastructure is present in your save. Mods replacing the same native construction UI may conflict. Development-save migration and console compatibility are not promised.


Created by **MrNickert**. Station assemblies reference installed Transport Fever 3 assets by Urban Games. No native texture, mesh or material binaries are redistributed. [Source, documentation and downloads](https://github.com/MrNickert/ultimate-light-rail).
