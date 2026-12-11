# Native ULR Single/Double Track Builder

Current implementation and validation notes: [Native ULR Light Rail builder](native-light-rail.md).

ULR Light Rail adds only **Tracks: Double / Single** to the native toolbar.
The extra rail is placed to the **left of the drawing direction**.
Double defaults to two native railway edges at **5 m** centers, matching the native
tram/station connection at +/-2.5 m. The 6 m paving width and accepted single-track
pole/rail/signal placement are retained. The multi-track profile uses a thin tram
support wire, bare tram masts and no center mast; native parallel-strip grouping suppresses inner
fences through the skipSameInParallelStrip decoration flag. The rail-only fence
is moved outward by 0.5 m, leaving the original Tram fence definition unchanged.

The native Tram builder is still selected through its separate ULR Tram catalogue
entry. Parallelism/Parallel Tracks extras are hidden only for ULR Light Rail and
their parallel jobs are disabled while that resource is active. Native height,
mode and alignment controls are retained. Existing station/API and ULR Tram
resources have not changed. The accepted Parallelism drawing/build lifecycle is
unchanged; visual grouping and the 5 m tram connection require the next game check.
