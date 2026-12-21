local assets=require "mrnickert_ultimate_metro::/ulr_third_rail_assets.lua"
function data()
 local result=assets.template(false)
 result.streetStyle="mrnickert_ultimate_metro::/ulr_third_rail_hybrid.street"
 result.menuCategory={categories={}}
 return result
end
