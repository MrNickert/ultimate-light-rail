local assets=require "mrnickert_ultimate_metro::/ulr_third_rail_assets.lua"
function data()
 local result=assets.template(false)
 result.menuCategory={categories={}}
 result.streetStyle="mrnickert_ultimate_metro::/ulr_third_rail_single.street"
 return result
end
