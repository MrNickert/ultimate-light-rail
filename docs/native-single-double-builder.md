# Native ULR Single/Double Track Builder

Current implementation and validation notes: [Native ULR Light Rail builder](native-light-rail.md).

**Light Rail Track** adds **Tracks: Double / Single** to the native toolbar.
Double is the default: two native railway edges at **5 m** centers, with the extra
rail to the **left of the drawing direction**. Its live preview and combined
collision validation precede confirmation. The primary and extra rail are placed
in two separate commands; failure can leave only the primary, and atomic undo is
not guaranteed.

New Light Rail has **no automatic fences**. Add or remove them with the dedicated
ULR fence entry in **Light Rail > Tools**. Native track editing/removal manages
these fences; switch/split overlap is not proven fixed. Native mast and wire
placement is accepted, without a requirement for a shared double-track structure.

The separate **Tram Track** catalogue entry, station resources and their original fence
options remain available. Parallelism extras are hidden only for ULR Light Rail;
native height, mode and alignment controls remain. Station API v1/v2 are unchanged.

When linking two open ULR Tram Track ends, start at each tram end and join the sections on Light Rail Track. In both Single and Double, TF3 may fail to snap if you finish on Tram Track. The Double test confirmed placement at both starts. Vehicle routing across the transition remains unverified.

Nick accepted the integrated main mod's functionality, including its UI, manual
fence tool, Single/Double continuation and latest icons and previews, in-game.
Independent source/package QA and post-install QA passed for the locally installed
main mod. The fence-contour and mixed endpoint limitations above remain.

## Third rail on free-standing track

In **Light Rail > Tools**, use **Third Rail** on ULR Light Rail Track without
a third rail. Select the side where the rail should run. The speed limit becomes
110 km/h. **Overhead Wires** removes the third rail from either side and restores
overhead wires and the 100 km/h limit. Both tools preserve existing fences.

If applying **Third Rail** to a mixed selection would remove, move or duplicate
an existing third rail, the entire action is blocked. Select only the sections
that still need a rail. For stations, use the separate [Power supply setting](station-reconfiguration.md).
