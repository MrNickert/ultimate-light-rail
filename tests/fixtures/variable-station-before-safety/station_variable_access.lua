-- Public access is separate from the operational network and terminal identity.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local underpass=require "mrnickert_ultimate_metro::/passenger_underpass_util.lua"
local snap=require "mrnickert_ultimate_metro::/station_placement_snap.lua"
local M={}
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
  G.walk(ctx,{{ctx.L,t.waitY,ctx.F},{ctx.L+4,t.waitY,ctx.F}});ys[#ys+1]=t.waitY
 end
 local points={};for _,y in ipairs(sorted(ys))do points[#points+1]={ctx.L+4,y,ctx.F}end
 if #points>1 then G.walk(ctx,points)end
 G.walk(ctx,{{ctx.L+7,0,ctx.F},{ctx.L+4,0,ctx.F}},true)
 ctx.entry={ctx.L+7,0,ctx.F}
 ctx.head=true
end
local function crossings(ctx)
 local a,b=1.5,ctx.L-1.5
 wait(ctx,{0,a,ctx.L/2,b,ctx.L})
 local knots={ctx.plan.minY-2,ctx.plan.maxY+2}
 for _,p in ipairs(ctx.plan.platforms)do
  for _,d in ipairs({-3.05,-2.5,2.5,3.05})do knots[#knots+1]=p.y+d end
 end
 for _,t in ipairs(ctx.plan.tracks)do knots[#knots+1]=t.waitY end
 knots=sorted(knots)
 local function height(y)
  for _,p in ipairs(ctx.plan.platforms)do if y>=p.y-2.5-1e-8 and y<=p.y+2.5+1e-8 then return ctx.F end end
  return 0.012
 end
 for _,x in ipairs({a,b})do
  local points={}
  for _,y in ipairs(knots)do points[#points+1]={x,y,height(y)}end
  G.walk(ctx,points)
  for i=1,#points-1 do
   local p,q=points[i],points[i+1]
   G.add(ctx,"mrnickert_ultimate_metro::/elevated_paving.mdl",{2.5/3,0,0,0,0,(q[2]-p[2])/3,(q[3]-p[3])/3,0,0,0,1,0,x-1.25,p[2],p[3],1})
  end
 end
 local y=ctx.plan.minY-2
 G.walk(ctx,{{ctx.L/2,y,0.012},{a,y,0.012}},true)
 ctx.entry={ctx.L/2,y,0.012}
end
local function translatedLane(lane,dy)
 local clone={};for k,v in pairs(lane)do clone[k]=v end
 clone.nodes={}
 for _,node in ipairs(lane.nodes)do clone.nodes[#clone.nodes+1]={{node[1][1],node[1][2]+dy,node[1][3]},{node[2][1],node[2][2],node[2][3]},node[3]}end
 return clone
end
local function surfaceUnderpass(ctx)
 local native=underpass(ctx.L)
 local cells={}
 for i,p in ipairs(ctx.plan.platforms)do cells[#cells+1]={y=p.y,index=i}end
 local first=ctx.plan.platforms[1]
 for _,p in ipairs(ctx.plan.platforms)do if p.y<first.y then first=p end end
 local firstTrack=ctx.plan.tracks[1].y
 local entryCell=first
 if first.y>firstTrack then
  entryCell={y=ctx.plan.minY-3}
  cells[#cells+1]=entryCell
  ctx.publicStair=entryCell
  ctx.snapMinY=entryCell.y-2.5
 end
 local ys={}
 for _,cell in ipairs(cells)do
  local dy=cell.y+6.5
  ctx.sub.laneLists[#ctx.sub.laneLists+1]=translatedLane(native.lanes[1],dy)
  local model=native.models[1]
  local t={};for k,v in ipairs(model.transf)do t[k]=v end;t[14]=t[14]+dy
  G.add(ctx,"mrnickert_ultimate_metro::/surface_underpass_stairs.mdl",t)
  local hole={x0=ctx.L/2-10,x1=ctx.L/2+10,y0=cell.y-1.6,y1=cell.y+1.6}
  if cell.index then ctx.holes[cell.index]=hole else ctx.publicHole=hole end
  G.ground(ctx,G.rect(hole.x0,hole.x1,hole.y0,hole.y1),"::/infrastructure/shared/hole.gtex")
  ys[#ys+1]=cell.y
 end
 local bottom={};for _,y in ipairs(sorted(ys))do bottom[#bottom+1]={ctx.L/2,y,native.depth}end
 if #bottom>1 then G.walk(ctx,bottom)end
 wait(ctx,{0,ctx.L/2-12,ctx.L/2+12,ctx.L})
 for _,t in ipairs(ctx.plan.tracks)do
  local p=ctx.plan.platforms[t.platform]
  G.walk(ctx,{{ctx.L/2,p.y+2.5,ctx.F},{ctx.L/2+12,p.y+2.5,ctx.F},{ctx.L/2+12,t.waitY,ctx.F}})
 end
 local minY=ctx.snapMinY or ctx.plan.minY
 ctx.entry={ctx.L/2,minY-2,ctx.F}
 G.walk(ctx,{ctx.entry,{ctx.L/2+12,minY-2,ctx.F},{ctx.L/2+12,entryCell.y+2.5,ctx.F},{ctx.L/2,entryCell.y+2.5,ctx.F}},true)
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
 for _,t in ipairs(ctx.plan.tracks)do
  local p=ctx.plan.platforms[t.platform]
  G.walk(ctx,{{high,p.y,ctx.F},{c+12,p.y,ctx.F},{c+12,t.waitY,ctx.F}})
 end
 local frame,x,y=snap.elevated(ctx.L,ctx.plan.minY,ctx.params)
 ctx.result.snapPoint=frame;ctx.entry={x,y,0.15}
 local first=ctx.plan.platforms[1]
 for _,p in ipairs(ctx.plan.platforms)do if p.y<first.y then first=p end end
 G.walk(ctx,{ctx.entry,{crossX,y,0.15},{crossX,first.y,0.15}},true)
end
function M.build(ctx)
 ctx.holes={}
 if ctx.H>0 then elevated(ctx)
 elseif ctx.options.terminus then surfaceHead(ctx)
 elseif tonumber(ctx.params.ulrPlatformAccess)==2 then crossings(ctx)
 else surfaceUnderpass(ctx)end
 ctx.sub.station.catchmentAreas={{position={ctx.entry[1],ctx.entry[2],0},radius=ctx.H>0 and 200 or 160}}
end
return M
