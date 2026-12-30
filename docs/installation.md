# Installation — Ultimate Light Rail 2.4.0 · revision 138

1. For a manual installation, close TF3 and extract the Core ZIP into your local mod directory or Steam `staging_area`. Check that `mrnickert_ultimate_metro` appears directly inside that directory.
2. Enable **Ultimate Light Rail** and load your save.
3. Open **Light Rail**, between Road and Rail. Choose the [station power supply](../README.md#power-supply) before connecting track. Place the station and connect native electric tram track or ULR Tram Track.
4. Connect a native tram depot or the [Light Rail Depot](#light-rail-depot), create a line and assign tram vehicles that fit the selected platforms.

Existing track can keep its wider profile. If you see a step in the track bed where old and new sections meet, use the in-game upgrade tool on the older section.

Enable only one copy of Core. Disable the old **Ultimate Light Rail UI Preview** if present. The UI is included.

Bundled stations and light rail track are available from 1925. The native tram depot keeps its own availability dates.

## Light Rail Depot

From 1940, open **Light Rail → Light Rail Depot**. Choose **Tram** for a street with tram tracks, **Light Rail** for Light Rail Track or **Combined** for both entrances. Both halls dispatch trams. The Light Rail hall requires rail-compatible trams. TF3 determines vehicle compatibility. Existing native tram depots remain in place.

Each hall can have zero, one or two decorative outdoor sidings. The Light Rail hall offers overhead wires or third rail. **Rear access road** adds an optional road connection behind the building.

To edit a placed depot, open its window and select **Configure**. Change the layout only on an empty depot with all external connections removed. Changing halls can remove entrances. Reopen the depot after applying a change and check the halls and connections before sending vehicles.

## Using stations

Choose a [station and track split](../README.md#playing) before placement. Passenger-only games can keep using **Light Rail Station**. For freight, choose **Light Rail Cargo Station** or **Light Rail Combined Station**, connect a supplier to a destination that accepts its goods and assign a tram that carries the selected cargo. At Combined stations, check that each line uses a terminal for its service. See [Configure](station-reconfiguration.md) for later changes.

A line chooses a valid path, which does not necessarily use both tracks. Select terminals or place waypoints when you need a specific path. Vehicles must fit the platform length.

## Optional example mod

The [Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/) provides optional examples. Enable an example mod alongside Core. The developer kit contains documentation and source files and is not directly installable.

## Connecting an Underground Interchange

In **Light Rail**, choose **Underground Interchange Station**. Set **Entrance type** to Compact, Plaza or Central Hall and leave room for the [entrance footprint](../README.md#underground-interchange). Use the yellow guides to connect pedestrian paths. Each access point has a 200 m catchment radius. Choosing a larger entrance adds access points without increasing platform capacity. Existing interchanges without an entrance choice keep their original entrance.

## Compatibility

The technical core mod ID is `mrnickert_ultimate_metro`. This release does not migrate development saves. Use a separate save copy when checking an existing test world. Mods replacing the same native construction UI may conflict. The UI integration needs checking after game updates.

Public API v1 updates remain backward compatible. Breaking contract changes will use a new API version alongside v1. See the [compatibility policy](compatibility.md).

Do not remove the core from a save containing its stations or infrastructure. Do not remove an asset mod while its stations are still present in the save.
