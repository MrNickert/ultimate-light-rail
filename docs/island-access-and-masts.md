# Island access and Elevated mast support

## Ground Through: native metro access

Layouts without a street-facing outer platform use the existing default ULR Underground entrance. Its model, decorations, stairs and native passenger curves retain their authored scale: all source model bases and route tangents are unchanged, with translation only. The rejected scaled external platform/underpass cell is no longer generated. The stair modules on physical platforms remain full-size native 40m modules.

The native entrance finishes at -12m; the platform underpass is approximately -7.85m. Two separate stair flights outside the native central stairwell rise to the underpass depth and merge into one shared corridor. The shared segment is emitted once. The corridor joins the existing underpass beneath the tracks; all terminal faces remain publicly reachable.

The native entrance terrain cutout, paving, explicit colliders and terrain alignment are reused. The station body keeps its own terrain alignment rather than flattening or painting a full-width strip out to the road. Snapping uses the native entrance frontage (local Y=8). Its full-size landscaping footprint requires more road-to-track space: the new road snap line is 10m further from the station body than for the previous 20m entry test. It is not squeezed into the old entry footprint.

## Elevated

The accepted continuous 1.3m mast-support shoulders are retained exactly. The new Ground-only entrance path does not change any Elevated output, including its snap frame, pedestrian lanes, models, terrain or supports.

## Tests

- 72 targeted cases: public reachability to all terminals, unchanged vehicle lanes/stop identities, all native entrance/decor transforms and native stair curves translated without scaling, native street frame and retained terrain alignment.
- Full Elevated results match the pre-change baseline in every targeted case.
- 210 Ground layouts validate complete native platform stair modules, the full-scale metro entry where required, and existing Crossing connection checks.
- 488 variable layouts, 264 safety layouts and the original native regression suite pass.
- All 72 original default/legacy full station snapshots remain identical.
- Package check passes with 122 files. One internal helper is added; no API or user parameter is added.

## In-game validation

Test a new Ground Through station with island platforms and underpass access. Snap the metro frontage to a straight road; inspect its full-size appearance, terrain opening and connection to the perron underpass. Confirm passengers enter and reach every island. Test shorter platform lengths and multiple track counts if useful. Normal collision checks remain active.

Existing construction IDs and parameters remain valid. Reconfiguring an existing station regenerates its architecture, but the larger entrance footprint may cause a collision, requiring relocation or a new placement. No automatic migration or forced replacement is added. Nothing is published automatically.
