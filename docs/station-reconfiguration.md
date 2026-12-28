# Reconfiguring built ULR stations

On the built-in configurable Passenger, Cargo, Combined and Underground Interchange stations, **Power supply** applies to the entire station. **Overhead wires** is the default for stations without a saved choice. Choose **Third rail** before connecting track where possible. TF3 can reject changes to several settings after connection. Check the applied setting after each attempt. The [free-track tools](native-single-double-builder.md#third-rail-on-free-standing-track) change adjacent Light Rail Track separately.

Select a station you own and choose **Configure** in its information window. The configurable passenger, Cargo and Combined stations, the previous two-track passenger station and the Underground Interchange expose their settings through TF3's `postConstructionModifiable` interface. Legacy stations keep their original options. Loading a save does not convert an existing passenger station to cargo.

For the configurable **Light Rail Station**, choose **Surface** to switch **Platform canopies** on or off. With **Terminus** selected, you can also toggle **Station hall** independently. New placements default to Yes where available. TF3 can remember a previous selection. Existing stations without saved values keep these options off. Use the **×** beside the first setting to close the panel.

At an Underground Interchange, allow room for the [selected entrance](../README.md#underground-interchange) and check pedestrian paths along the yellow guides after a change. Loading a station without a saved entrance type preserves its original entrance.

At a Combined station, check **Cargo tracks** after changing **Tracks**. The highest-numbered tracks serve cargo, so changing the total can move the boundary between services. Underground fixes the split at one track each. Through always uses Turnback. Recheck the terminal assigned to each line after changes.

TF3 normally shows its configuration button for constructions with slots. ULR adds **Configure** below the maintenance costs for eligible slotless stations using the station window's `MaintenanceBar`. The `StationGroupEowExtensionPoint` plugin provides a fallback. ULR deduplicates interchange subconstructions and leaves construction changes to TF3.

TF3 reads the saved construction parameters, applies the chosen values, creates a replacement proposal and submits it with `ignoreErrors=false`. Normal engine placement/error checks remain active. This does not bypass collisions or force changes through connected infrastructure. The native interface may apply each setting immediately rather than presenting a combined preview.

For [modular creator stations](station-api-v1.md#player-configurable-stations), the player must own the slotless construction, its menu category must include `ulr_stations`, and both `ulrPlacement` and `ulrTrackCount` must declare `postConstructionModifiable=true`. The v1 menu helpers supply these settings. Sharing the menu category alone leaves a station unchanged. Fixed v2 designs keep `params={}` and receive no extra controls.

For parameter-only editing of eligible stations, a narrow wrapper of the native `getActionParams` supplies a layer config before the module category applies its default white screen. Surface and Elevated use normal colours. Underground and Underground Interchange set native `undergroundMode` and reuse the engine's underground white-screen styling. Existing explicit layers, ordinary placement, modules, other constructions and the native merge with player-selected layers are retained.

## In-game validation

The product owner confirmed native editing on the modular v1 example in local build `303afd0`. The game log reported general availability of Configure for editable ULR stations. An earlier check on `87402ee` confirmed placement only for Arcspan revision 8 and Skyfold revision 6.

### Remaining checks

- Change a Combined station from two tracks with one cargo track to four with two cargo tracks. Verify both services, terminal assignments and the split after reloading.

- Select both an existing saved station and a newly placed station; open configuration with mouse/keyboard and controller where available.
- Change length, fences, track count, connection count and island platforms for Surface/Elevated; verify geometry, connected roads/tram tracks, lines, stops and alternative stops after each change.
- Load an interchange built before revision 86. Check its original entrance, then change entrance type where space permits. Reconnect paths if needed and check passenger access after saving and reloading.
- Exercise Through/Terminus, access mode, underground depth/angle and Underground Interchange levels/lengths. Large geometry changes may be rejected or need external connections adjusted.
- Attempt expansion into an obstructing construction and confirm the original station remains when TF3 rejects the change. Verify visible menu values after rejection.
- Save and reload. Confirm that settings persist, eligible modular stations can be edited and fixed stations retain their layout.

Check line assignments after reducing the number of terminals.
