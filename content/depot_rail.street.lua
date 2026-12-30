local build = require "mrnickert_ultimate_metro::/ulr_rail_style.lua"

function data()
    local style = build(false)
    -- Match the switch blades to the embedded rails at +/-0.675 m.
    style.railTrackWidth = 1.28
    style.trackStraightModel = {
        "mrnickert_ultimate_metro::/depot_rail_2m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_4m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_8m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_16m.mdl",
    }
    return style
end
