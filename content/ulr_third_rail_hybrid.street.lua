-- Use the plain bed on a crossover. Only a native single mast adds a conductor.
local style=require "mrnickert_ultimate_metro::/ulr_rail_style.lua"
local assets=require "mrnickert_ultimate_metro::/ulr_third_rail_assets.lua"
function data()
 local result=style(false)
 result.catenary.catenaryPoleDistance=assets.poleDistance
 result.catenary.catenaryPoleModel="mrnickert_ultimate_metro::/ulr_third_rail_hybrid_pole.mdl"
 for _,key in ipairs({"catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do
  result.catenary[key]="mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
 end
 result.materials.catenaryMaterial="mrnickert_ultimate_metro::/ulr_third_rail_wire.mtl"
 return result
end
