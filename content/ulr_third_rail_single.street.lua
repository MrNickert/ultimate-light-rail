local assets=require "mrnickert_ultimate_metro::/ulr_third_rail_assets.lua"
function data()
 local result=assets.style(false)
 result.catenary.catenaryPoleModel="mrnickert_ultimate_metro::/ulr_third_rail_single_pole.mdl"
 return result
end
