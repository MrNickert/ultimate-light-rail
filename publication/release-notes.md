# Ultimate Light Rail 2.5.0

## Revision 140

Station API v2 now supports passenger, freight and mixed stations. Creators can select freight tracks independently on each level. Every other track continues to serve passengers.

Set `revisionMin=140` when using `layers[].cargoTracks`. Track numbers start at 1 on each level. Omit the field for existing passenger layouts. Station API v1 is unchanged.

The parallel track builder can identify double approaches on fixed v2 stations through a dedicated Core template. The approach keeps the native tram profile.

# Ultimate Light Rail 2.4.0

## Revision 138

Adjusted the levels of detail for four depot models.

## Revision 137

From 1940, you can build a Light Rail Depot with a Tram hall, a Light Rail hall or both. Connect the Tram hall to a street with tram tracks and the Light Rail hall to Light Rail Track. Both halls dispatch trams. TF3 checks which trams can run on rail when you buy vehicles for the Light Rail hall.

Choose up to two decorative sidings per hall, select overhead wires or third rail for the Light Rail hall and add an optional rear access road. Change the layout only when the depot is empty and disconnected.

Existing native tram depots and Station APIs v1 and v2 remain unchanged.

## Revision 135

Third Rail stations once again have a sloped gravel bed that matches the connecting track. The third rail runs continuously along the final 10 m of the approach. This update also addresses the misleading red connection indicator and refreshes the Light Rail toolbar and line filter icons.

Station APIs v1 and v2 remain unchanged.

## Revision 131

In Double mode, ULR can now connect the second track at compatible station entrances once the first track snaps into place and both tracks align. At stations with Third Rail, the third rail continues through the last 10 m of the approach without the extra raised ballast bed. You may see a step in the track bed or gaps beneath the supports.

Station APIs v1 and v2 remain unchanged.

## Revision 123

In **Light Rail > Tools**, select **Third Rail** to replace overhead wires on the chosen side of Light Rail Track. The speed limit becomes 110 km/h. **Overhead Wires** removes the third rail from either side and restores the 100 km/h limit. Existing fences stay in place.

Choose **Power supply** separately on built-in configurable Passenger, Cargo, Combined and Underground Interchange stations. Choose before connecting track, as TF3 may reject later changes on connected stations. The setting applies to all levels. Overhead wires remain the default. Station speeds and Station APIs v1 and v2 are unchanged.

## Revision 94

Fixed gaps along the edges of curved bridges built with Light Rail Track. New track uses a 4 m profile and keeps the existing 5 m spacing between track centers.

Existing track can keep its wider profile. If you see a step in the track bed where old and new sections meet, use the in-game upgrade tool on the older section.

## Revision 93

Light Rail now uses tighter spacing in the native Road/Rail group to preserve its original width in normal and sandbox play. The adjustment leaves button sizes unchanged. Whether this prevents missed clicks on part of the bulldozer button still needs in-game testing.

## Revision 92

Underground Interchange now has two straight walking routes across Plaza, with four street connections and matching 16 m planters. Central Hall connects eight street entrances to a path around the fountain. Diagonal paths lead to the ring, with branches to the stairs.

Station API v1 and v2 remain unchanged.

## Revision 90

Choose glass **Platform canopies** on Surface passenger stations and a **Station hall** at Surface passenger termini. Both options start on for new eligible builds. You can switch them independently in **Configure**. Yellow guidance strips and planters complement the glasswork. Surface underpasses that need a separate street entrance now use Compact.

Night lighting covers the new halls, covered and open passenger platforms on the surface, and the Compact, Plaza and Central Hall entrances.

**Configure** now sits below the station's maintenance costs. The more compact settings panel includes a close button and shows all five platform lengths. The Light Rail construction button hides alongside the native buttons while you edit stations or remove modules.

Station API v1 and v2 remain unchanged.

## Ultimate Light Rail 2.1.3

## Revision 89

Plaza and Central Hall now use simpler models when viewed from a distance. The close-up models are unchanged. Light Rail filtering uses the native `filterLineCarriers` function and no longer calls the deprecated `line_util.filterLine` function.

The owner confirmed the Light Rail and Tram filters and the entrance model transitions in TF3 on revision 89. Mod Hub reported zero errors and five warnings, all related to base-game texture references.

## Ultimate Light Rail 2.1.2

## Revision 88

The Compact, Plaza and Central Hall entrances now use two shared 64 × 64 glass textures. This resolves six Mod Hub validation errors while keeping the glass material settings unchanged. Station layouts, pedestrian routes and both Station APIs are unchanged.

Mod Hub reported zero errors and eight warnings. Five refer to texture formats in the base game, two concern the mesh size at the lowest level of detail for Plaza and Central Hall, and one flags the deprecated `line_util.filterLine` function.

## Ultimate Light Rail 2.1.1

## Revision 87

Passengers can now enter a Surface station from either adjacent street when both sides have an outside platform. Each outside platform has three pedestrian connections. Passengers can reach the other platforms through the station’s underpass or level crossings.

Termini keep their head entrance and gain side access wherever there is an outside platform. Standalone Elevated stations also open onto the opposite side of the plaza below the tracks.

Configurable Station API v1 stations inherit the fix. Station API v2 creators retain control of their entrances. Existing station settings and API requirements are unchanged.

## Ultimate Light Rail 2.1.0

