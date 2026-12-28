-- Match lightrail_single_station's one-way STREET, including 40 km/h.
local profile=require "mrnickert_ultimate_metro::/station_power_profile.lua"
function data()
 local p=profile(_,true,false)
 p.availability.yearFrom=1925
 local lane=p.laneConfigs[2]
 lane.speed=40/3.6
 lane.offset=0
 p.laneConfigs={lane}
 p.cost=60
 p.maintenanceCost=10
 return p
end
