-- Shared placement policy. Tram ports stay exposed after station placement.
local M={}
function M.apply(result,placement,length,isThrough,bounds)
 if placement=="surface" then
  local frame
  if isThrough then
   -- Align the long platform edge to the street, just outside its deck.
   frame={1,0,0,0,0,1,0,0,0,0,1,0,length/2,(bounds and bounds.minY or -9)-1,0,1}
  else
   -- The tram approach is at the opposite end from the public head plaza.
   frame={0,1,0,0,-1,0,0,0,0,0,1,0,length+6,0,0,1}
  end
  result.snapPoint={transf=frame,snapToBaseEdgeTypes={"STREET"},allowSnapToBaseEdgeEnds=true}
 end
 for _,edge in ipairs(result.edgeLists) do
  -- Constrain automatic approach alignment when building the station.
  -- The end nodes remain exposed for drawing connections afterwards.
  edge.maxNodeSnapAngle=0
 end
 return result
end

function M.elevated(length,minY,params)
 local centre=length/2
 local entryX,entryY=centre,minY-5
 local side=tonumber((params or {}).ulrStreetAlignment)==2
 if side then entryX,entryY=centre-10.5,minY-3.5 end
 local frame={1,0,0,0,0,1,0,0,0,0,1,0,entryX,entryY-1,0,1}
 if side then frame={0,-1,0,0,1,0,0,0,0,0,1,0,entryX-1,entryY,0,1}end
 return {transf=frame,snapToBaseEdgeTypes={'STREET'},allowSnapToBaseEdgeEnds=true},entryX,entryY
end
return M
