local waitingDirection=require "mrnickert_ultimate_metro::/passenger_waiting_util.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local entrance=require "mrnickert_ultimate_metro::/underground_entrance_util.lua"

return function(source,params,isThrough,L,turnback,options)
 options=options or {}
 local vehicles=turnback and 6 or (isThrough and 2 or 4)
 local sub=entrance(params,{through=isThrough,length=L,turnback=turnback,
  centred=options.centred,internal=options.internal,switchShell=isThrough and turnback})
 local pedestrians=sub.laneLists
 sub.laneLists={}
 for i=1,vehicles do
  local lane=source.laneLists[i]
  sub.laneLists[#sub.laneLists+1]=lane
 end
 for _,lane in ipairs(pedestrians) do sub.laneLists[#sub.laneLists+1]=lane end
 if turnback then
  local first=#sub.models+1
  -- The pillar-free switch shell no longer includes the native straight rails.
  -- Draw only the straight lane segments outside the platform footprint;
  -- the native station hall continues to provide the platform track visuals.
  for i=1,2 do
   local straight={nodes={}}
   local nodes=sub.laneLists[i].nodes
   for j=1,#nodes,2 do
    local a,b=nodes[j],nodes[j+1]
    if math.max(a[1][1],b[1][1])<=0.001 or math.min(a[1][1],b[1][1])>=L-0.001 then
     straight.nodes[#straight.nodes+1]=a
     straight.nodes[#straight.nodes+1]=b
    end
   end
   track.addRailVisuals(sub.models,straight)
  end
  for i=3,vehicles do track.addRailVisuals(sub.models,sub.laneLists[i]) end
  for i=first,#sub.models do sub.models[i].transf[15]=sub.models[i].transf[15]-18 end
 elseif not isThrough then
  for _,model in ipairs(source.models) do
   if model.id:find("single_rail.mdl",1,true) and model.transf[13]<0 then
    local transf={table.unpack(model.transf)}
    transf[15]=transf[15]-18
    sub.models[#sub.models+1]={id=model.id,transf=transf}
   end
  end
 end
 sub.station=source.station
 sub.station.catchmentAreas={{position={(options.centred and L/2 or L-20)+9,0,0},radius=200}}
 for i,terminal in ipairs(sub.station.terminals) do
  local pedestrianIndex=vehicles+(options.internal and 1 or 3)+i
  terminal.personEdges={{pedestrianIndex,0},{pedestrianIndex,1},{pedestrianIndex,2}}
  terminal.personNodes={{pedestrianIndex,0},{pedestrianIndex,1},{pedestrianIndex,2}}
 end
 return waitingDirection.orient(sub)
end
