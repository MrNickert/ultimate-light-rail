local build=require "mrnickert_ultimate_metro::/ulr_double_rail_test.lua"
function data()
 return {updateFn=function(_capture,params)return build(params)end}
end
