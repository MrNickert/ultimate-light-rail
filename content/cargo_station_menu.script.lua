local config=require "mrnickert_ultimate_metro::/cargo_station_config.lua"
function data()
 return {
  checkSplitFn=function(capture,p)
   local n=config.tracks(p or {})
   if n~=capture.tracks then return "Hidden" end
   return n==2 and "Disabled" or "Enabled"
  end,
  checkFixedFn=function(_,p)
   p=p or {}
   return tonumber(p.placement)~=1 and config.tracks(p)<=3 and "Disabled" or "Hidden"
  end,
  checkFourFn=function(_,p)return config.tracks(p or {})==4 and "Enabled" or "Hidden" end,
  checkSixFn=function(_,p)return config.tracks(p or {})>=5 and "Enabled" or "Hidden" end,
  checkTurnbackFn=function(_,p)return tonumber((p or {}).stationType)==1 and "Disabled" or "Hidden" end,
 }
end
