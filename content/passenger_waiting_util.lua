-- TF3's native underground stop directs waiting edges with the track on
-- their left. Edge direction is independent of bidirectional walking access.
local waiting={}
local function railSide(a,b,rail)
 local x,y=(a[1][1]+b[1][1])/2,(a[1][2]+b[1][2])/2
 local best,rx,ry=math.huge,nil,nil
 for i=1,#rail.nodes,2 do
  local p,q=rail.nodes[i][1],rail.nodes[i+1][1]
  local dx,dy=q[1]-p[1],q[2]-p[2]
  local length=dx*dx+dy*dy
  if length>0 then
   local t=math.max(0,math.min(1,((x-p[1])*dx+(y-p[2])*dy)/length))
   local px,py=p[1]+t*dx,p[2]+t*dy
   local distance=(px-x)^2+(py-y)^2
   if distance<best then best,rx,ry=distance,px-x,py-y end
  end
 end
 if not rx then return 0 end
 return (b[1][1]-a[1][1])*ry-(b[1][2]-a[1][2])*rx
end
local function reversedNode(node)
 local result={}
 for key,value in pairs(node) do result[key]=value end
 result[2]={-node[2][1],-node[2][2],-node[2][3]}
 return result
end
function waiting.orient(sub)
 local terminals=sub.station and sub.station.terminals or {}
 local swaps={}
 for _,terminal in ipairs(terminals) do
  if terminal.passengers then
   local rail=sub.laneLists[terminal.vehicleNode[1]+1]
   for _,ref in ipairs(terminal.personEdges or {}) do
    local lane=sub.laneLists[ref[1]+1]
    -- Never change one-way access or non-waiting circulation edges.
    if not lane.forwardOnly then
     local index=2*ref[2]+1
     local a,b=lane.nodes[index],lane.nodes[index+1]
     if railSide(a,b,rail)<-1e-8 then
      lane.nodes[index],lane.nodes[index+1]=reversedNode(b),reversedNode(a)
      local map=swaps[ref[1]] or {};swaps[ref[1]]=map
      map[index-1],map[index]=index,index-1
     end
    end
   end
  end
 end
 -- Preserve the physical boarding points even though the two node indices
 -- within a reversed edge have exchanged places. Edge indices never move.
 for _,terminal in ipairs(terminals) do
  for _,ref in ipairs(terminal.personNodes or {}) do
   local map=swaps[ref[1]]
   if map and map[ref[2]] then ref[2]=map[ref[2]] end
  end
 end
 return sub
end
return waiting
