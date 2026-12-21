-- Independent native track and mast frames. Mirror only the local Y offset
-- of the conductor. The engine already chooses the side for the pole slot.
local M={offset=1.62,poleDistance=5.5}
local outer=M.offset+.09
local inner=M.offset-.09

function M.template(mirror)
 local profile=require "mrnickert_ultimate_metro::/ulr_rail_profile.lua"
 local result=profile(false)
 result.streetStyle=mirror and "mrnickert_ultimate_metro::/ulr_third_rail_mirror.street"
  or "mrnickert_ultimate_metro::/ulr_third_rail.street"
 result.laneConfigs[1].speed=110/3.6
 result.description.name="Third Rail (R51 TEST, 110 km/h)"
 result.description.description="Test only on ULR Light Rail Track. Can also replace vanilla tracks. One extra paid correction may follow. Undo separately. Electric operation is retained."
 return result
end

function M.style(mirror)
 local style=require "mrnickert_ultimate_metro::/ulr_rail_style.lua"
 local result=style(false)
 if mirror then
  result.trackStraightModel={"mrnickert_ultimate_metro::/ulr_third_rail_mirror_2m.mdl","mrnickert_ultimate_metro::/ulr_third_rail_mirror_4m.mdl",
   "mrnickert_ultimate_metro::/ulr_third_rail_mirror_8m.mdl","mrnickert_ultimate_metro::/ulr_third_rail_mirror_16m.mdl"}
  result.sleeperModel="mrnickert_ultimate_metro::/ulr_third_rail_mirror_span.mdl"
 else
  result.trackStraightModel={"mrnickert_ultimate_metro::/ulr_third_rail_2m.mdl","mrnickert_ultimate_metro::/ulr_third_rail_4m.mdl",
   "mrnickert_ultimate_metro::/ulr_third_rail_8m.mdl","mrnickert_ultimate_metro::/ulr_third_rail_16m.mdl"}
  result.sleeperModel="mrnickert_ultimate_metro::/ulr_third_rail_span.mdl"
 end
 result.catenary.catenaryPoleDistance=M.poleDistance
 result.catenary.catenaryPoleModel="mrnickert_ultimate_metro::/ulr_third_rail_pole.mdl"
 for _,key in ipairs({"catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do
  result.catenary[key]="mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
 end
 result.materials.catenaryMaterial="mrnickert_ultimate_metro::/ulr_third_rail_wire.mtl"
 return result
end

local function span(length,mirror,z)
 return {name="ulr_third_rail_span",mesh="mrnickert_ultimate_metro::/ulr_third_rail_span.msh",
  materials={"mrnickert_ultimate_metro::/ulr_third_rail_cover.mtl"},
  transf={length,0,0,0,0,1,0,0,0,0,1,0,0,mirror and M.offset or -M.offset,z,1}}
end

function M.straight(length,mirror)
 local models=require "mrnickert_ultimate_metro::/ulr_rail_models.lua"
 local model=models.straight(length)
 local children=model.lods[1].node.children
 children[#children+1]=span(length,mirror,0)
 if mirror then model.boundingInfo.bbMax[2]=outer else model.boundingInfo.bbMin[2]=-outer end
 model.boundingInfo.bbMax[3]=model.lods[1].node.transf[15]+.388
 return model
end

function M.curve(mirror)
 local id={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}
 local length=8/13+.028
 return {version=2,metadata={},
  boundingInfo={bbMin={-length/2,mirror and inner or -outer,.730},bbMax={length/2,mirror and outer or -inner,.886}},
  collider={type="BOX",params={halfExtents={0,0,0}},transf=id},
  lods={{visibleFrom=0,visibleTo=2000,node={name="RootNode",transf=id,children={span(length,mirror,.498)}}}}}
end

return M
