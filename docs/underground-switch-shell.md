# Underground crossover shell correction

## Evidence and scope

The reported screenshots were confirmed to show Underground Interchange, whose levels use Through with Turnback. Each native 10m underground extension includes a central plinth and pillars; the two ULR crossover movements occupy the same centre space. Native end-wall green faces are at local x=0, exactly on ULR's internal connection plane. The camera-dependent grey/green patches are consistent with competing surfaces at that tunnel seam. Engine-generated seam geometry and the actual flicker still require in-game confirmation.

## Change

The shared underground concourse opts Through-with-Turnback into a visual shell correction. Only extension models outside the platform footprint, inside the two 30m crossover sections, are replaced with an original rigid 10m section with native trackbed, perron tiles, edge trim, wall and ceiling materials. Its UV projections follow measured native surface density and orientation; it does not reuse the bridge-atlas UVs of the initial test block. Original extension colliders, furniture and passenger lanes are retained. The visible native end-wall origin moves 3cm toward the station; network connection positions do not move. Native lower platform-side cutouts receive two green-material panels 5mm behind the front face, leaving the central 8m tram opening untouched. No native mesh buffers or textures are bundled: all new geometry is authored here and references engine materials.

Underground Interchange uses the same helper. Standard Terminus, Through without Turnback, legacy construction outputs and external v2 architectural assemblies are not redesigned. No lane, station terminal, connection, terrain, collision volume, cost or save parameter changes are introduced. A free Through connection remains open; it is not plugged with a wall.

## Tests

- All original native regression tests pass without editing an original test.
- 20 targeted shell cases: five platform lengths, normal/centred concourse and surface/internal entrance. No pillar-bearing section remains in crossover space; a 2.7m-wide tram envelope clears the new rigid surfaces.
- 76 complete functional outputs match the pre-fix baseline, including interchanges with 1-4 levels and mixed lengths/angles.
- 72 original default/legacy full snapshots remain byte-for-byte identical.
- Package validation passes with 121 files, including six original model/mesh resources for the new section and side fillers. Their actual vertex/index buffers, triangle winding, UV areas, tangent frames and clear tram envelope are checked.

## In-game validation

Place a new Underground Interchange or Underground Through with Turnback. Ride through both switch sections and inspect the green walls while changing camera position. Connect its free ports to tunnels before assessing external tunnel continuity. Check platform/furniture joins and switch-space ceiling/walls from both directions.

Existing station geometry is stored in the save. Changing a supported configuration value and changing it back should regenerate it with the updated builders; this needs in-game confirmation. Rebuilding the station is the fallback. No automatic migration is added and the deployed files do not rewrite existing stations themselves.

## In-game feedback

The first correction was confirmed to stop flickering on a newly built interchange. Its bridge-concrete finish differed from the station; the follow-up replaces that finish with native station materials and measured UVs. The fixed grey platform-end patches are addressed with side fillers. Both follow-up visual results still need in-game confirmation. Refreshing existing stations via configuration has now been confirmed in game; some expansions can still be rejected for collision. No collision checks are bypassed.

## Follow-up: straight rail visuals and edit angles

In-game testing confirmed the green platform-end finish and refreshing an existing station via configuration. Replacing the native switch-space extension also removed its embedded straight rails. The concourse now draws rail visuals for both straight vehicle lanes, restricted to the two 30m sections outside the platform footprint. The original hall supplies the platform rails, so those are not duplicated. Vehicle lanes, terminals and ports remain unchanged.

Five lengths are checked for exact, gap-free coverage of all four straight rails across both switch sections. A persisted interchange edit sequence (90, 45, 0, 135, 0 degrees) produces the correct layer axes in the builder. Values are 1-based choice indices; angles are relative to the construction frame, not the camera.

The reported angle test involved adding a second level to a one-level station connected on one side. The session log contains five ProposalData error: Collision messages. The native edit UI updates its displayed selection optimistically and can retain it after a rejected replacement; the log does not identify which angle was clicked for each failure. No angle remapping or collision bypass is implemented. Actual GUI behaviour on an unconnected station still needs verification before calling this a proven angle-conversion bug.
