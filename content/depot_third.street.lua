local build = require "mrnickert_ultimate_metro::/ulr_rail_style.lua"

function data()
    local style = build(false)
    style.railTrackWidth = 1.28
    style.trackStraightModel = {
        "mrnickert_ultimate_metro::/depot_rail_2m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_4m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_8m.mdl",
        "mrnickert_ultimate_metro::/depot_rail_16m.mdl",
    }
    -- Same powered profile, including the depot straight strips. Suppress only the overhead.
    for _, key in ipairs({"catenaryPoleModel", "catenaryMultiPoleModel",
                          "catenaryMultiInnerPoleModel", "catenaryMultiGirderModel"}) do
        style.catenary[key] = "mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
    end
    style.materials.catenaryMaterial = "mrnickert_ultimate_metro::/ulr_third_rail_wire.mtl"
    return style
end
