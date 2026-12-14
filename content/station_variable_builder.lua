-- Native station builder for the opt-in variable surface/elevated layouts.
local network=require "mrnickert_ultimate_metro::/station_variable_network.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local snap=require "mrnickert_ultimate_metro::/station_placement_snap.lua"
local waiting=require "mrnickert_ultimate_metro::/passenger_waiting_util.lua"
local levels=require "mrnickert_ultimate_metro::/station_levels.lua"
local M={}
-- Direction of travel must not rotate the paved track texture/normal map.
-- Reverse a visual copy only; the actual transport lane stays untouched.
local function visualLane(lane)
 local nodes=lane.nodes
 if nodes[1][1][1]<=nodes[#nodes][1][1]then return lane end
 local result={nodes={}}
 for i=#nodes,1,-1 do
  local node=nodes[i]
  result.nodes[#result.nodes+1]={node[1],{-node[2][1],-node[2][2],-node[2][3]},node[3]}
 end
 return result
end
function M.prepareTracks(data,options,H)
 local models={}
 for i,lane in ipairs(data.laneLists)do
  local visual=H>0 and visualLane(lane)or lane
  -- Straight platform tracks do not overlap: give every one the same paving
  -- and rail elevations instead of accumulating an index-dependent offset.
  local layer=H>0 and i<=#data.plan.tracks and 3 or i+2
  track.addSurfaceVisuals(models,visual,layer)
 end
 for _,model in ipairs(models)do model.transf[15]=model.transf[15]+H end
 -- Replace each vector rather than mutating aliased shared curve endpoints.
 for _,lane in ipairs(data.laneLists)do for _,node in ipairs(lane.nodes)do node[1]={node[1][1],node[1][2],node[1][3]+H}end end
 for _,edge in ipairs(data.edgeLists)do
  for _,node in ipairs(edge.edges)do node[1]={node[1][1],node[1][2],H}end
  local template=edge.params.type
  if not options.oneWay then
   -- The variable builder owns one continuous OUTSIDE fence. Native per-port
   -- decorations would also fence the inner gaps between independent ports.
   template=options.terminus and "mrnickert_ultimate_metro::/lightrail_double.street_template"
    or "::/infrastructure/street/tram/tram_new.street_template"
  end
  track.placeApproaches({edge},H,template,H>0 and "BRIDGE"or nil,H>0 and "::/infrastructure/bridge/concrete.bridge"or nil)
 end
 return models
end
function M.build(spec,params,options)
 local data=network.build(options)
 local H=spec.placement=="elevated"and levels.trackZ(1)or 0
 local access=require "mrnickert_ultimate_metro::/station_variable_access.lua"
 local structure=require "mrnickert_ultimate_metro::/station_variable_structure.lua"
 local models=M.prepareTracks(data,options,H)
 local sub={models=models,laneLists=data.laneLists,groundFaces={},station={tag=1,pool={edges={},capacity=0},terminals={}}}
 local result={edgeLists=data.edgeLists,subconstructions={sub},cost=(options.terminus and 120000 or 180000)*options.tracks/2*(H>0 and 1.2 or 1),maintenanceCost=20000*options.tracks/2*(H>0 and 1.2 or 1)}
 local ctx={plan=data.plan,options=options,spec=spec,params=params or {},result=result,sub=sub,H=H,F=H+0.25,L=options.length,vehicleCount=#data.laneLists}
 if spec.kit then
  ctx.components=require "mrnickert_ultimate_metro::/station_components.lua"
  for _,platform in ipairs(data.plan.platforms)do
   platform.modules=#platform.tracks==2 and spec.kit.island or spec.kit.side
   if platform.modules.canopy then ctx.hasRoof=true end
  end
 end
 access.build(ctx);structure.build(ctx);waiting.orient(sub)
 return snap.apply(result,spec.placement,options.length,not options.terminus,{minY=ctx.snapMinY or data.plan.minY})
end
return M
