-- One visual datum; native BaseEdge positions are never translated.
local M={delta=.498,railTop=.524,lane=.52999997}
function M.raise(model)
 local visible=false
 for _,lod in ipairs(model.lods)do
  if #lod.node.children>0 then visible=true end
 end
 if not visible then return model end
 for _,lod in ipairs(model.lods)do
  local transform={}
  for i,value in ipairs(lod.node.transf)do transform[i]=value end
  transform[15]=transform[15]+M.delta
  lod.node.transf=transform
 end
 model.boundingInfo.bbMin[3]=model.boundingInfo.bbMin[3]+M.delta
 model.boundingInfo.bbMax[3]=model.boundingInfo.bbMax[3]+M.delta
 return model
end
return M
