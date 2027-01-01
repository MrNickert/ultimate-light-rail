-- Core Cargo and Combined stations also provide their own platform finish.
local station=require "mrnickert_ultimate_metro::/station_config_util.lua"
local config=require "mrnickert_ultimate_metro::/cargo_station_config.lua"
local finish=require "mrnickert_ultimate_metro::/cargo_platform.lua"

local cargoTerminal=require "mrnickert_ultimate_metro::/cargo_terminal.lua"

return function(capture,params,mixed)
 local p={}
 for key,value in pairs(params or {})do p[key]=value end
 local through=tonumber(p.stationType)==1
 if mixed then
  p.ulrTrackCount=config.tracks(p)
  -- Otherwise a two-track through station dedicates a single direction to
  -- each service. Reuse Core's bidirectional crossover layout instead.
  p.turnback=through and 2 or 1
 end
 local result=station(capture,p)
 local sub=result.subconstructions[1]
 local terminals=sub.station.terminals
 local n=#terminals
 local count=n
 if mixed then
  local selected=tonumber(p["ulrCargoTracks"..n]) or 1
  count=math.max(1,math.min(n-1,math.floor(selected)))
 end
 local length=({40,60,80,100,120})[tonumber(p.platformLength) or 3] or 80
 local surface=tonumber(p.placement or 2)==2
 local underpass=surface and through and tonumber(p.ulrPlatformAccess)~=2
 local faces={}
 for i=n-count+1,n do faces[#faces+1]=cargoTerminal(sub,terminals[i],length,underpass) end
 finish(sub,faces,length,underpass)
 if capture and capture.cargoPower==true and tonumber(p.ulrPowerSupply)==2 then
  require("mrnickert_ultimate_metro::/station_surface_power.lua")(result,p)
 end
 return result
end
