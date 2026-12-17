local build=require "mrnickert_ultimate_metro::/cargo_station.lua"
function data()
 return {
  cargoFn=function(capture,params)return build(capture,params,false)end,
  combiFn=function(capture,params)return build(capture,params,true)end,
 }
end
