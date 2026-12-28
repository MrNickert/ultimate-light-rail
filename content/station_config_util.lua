-- UI adapter: clean order 1=underground, 2=surface, 3=elevated.
-- New designs call the versioned API directly with named placements.
local levels=require "mrnickert_ultimate_metro::/underground_levels.lua"
local api=require "mrnickert_ultimate_metro::/station_api_v1.lua"
local standard=require "mrnickert_ultimate_metro::/station_standard_kit.lua"
return function(capture,params,useCompactEntrance)
 params=params or {}
 local lengths={40,60,80,100,120}
 local placementIndex=tonumber(params.placement)
 local placement=placementIndex==1 and "underground" or (placementIndex==3 and "elevated" or "surface")
 local level=-(tonumber(params.depth) or 1)
 local length=lengths[tonumber(params.platformLength) or 3] or 80
 local isThrough=tonumber(params.stationType)==1
 local variable=require "mrnickert_ultimate_metro::/station_variable_config.lua"
 local spec={placement=placement,stationType=isThrough and "through"or "terminus",platformLength=length,
  turnback=isThrough and tonumber(params.turnback)==2,fence=placement~="underground"and tonumber(params.fence or 2)~=1}
 local options=variable.read(params,spec)
 if options then
  -- Private passenger choice. Never infer this from shared save or creator parameters.
  spec.compactEntrance=useCompactEntrance==true
  -- Only bundled Surface stations can fan out from one track into a double port here.
  spec.splitGround=placement=="surface" and options.tracks==1 and not options.oneWay
   and capture and (capture.passengerPower==true or capture.cargoPower==true)
  return require("mrnickert_ultimate_metro::/station_variable_builder.lua").build(spec,params,options)
 end
 return api.buildStation({
  apiVersion=1,
  placement=placement,
  stationType=isThrough and "through" or "terminus",
  platformLength=length,
  platformTracks=2,
  undergroundLevel=placement=="underground" and levels.trackZ(level) and level or nil,
  turnback=isThrough and tonumber(params.turnback)==2,
  fence=tonumber(params.fence or 2)~=1,
  design=standard(placement),
 },capture,params)
end
