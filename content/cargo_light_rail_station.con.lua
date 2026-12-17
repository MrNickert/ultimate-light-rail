local config=require "mrnickert_ultimate_metro::/cargo_station_config.lua"
function data()
 return config.describe(_,false)
end
