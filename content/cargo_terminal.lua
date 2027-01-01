-- Adapt one terminal in its final station frame. Keep circulation lanes
-- intact so access paths still connect even when waiting is cargo-only.
return function(sub,terminal,length,underpass,storageOffset)
 local railIndex=terminal.vehicleNode[1]
 local rail=sub.laneLists[railIndex+1].nodes
 local stop=rail[terminal.vehicleNode[2]+1][1]
 local ref=terminal.personEdges[1]
 local platform=sub.laneLists[ref[1]+1].nodes[2*ref[2]+1][1]
 -- Project onto the finished track's frame, including underground yaw/depth.
 -- Waiting lanes face with the track on their left, even on island platforms.
 local dx,dy=rail[#rail][1][1]-rail[1][1][1],rail[#rail][1][2]-rail[1][1][2]
 local span=math.sqrt(dx*dx+dy*dy)
 dx,dy=dx/span,dy/span
 local offset=(platform[1]-stop[1])*dy-(platform[2]-stop[2])*dx
 if offset<0 then dx,dy,offset=-dx,-dy,-offset end
 -- Shared platforms are 5 m wide. Stay on this terminal's side of the
 -- platform centre and inside the 0.9 m strip next to an underpass opening.
 -- Keep 5 cm inside the edge to clear the elevated stair guard.
 -- Fixed buildings may position the walking line arbitrarily close to
 -- a platform edge. Use the profile's freight centre there instead.
 offset=storageOffset or offset
 local width=math.min(4,2*(offset-1.55))
 if underpass then
  offset,width=1.95,0.8
 end
 local x,y=stop[1]+dy*offset,stop[2]-dx*offset
 local function node(distance)
  return {{x+dx*distance,y+dy*distance,platform[3]},{10*dx,10*dy,0},width}
 end
 local index=#sub.laneLists
 local nodes={}
 sub.laneLists[index+1]={nodes=nodes,transportModes={"CARGO"},speedLimit=20,linkable=false}
 -- TF3 also names the cargo waiting references personEdges/personNodes.
 terminal.personEdges={}
 terminal.personNodes={}
 for i=0,length/10-1 do
  local start=10*i-length/2
  nodes[#nodes+1]=node(start)
  nodes[#nodes+1]=node(start+10)
  terminal.personEdges[i+1]={index,i}
  terminal.personNodes[2*i+1]={index,2*i}
  terminal.personNodes[2*i+2]={index,2*i+1}
 end
 -- Exclude approach segments, preserving all native rail edges and switches.
 local function inPlatform(p)
  return math.abs((p[1]-stop[1])*dx+(p[2]-stop[2])*dy)<=length/2+1e-6
 end
 terminal.vehicleEdges={}
 for i=1,#rail,2 do
  if inPlatform(rail[i][1]) and inPlatform(rail[i+1][1]) then
   terminal.vehicleEdges[#terminal.vehicleEdges+1]={railIndex,(i-1)/2}
  end
 end
 terminal.cargo=true
 terminal.passengers=false
 terminal.capacity=length
 terminal.cargoTransferSpeeds={{
  cargoTypeSet={cargoClassesIncluded={"UNIVERSAL"}},loadSpeedModifier=1,length=length,
 }}
 return {stop=stop,dx=dx,dy=dy,floor=platform[3]}
end
