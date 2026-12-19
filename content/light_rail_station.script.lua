local build=require "mrnickert_ultimate_metro::/station_config_util.lua"
function data()
 return {updateFn=function(capture,params)
  local result=build(capture,params,true)
  params=params or {}
  if (tonumber(params.placement)or 2)==2 then
   local hall=tonumber(params.ulrHall)==2 and (tonumber(params.stationType)or 2)==2
   local canopy=tonumber(params.ulrCanopy)==2
   local lighting=capture and capture.passengerLighting==true
   if hall or canopy or lighting then
    require("mrnickert_ultimate_metro::/station_surface_architecture.lua")(result,params,hall,canopy,lighting)
   end
  end
  return result
 end}
end
