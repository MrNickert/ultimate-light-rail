-- Leave the normal rail bed and running rails intact through the crossing.
local style=require "mrnickert_ultimate_metro::/ulr_rail_style.lua"
function data()
 local result=style(false)
 result.catenary.catenaryPoleDistance=5.5
 for _,key in ipairs({"catenaryPoleModel","catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do
  result.catenary[key]="mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
 end
 result.materials.catenaryMaterial="mrnickert_ultimate_metro::/ulr_third_rail_wire.mtl"
 return result
end