## Revision 86

Choose **Entrance type** when building an Underground Interchange with one to four layers. The entrance can fit a small street corner or serve a station with several pedestrian approaches.

| Entrance type | Footprint | Street stairways | Pedestrian connections |
| --- | --- | --- | --- |
| Compact | 16 × 16 m | 1 | 1 |
| Plaza | 32 × 32 m | 2 | 2 |
| Central Hall | 48 × 48 m | 4 | 8 |

Use the yellow guides to connect pedestrian paths. Each access point has a 200 m catchment radius. Choosing a larger entrance adds access points without increasing platform capacity. Existing interchanges without an entrance choice keep their original entrance.

This update also corrects the English and Dutch layer labels and two Dutch descriptions. Station API v1 and v2 are unchanged.

## Ultimate Light Rail 2.0.1

## Revision 85

Ultimate Light Rail 2.0.1 restores missing stairs at surface underpasses in stations with custom platforms, including Arcspan. The central 40 m uses native paving so the stairs stay visible. No Arcspan update is required.

The fix applies to both Station API v1 builders. Existing minimum Core revisions and station parameters are unchanged.

## Ultimate Light Rail 2.0.0

## Revision 84

Light Rail Cargo Station handles goods on every track. Light Rail Combined Station lets passenger and freight services share a station on separate tracks. Select the total track count first, then choose how many of the highest-numbered tracks carry freight. Four tracks with one cargo track give passengers tracks 1–3 and goods track 4.

- Surface and Elevated support 1–6 tracks for Cargo and 2–6 for Combined. Underground uses one two-track level. Combined assigns one track to each service there.
- Through Combined stations automatically include turnback switches for access from both directions.
- Freight platforms use a dedicated loading surface. Passenger furniture is spaced along variable-length Surface and Elevated platforms, clear of the stair openings.

Both stations are built into Core. Station APIs v1 and v2 and the Layout Explorer continue to support passenger stations only.

## Revision 83

Ultimate Light Rail 2.0.0 brings one to six tracks to modular v1 stations, independent Ground and Elevated layouts to fixed v2 interchanges, and an interactive Creator Hub. Double placement now supports starting both rails at an open ULR Tram Track end. Light Rail Tools and dedicated filters remain available.

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track. Vehicle routing across these joins remains unverified.

## Revision 82

Ultimate Light Rail 1.5.0 adds a dedicated Tools menu for fences, native railway signals and compatible signal mods. Light Rail filters separate ULR services from ordinary trams and trains in line management, vehicle management and statistics.

## Revision 81

Ultimate Light Rail 1.4.1 adds Simplified Chinese UI and corrects door orientation at terminus stations and through stations with Turnback while preserving stop positions. Native-style contact wires and hangers align station connections with Tram Track, including Arcspan. Forward-only routes remain unchanged; existing compatibility and Station API contracts are preserved.

## Revision 80

- Separate **Tram Track** and **Light Rail Track** entries with new icons and previews.
- Native TRACK Light Rail supports continuous Single/Double building, 5 m Double centers and native railway signals.
- Light Rail starts without automatic fences. Revision 80 offered manual fences in Rail Tools. Revision 82 moves the fence to **Light Rail > Tools**. Original Tram and station fence options remain available.

Manual fences do not guarantee clean contours at splits or junctions. Mixed STREET/TRACK endpoint connections are not promised. Double placement uses separate native commands and does not guarantee atomic Undo. Existing compatibility promises and Station API v1/v2 contracts remain unchanged.

## Revision 78

Ultimate Light Rail 1.3.0 adds a public multi-level station builder to Station API v1. Add-on creators can combine levels with separate designs and platform lengths into one station with shared passenger routes. Existing station add-ons remain compatible.

## Revision 73

Ultimate Light Rail 1.2.2 adds a dedicated Light Rail filter to the line manager. It shows lines serving Ultimate Light Rail stations or compatible add-on stations. Light Rail lines also remain available under the standard Tram filter.

## Revision 70

Ultimate Light Rail 1.2.1 improves road snapping for stations. Surface through stations align along the platform side, and surface termini snap at the end plaza. Elevated stations can align parallel or perpendicular to the road. The Underground Interchange entrance stays aligned with the street when the first level rotates.

## Revision 68

Surface through stations can now use paved pedestrian crossings at both platform ends. Choose Crossing under Platform access to replace the stairs with level access between platforms. Underpass remains the default.

## Revision 66

Platform capacity now scales with platform length at 35 waiting passengers per 20 m per track. Each Interchange layer uses its own platform length.

## Revision 65

- Added the configurable Underground Interchange with up to four layers and internal transfers.
- Added optional Turnback crossovers to both ends of through stations.
- Station API v1 and the existing example mod retain their public contract.

- Dedicated Light Rail construction menu with the native tram depot, fenced track and registered stations in one searchable catalogue.
- Surface, underground and elevated stations; through and reversing terminus layouts.
- Two platform tracks and 40/60/80/100/120m platform lengths.
- Integrated terminus crossovers and pedestrian access using native game assets.
- Bundled stations and public light rail track available from 1925.
- Public Station API v1, shared menu helper and modular 20m component interface.
- English documentation, standalone API examples and a developer kit.

API v1 updates and extensions remain backward compatible with the documented contract. Breaking changes will use a new API version alongside v1.
