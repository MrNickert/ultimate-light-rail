-- Adapt only the new construction's fresh result. The public station APIs and
-- passenger construction continue to build passenger terminals independently.
local station=require "mrnickert_ultimate_metro::/station_config_util.lua"
local config=require "mrnickert_ultimate_metro::/cargo_station_config.lua"
local finish=require "mrnickert_ultimate_metro::/cargo_platform.lua"

local function cargoTerminal(sub,terminal,length,underpass)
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

return function(capture,params,mixed)
 local p={}
 for key,value in pairs(params or {})do p[key]=value end
 local through=tonumber(p.stationType)==1
 if mixed then
  p.ulrTrackCount=config.tracks(p)
  -- Otherwise a two-track through station dedicates a single direction to
  -- each service. Reuse Core's bidirectional crossover layout instead.
  p.turnback=through and 2 or 1
 end
 local result=station(capture,p)
 local sub=result.subconstructions[1]
 local terminals=sub.station.terminals
 local n=#terminals
 local count=n
 if mixed then
  local selected=tonumber(p["ulrCargoTracks"..n]) or 1
  count=math.max(1,math.min(n-1,math.floor(selected)))
 end
 local length=({40,60,80,100,120})[tonumber(p.platformLength) or 3] or 80
 local surface=tonumber(p.placement or 2)==2
 local underpass=surface and through and tonumber(p.ulrPlatformAccess)~=2
 local faces={}
 for i=n-count+1,n do faces[#faces+1]=cargoTerminal(sub,terminals[i],length,underpass) end
 finish(sub,faces,length,underpass)
 if capture and capture.cargoPower==true and tonumber(p.ulrPowerSupply)==2 then
  require("mrnickert_ultimate_metro::/station_surface_power.lua")(result,p)
 end
 return result
end
