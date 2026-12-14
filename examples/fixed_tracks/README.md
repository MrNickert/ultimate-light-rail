# Fixed tracks · Station API v2

This example builds an 80 m Surface terminus with four tracks, two island platforms and two connection groups. The creator fixes the layout. The player places and rotates the station.

1. Copy both source files into your own mod's `content/` folder. Give this layout a new construction ID. Even an explicit two-track profile can change previously saved approaches.
2. Replace `my_light_rail_mod` in the description's update script reference with your mod ID. Use distinct script and construction names if you also include the modular example. Keep the script reference in sync.
3. Declare the Core dependency using the first distributed revision supporting [fixed track layouts](../../docs/station-api-v2.md#fixed-layouts-with-one-to-six-tracks).

The script calls `describeLayout()` to place the two decks and connect four waiting lines through a shared end platform. Two `site.pads` entries paint the operating footprint and the entrance area. Recalculate the end platform, paths, entrance and pads if you change the profile, length or layer frame. Keep `params={}` so the layout stays fixed after placement.

The in-game check on `303afd0` confirmed this example's painted ground. In TF3, check both approach connections, all four stopping positions, walking routes from the entrance and boarding on each island face. Check that line assignments survive save/reload.
