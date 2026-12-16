# Mixed tracks · Station API v2

This example combines three parallel 80 m termini in one fixed station. The 2–4–4 label counts tracks from the lowest level upwards.

| Level | Tracks | Profile | Terminal positions |
| --- | ---: | --- | --- |
| Underground (−1) | 2 | Original outside platforms, explicit `platformWalkY`, no `layout` | 9–10 |
| Ground (0) | 4 | Two islands, two approach groups | 1–4 |
| Elevated (+1) | 4 | Two islands, two approach groups | 5–8 |

Core orders terminals by level 0, +1, −1, −2, −3, −4, skipping absent levels, then by track number within each level. The shared entrance connects to end halls, separate stairs up and down and a landing for each track.

## Try the example

1. Require `mrnickert_ultimate_metro` with `loadBefore=true`, `optional=false` and `revisionMin` set to `83` (ULR Core 2.0.0).
2. Copy `station.con.lua`, `station.script.lua` and `structure.mdl` into your mod's `content/` folder. Use unique resource names if combining examples. Update the script and model references to match.
3. Replace `my_light_rail_mod` in both Lua files with your mod ID. Keep the Core namespace in `structure.mdl`. The model uses Core’s concrete mesh for the structure and its world-mapped finish for the elevated deck.
4. Give each changed arrangement a new construction ID. Preserve older IDs, scripts, models and terminal assignments for existing saves.

Use the [v2 guide](../../docs/station-api-v2.md) to adapt the layout. Recalculate the structure, access paths and landings whenever you move a level or change its tracks. The Layout Explorer supplies layer geometry only.

Use this example as a functional starting point. Inspect the deck finish along the full elevated approach and check how each staircase meets the hall and street. The R2 example’s revised deck and stairs passed an in-game visual check with local Core revision 82.

For your design, check all three approaches, overhead and tunnel clearance, street snapping, transfers, boarding at all ten stops and line assignments after saving and reloading.
