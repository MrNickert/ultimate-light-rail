local station=require "mrnickert_ultimate_metro::/station_api_v1.lua"

function data()
 -- This symmetric deck fits both types of platform. Use a separate island
 -- model when a side platform has a wall, an edge strip or a one-sided bench.
 local deck={model="mrnickert_ultimate_metro::/platform20.mdl",moduleLength=20,scaleLength=true,scaleWidth=true}
 local roof={model="mrnickert_ultimate_metro::/platform_roof20.mdl",moduleLength=20}
 local spec={apiVersion=1,design={apiVersion=1,id="example_modular",components={
  platform=deck,islandPlatform=deck,
  canopy=roof,islandCanopy=roof,
  shelter=false,islandShelter=false,
 }}}
 return {updateFn=function(capture,params)
  return station.buildConfigurableStation(spec,capture,params)
 end}
end
