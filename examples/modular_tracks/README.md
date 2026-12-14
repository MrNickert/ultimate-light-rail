# Modular tracks · Station API v1

These two source files demonstrate a player-configurable Surface or Elevated station. They use Core's symmetric platform module for both side and island platforms, with a separate island canopy and no island shelter.

1. Copy both files into your own mod's `content/` folder. Choose a new construction ID and keep any older IDs available to saved games.
2. Replace `my_light_rail_mod` in the description's update script reference with your mod ID. If you rename the script, update that reference too. Leave Core model and module IDs intact.
3. Declare the [Core dependency](../../docs/station-api-v1.md#dependency) using the first distributed revision that includes this extension. These are source examples, pending in-game validation.
4. To limit player choices, pass matching [capabilities](../../docs/station-api-v1.md#player-configurable-stations) to the menu helper and builder. Check the [island module rules](../../docs/asset-kit-v1.md#configurable-station-modules) before replacing the deck.

In TF3, try four tracks with both platform arrangements. Inspect stairs, boarding faces and canopy clearance. Verify connections and save/reload. Use separate construction and script names if you also include the fixed example.
