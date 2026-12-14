# Modular tracks · Station API v1

These two source files demonstrate a player-configurable Surface or Elevated station. Side and island platforms use the same symmetric deck and roof modules. Both shelter roles are disabled.

1. Copy both files into your own mod's `content/` folder. Choose a new construction ID and keep any older IDs available to saved games.
2. Replace `my_light_rail_mod` in the description's update script reference with your mod ID. If you rename the script, update that reference too. Leave Core model and module IDs intact.
3. Declare the [Core dependency](../../docs/station-api-v1.md#dependency) using the first distributed revision that includes this extension.
4. To limit player choices, pass matching [capabilities](../../docs/station-api-v1.md#player-configurable-stations) to the menu helper and builder. Check the [island module rules](../../docs/asset-kit-v1.md#configurable-station-modules) before replacing the deck.

The in-game check on `303afd0` confirmed this example's roofs and native editing. For your own design, place a four-track station and open [Configure](../../docs/station-reconfiguration.md) in its information window. Try both platform arrangements. Inspect stairs, boarding faces and canopy clearance. Verify connections and save/reload. Use separate construction and script names if you also include the fixed example.
