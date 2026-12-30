local build = require "mrnickert_ultimate_metro::/ulr_rail_profile.lua"

function data()
    local profile = build(false)
    profile.menuCategory = {categories = {}}
    profile.streetStyle = "mrnickert_ultimate_metro::/depot_third.street"
    return profile
end
