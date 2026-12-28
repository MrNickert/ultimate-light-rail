-- No default decoration. The native upgrade assigns the third rail on the chosen side.
local profile=require "mrnickert_ultimate_metro::/ulr_rail_profile.lua"
function data()
 local result=profile(false)
 result.laneConfigs[1].speed=110/3.6
 result.streetStyle="mrnickert_ultimate_metro::/ulr_n01.street"
 result.menuCategory={categories={}}
 return result
end
