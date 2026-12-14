# Reconfiguring built ULR stations

The built-in configurable station, the previous two-track light-rail station and the Underground Interchange opt their existing parameters into TF3's `postConstructionModifiable` interface. A `StationGroupEowExtensionPoint` plugin adds the Configure action to player-owned ULR stations: the installed native station window gates its button on `construction.slots > 0`, which excludes our slotless constructions. The plugin delegates to the existing native configuration action and never mutates construction data. It deduplicates interchange subconstructions and excludes external assets, including those sharing ULR's menu category. Select an existing station and use Configure in its information window. Previously placed stations use the updated resource description after loading with the new mod; no automatic rebuild or save migration is added. Legacy two-track stations retain their original options.

TF3 reads the saved construction parameters, applies the chosen values, creates a replacement proposal and submits it with `ignoreErrors=false`. Normal engine placement/error checks remain active. This does not bypass collisions or force changes through connected infrastructure. The native interface may apply each setting immediately rather than presenting a combined preview.

Only three ULR-owned construction descriptions and the additive station-window plugin change at runtime. Station API v1/v2, shared builders, external descriptors, default values and resource identifiers are unchanged. No native recipe is replaced. External stations do not gain editable controls from sharing ULR helpers or its menu category.

For parameter-only editing of our player-owned stations, a narrow wrapper of the native `getActionParams` supplies a layer config before the module category applies its default white screen. Surface/Elevated use normal colours. Underground and Underground Interchange set native `undergroundMode` and reuse the engine's underground white-screen styling. Existing explicit layers, ordinary placement, modules, other constructions and the native merge with player-selected layers are retained.

## In-game validation required

- Select both an existing saved station and a newly placed station; open configuration with mouse/keyboard and controller where available.
- Change length, fences, track count, connection count and island platforms for Surface/Elevated; verify geometry, connected roads/tram tracks, lines, stops and alternative stops after each change.
- Exercise Through/Terminus, access mode, underground depth/angle and Underground Interchange levels/lengths. Large geometry changes may be rejected or need external connections adjusted.
- Attempt expansion into an obstructing construction and confirm the original station remains when TF3 rejects the change. Verify visible menu values after rejection.
- Save/reload, confirm settings persist and external API stations remain unchanged.

Offline tests verify the native UI contract and unchanged generation. They cannot establish engine collision outcomes or line reassignment after removing terminals.
