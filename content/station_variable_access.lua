-- Public access is separate from the operational network and terminal identity.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local underpass=require "mrnickert_ultimate_metro::/passenger_underpass_util.lua"
local snap=require "mrnickert_ultimate_metro::/station_placement_snap.lua"
local metro=require "mrnickert_ultimate_metro::/station_variable_metro_access.lua"
local M={}
local function catchment(ctx,entry)
 local areas=ctx.sub.station.catchmentAreas
 areas[#areas+1]={position={entry[1],entry[2],0},radius=ctx.H>0 and 200 or 160}
end
-- Leave internal paths private. Only the short outward segment at a gate
-- can link to the street. Append all new lanes after the waiting lanes.
local function gate(ctx,x,edge,side)
 local outside={x,edge+side*2,ctx.F}
 local start=edge
 if ctx.crossing and x~=ctx.L/2 and side<0 then
  -- The native crossing already continues half a metre past the near edge.
  start=edge-0.5
 end
 G.walk(ctx,{{x,start,ctx.F},outside},true)
 catchment(ctx,outside)
end
local function sideAccess(ctx,side,edge,waitY)
 local c=ctx.L/2
 for _,x in ipairs({1.5,c,ctx.L-1.5})do
  if x==c then
   -- The native underpass already has an outer landing node here. A
   -- straight walk to the waiting line would cut across its stair opening.
   if not ctx.nativeUnderpassFloors then
    G.walk(ctx,{{x,waitY,ctx.F},{x,edge,ctx.F}})
   end
  elseif not ctx.crossing then
   -- Keep gates inside the approach fences. Reuse the original waiting
   -- endpoints so saved terminal references and edge indices stay stable.
   G.walk(ctx,{{x<c and 0 or ctx.L,waitY,ctx.F},{x,edge,ctx.F}})
  end
  gate(ctx,x,edge,side)
 end
end
function M.classicHead(sub,length)
 local ctx={sub=sub,L=length,H=0,F=0.25}
 for _,side in ipairs({-1,1})do sideAccess(ctx,side,side*9,side*5.5)end
end
local function sorted(values)
 table.sort(values);local r={}
 for _,v in ipairs(values)do if #r==0 or math.abs(v-r[#r])>1e-8 then r[#r+1]=v end end
 return r
end
local function wait(ctx,xs)
 for i,t in ipairs(ctx.plan.tracks)do
  local p=ctx.plan.platforms[t.platform]
  local side=t.y<p.y and -1 or 1
  local y=p.y+side*(ctx.holes[t.platform]and 1.9 or 1.5)
  local points={};for _,x in ipairs(xs)do points[#points+1]={x,y,ctx.F}end
  local index=G.walk(ctx,points)
  local edges,nodes={},{}
  for j=0,#points-2 do edges[#edges+1]={index,j};nodes[#nodes+1]={index,2*j};nodes[#nodes+1]={index,2*j+1}end
  ctx.sub.station.terminals[i]={tag=i,vehicleNode={t.lane,t.stopNode},transportModes={"TRAM","ELECTRIC_TRAM"},
   personEdges=edges,personNodes=nodes,passengers=true,cargo=false,capacity=ctx.L/20*35}
  t.waitY=y;t.waitIndex=index
 end
end
local function surfaceHead(ctx)
 wait(ctx,{0,ctx.L/2,ctx.L})
 local ys={0}
 for _,t in ipairs(ctx.plan.tracks)do
  G.walk(ctx,{{ctx.L,t.waitY,ctx.F},{ctx.L+1.5,t.waitY,ctx.F}});ys[#ys+1]=t.waitY
 end
 local points={};for _,y in ipairs(sorted(ys))do points[#points+1]={ctx.L+1.5,y,ctx.F}end
 if #points>1 then G.walk(ctx,points)end
 -- Match the existing head access: internal corridor to the public end.
 G.walk(ctx,{{ctx.L+1.5,0,ctx.F},{ctx.L+5,0,ctx.F}},true)
 ctx.entry={ctx.L+5,0,ctx.F}
 ctx.head=true
end
local function crossings(ctx)
 ctx.crossing=true
 local a,b=1.5,ctx.L-1.5
 wait(ctx,{0,a,ctx.L/2,b,ctx.L})
 local knots={ctx.plan.minY-0.5,ctx.plan.minY,ctx.plan.maxY}
 for _,p in ipairs(ctx.plan.platforms)do
  for _,d in ipairs({-3.05,-2.5,2.5,3.05})do knots[#knots+1]=p.y+d end
 end
 for _,t in ipairs(ctx.plan.tracks)do
  knots[#knots+1]=t.waitY;knots[#knots+1]=t.y-0.95;knots[#knots+1]=t.y+0.95
 end
 -- The crossing ends at the station boundary (plus the island access
 -- corridor). Unused outside ramp markers created 5cm segments next to
 -- that corridor, which can collapse onto a single engine connection.
 local inside={}
 for _,y in ipairs(knots)do if y>=ctx.plan.minY-0.5-1e-8 and y<=ctx.plan.maxY+1e-8 then inside[#inside+1]=y end end
 knots=sorted(inside)
 local function height(y)
  if y<=ctx.plan.minY or y>=ctx.plan.maxY then return ctx.F end
  for _,p in ipairs(ctx.plan.platforms)do if y>=p.y-2.5-1e-8 and y<=p.y+2.5+1e-8 then return ctx.F end end
  return 0.012
 end
 for _,x in ipairs({a,b})do
  local points={}
  for _,y in ipairs(knots)do points[#points+1]={x,y,height(y)}end
  G.walk(ctx,points)
  for i=1,#points-1 do
   local p,q=points[i],points[i+1]
   -- Native crossings pave the track gaps and ramps only. Do not duplicate
   -- platform floors, or extend visual model footprints into the snapped road.
   local middle=(p[2]+q[2])/2
   local onPlatform=false
   for _,platform in ipairs(ctx.plan.platforms)do if middle>platform.y-2.5 and middle<platform.y+2.5 then onPlatform=true end end
   if p[2]>=ctx.plan.minY and q[2]<=ctx.plan.maxY and not onPlatform then
    G.add(ctx,"mrnickert_ultimate_metro::/elevated_paving.mdl",{2.5/3,0,0,0,0,(q[2]-p[2])/3,(q[3]-p[3])/3,0,0,0,1,0,x-1.25,p[2],p[3],1})
   end
  end
 end
 local c,y=ctx.L/2,ctx.plan.minY-2
 if not ctx.outer[-1] then
  ctx.entry={c,y,ctx.F}
  -- Island-only layouts need the end crossing to reach the first platform.
  -- Keep the long roadside corridor INTERNAL, with a separate short public join.
  local corridorY=ctx.plan.minY-0.5
  G.walk(ctx,{{a,corridorY,ctx.F},{c,corridorY,ctx.F}})
  G.walk(ctx,{{c,corridorY,ctx.F},ctx.entry},true)
 end
end
local function translatedLane(lane,dy)
 local clone={};for k,v in pairs(lane)do clone[k]=v end
 clone.nodes={}
 for _,node in ipairs(lane.nodes)do clone.nodes[#clone.nodes+1]={{node[1][1],node[1][2]+dy,node[1][3]},
  {node[2][1],node[2][2],node[2][3]},node[3]}end
 return clone
end
local function surfaceUnderpass(ctx)
 local native=underpass(ctx.L)
 local cells={}
 for i,p in ipairs(ctx.plan.platforms)do cells[#cells+1]={y=p.y,index=i}end
 local needsMetro=not ctx.outer[-1]
 local ys={}
 for _,cell in ipairs(cells)do
  local dy=cell.y+6.5
  ctx.sub.laneLists[#ctx.sub.laneLists+1]=translatedLane(native.lanes[1],dy)
  local model=native.models[1]
  local t={};for k,v in ipairs(model.transf)do t[k]=v end;t[14]=t[14]+dy
  -- Physical platforms keep the complete native underpass and its proportions.
  local modules=ctx.plan.platforms[cell.index].modules
  if not modules or not ctx.components.variableUnderpass(ctx.sub.models,modules.platform,t) then
   G.add(ctx,model.id,t)
  end
  ctx.nativeUnderpassFloors=ctx.nativeUnderpassFloors or {}
  if cell.index then ctx.nativeUnderpassFloors[cell.index]={x0=ctx.L/2-20,x1=ctx.L/2+20}end
  local hole={x0=ctx.L/2-10,x1=ctx.L/2+10,y0=cell.y-1.6,y1=cell.y+1.6}
  if cell.index then ctx.holes[cell.index]=hole else ctx.publicHole=hole end
  G.ground(ctx,G.rect(hole.x0,hole.x1,hole.y0,hole.y1),"::/infrastructure/shared/hole.gtex")
  G.walk(ctx,{{ctx.L/2,cell.y+2.5,ctx.F},{ctx.L/2+12,cell.y+2.5,ctx.F}})
  ys[#ys+1]=cell.y
 end
 if needsMetro then local join=metro.build(ctx,native.depth);ys[#ys+1]=join[2]end
 local bottom={};for _,y in ipairs(sorted(ys))do bottom[#bottom+1]={ctx.L/2,y,native.depth}end
 if #bottom>1 then G.walk(ctx,bottom)end
 wait(ctx,{0,ctx.L/2-12,ctx.L/2+12,ctx.L})
 -- One landing per physical platform, then one branch per terminal side.
 for _,t in ipairs(ctx.plan.tracks)do
  local p=ctx.plan.platforms[t.platform]
  G.walk(ctx,{{ctx.L/2+12,p.y+2.5,ctx.F},{ctx.L/2+12,t.waitY,ctx.F}})
 end
 ctx.terrainOpenings={}
 for _,cell in ipairs(cells)do
  ctx.terrainOpenings[#ctx.terrainOpenings+1]={ctx.L/2-10,ctx.L/2+10,cell.y-1.6,cell.y+1.6}
 end
end
local function elevated(ctx)
 local c=ctx.L/2
 local low,high=c-9,c+9
 for i,p in ipairs(ctx.plan.platforms)do ctx.holes[i]={x0=low,x1=high,y0=p.y-1.2,y1=p.y+1.2}end
 wait(ctx,{0,c-12,c+12,ctx.L})
 local crossX=low+1
 local ys={};for _,p in ipairs(ctx.plan.platforms)do ys[#ys+1]=p.y end
 local ground={};for _,y in ipairs(sorted(ys))do ground[#ground+1]={crossX,y,0.15}end
 if #ground>1 then G.walk(ctx,ground)end
 for _,p in ipairs(ctx.plan.platforms)do
  G.walk(ctx,{{crossX,p.y,0.15},{low,p.y,0.15},{high,p.y,ctx.F}})
 end
 -- The stair landing is shared by the two terminal faces of an island.
 -- Do not emit its longitudinal edge once for each terminal.
 for _,p in ipairs(ctx.plan.platforms)do
  G.walk(ctx,{{high,p.y,ctx.F},{c+12,p.y,ctx.F}})
 end
 for _,t in ipairs(ctx.plan.tracks)do
  local p=ctx.plan.platforms[t.platform]
  G.walk(ctx,{{c+12,p.y,ctx.F},{c+12,t.waitY,ctx.F}})
 end
 local frame,x,y=snap.elevated(ctx.L,ctx.plan.minY,ctx.params)
 ctx.result.snapPoint=frame;ctx.entry={x,y,0.15}
 local first=ctx.plan.platforms[1]
 for _,p in ipairs(ctx.plan.platforms)do if p.y<first.y then first=p end end
 G.walk(ctx,{ctx.entry,{crossX,y,0.15},{crossX,first.y,0.15}},true)
 catchment(ctx,ctx.entry)
 local opposite={crossX,ctx.plan.maxY+1,0.15}
 G.walk(ctx,{ground[#ground],opposite},true)
 catchment(ctx,opposite)
end
function M.build(ctx)
 ctx.holes={}
 ctx.sub.station.catchmentAreas={}
 if ctx.H>0 then return elevated(ctx)end
 local tracks=ctx.plan.tracks
 local first,last=tracks[1],tracks[#tracks]
 ctx.outer={}
 if ctx.plan.platforms[first.platform].y<first.y then ctx.outer[-1]=first end
 if ctx.plan.platforms[last.platform].y>last.y then ctx.outer[1]=last end
 if ctx.options.terminus then surfaceHead(ctx)
 elseif tonumber(ctx.params.ulrPlatformAccess)==2 then crossings(ctx)
 else surfaceUnderpass(ctx)end
 if ctx.entry then catchment(ctx,ctx.entry)end
 for _,side in ipairs({-1,1})do
  local t=ctx.outer[side]
  if t then sideAccess(ctx,side,side<0 and ctx.plan.minY or ctx.plan.maxY,t.waitY)end
 end
end
return M
