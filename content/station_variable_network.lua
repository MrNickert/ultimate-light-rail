-- Shared variable track/port plan. Architecture and access are built separately.
local track=require 'mrnickert_ultimate_metro::/station_turnback_track.lua'
local compact=require 'mrnickert_ultimate_metro::/station_track_curves.lua'
local M={}
local SPEED=40
-- Track pairs attach along a double-track spine; connections balance track counts first.
function M.plan(params)
 local cfg=params
 local plan={config=cfg,tracks={},platforms={},groups={}}
 local n=cfg.tracks
 local y=0
 for i=1,n do
  if i>1 then y=y+(cfg.island and(i%2==0 and 8 or 5)or(i%2==0 and 5 or 8))end
  plan.tracks[i]={y=y}
 end
 local shift=y/2
 for _,t in ipairs(plan.tracks)do t.y=t.y-shift end
 local function platform(y,owners)
  local index=#plan.platforms+1
  plan.platforms[index]={y=y,tracks=owners}
  for _,i in ipairs(owners)do plan.tracks[i].platform=index end
 end
 if n==1 then platform(cfg.platformSide*4,{1})
 elseif cfg.island then
  for i=1,n,2 do
   if i<n then platform((plan.tracks[i].y+plan.tracks[i+1].y)/2,{i,i+1})
   else platform(plan.tracks[i].y+4,{i})end
  end
 else
  platform(plan.tracks[1].y-4,{1})
  for i=2,n-1,2 do
   -- A shared inner platform replaces two adjacent private side platforms.
   platform((plan.tracks[i].y+plan.tracks[i+1].y)/2,{i,i+1})
  end
  if n%2==0 then platform(plan.tracks[n].y+4,{n})end
 end
 plan.minY,plan.maxY=math.huge,-math.huge
 for _,t in ipairs(plan.tracks)do plan.minY=math.min(plan.minY,t.y-1.5);plan.maxY=math.max(plan.maxY,t.y+1.5)end
 for _,p in ipairs(plan.platforms)do plan.minY=math.min(plan.minY,p.y-2.5);plan.maxY=math.max(plan.maxY,p.y+2.5)end
 plan.pairs={}
 for i=1,n,2 do
  local last=math.min(i+1,n)
  local pair={first=i,last=last,count=last-i+1,y=(plan.tracks[i].y+plan.tracks[last].y)/2}
  plan.pairs[#plan.pairs+1]=pair
  for trackIndex=i,last do plan.tracks[trackIndex].pair=#plan.pairs end
 end
 for g=1,cfg.connections do
  local a,b=math.floor((g-1)*#plan.pairs/cfg.connections)+1,math.floor(g*#plan.pairs/cfg.connections)
  local first,last=plan.pairs[a].first,plan.pairs[b].last
  local group={first=first,last=last,count=last-first+1,y=(plan.tracks[first].y+plan.tracks[last].y)/2}
  plan.groups[g]=group
 end
 -- Connections should carry balanced track counts for either operation. Keep the
 -- established pairs unless preserving them would imbalance groups by >1.
 -- Re-pair only within each new group; physical platforms do not move.
 local smallest,largest=n,0
 for _,group in ipairs(plan.groups)do smallest=math.min(smallest,group.count);largest=math.max(largest,group.count)end
 if largest-smallest>1 then
  plan.groups={};plan.pairs={}
  local nextTrack=1
  for g=1,cfg.connections do
   local count=math.floor(n/cfg.connections)+(g<=n%cfg.connections and 1 or 0)
   local first,last=nextTrack,nextTrack+count-1
   plan.groups[g]={first=first,last=last,count=count,y=(plan.tracks[first].y+plan.tracks[last].y)/2}
   for i=first,last,2 do
    local finish=math.min(i+1,last)
    local pair={first=i,last=finish,count=finish-i+1,y=(plan.tracks[i].y+plan.tracks[finish].y)/2}
    plan.pairs[#plan.pairs+1]=pair
    for trackIndex=i,finish do plan.tracks[trackIndex].pair=#plan.pairs end
   end
   nextTrack=last+1
  end
 end
 -- Native double STREET profiles are 11m wide; keep independent ports apart.
 for g=2,#plan.groups do plan.groups[g].y=math.max(plan.groups[g].y,plan.groups[g-1].y+14)end
 local portShift=(plan.groups[1].y+plan.groups[#plan.groups].y)/2
 for g,group in ipairs(plan.groups)do
  group.y=group.y-portShift
  for i=group.first,group.last do
   local t=plan.tracks[i]
   local pair=plan.pairs[t.pair]
   t.group=g
   t.direction=(cfg.terminus or cfg.turnback) and 0 or(i==pair.first and 1 or -1)
   if pair.count==1 then t.direction=0 end
   if cfg.oneWay then t.direction=1 end
  end
 end
 local approach=cfg.terminus and 30 or 20
 for _,group in ipairs(plan.groups)do
  local rootPair,distance
  for _,pair in ipairs(plan.pairs)do if pair.first>=group.first and pair.last<=group.last then
   pair.profileY=pair.y
   local d=math.abs(pair.y-group.y)+(pair.count==1 and group.count>1 and 1000 or 0)
   if not distance or d<distance then rootPair,distance=pair,d end
  end end
  group.rootPair=rootPair
  group.attachments={}
  for _,pair in ipairs(plan.pairs)do
   if pair~=rootPair and pair.first>=group.first and pair.last<=group.last then
    group.attachments[#group.attachments+1]=pair
   end
  end
  -- Branches overlap longitudinally, on opposite sides of the main pair.
  -- Every extra pair attaches 8m further along; no full block per tree depth.
  for i,pair in ipairs(group.attachments)do
   approach=math.max(approach,30+8*(i-1),math.ceil(math.abs(pair.y-group.y)*2.5/5)*5+8*(i-1))
  end
 end
 plan.approach=cfg.oneWay and 0 or math.ceil(approach/5)*5
 for _,group in ipairs(plan.groups)do
  for i,pair in ipairs(group.attachments)do pair.attachX=-plan.approach+8*(i-1)end
 end
 return plan
end
function M.build(params)
 local p=M.plan(params)
 local cfg,L=p.config,p.config.length
 local lanes,ports={},{}
 local function lane(points,forward)
  local tangents={}
  for i=1,#points-1 do local dx=points[i+1][1]-points[i][1];tangents[i]={{dx,0,0},{dx,0,0}}end
  local value=track.lane(points,track.modes,true,false,tangents)
  value.forwardOnly=forward or false;value.speedLimit=SPEED
  lanes[#lanes+1]=value
  return #lanes-1
 end
 local function reverse(points)local r={};for i=#points,1,-1 do r[#r+1]=points[i]end;return r end
 local A=p.approach
 for _,t in ipairs(p.tracks)do
  local points={{0,t.y,0},{L/2,t.y,0},{L,t.y,0}}
  t.stopNode=1
  -- Bidirectional operation is independent of lane drawing: the platform must
  -- lie on the right of that direction, including island and odd-track layouts.
  if t.direction==-1 or(t.direction==0 and p.platforms[t.platform].y>t.y)then points=reverse(points)end
  t.lane=lane(points,t.direction~=0)
  lanes[t.lane+1].speedLimit=80
 end
 local function port(x,y,right,single)
  local template=single and 'mrnickert_ultimate_metro::/lightrail_single_station.street_template'or 'mrnickert_ultimate_metro::/lightrail_double.street_template'
  ports[#ports+1]={type='STREET',params={type=template,tramTrackType='ELECTRIC'},
   edges={{{x+(right and 0 or -10),y,0},{10,0,0}},{{x+(right and 10 or 0),y,0},{10,0,0}}},
   snapNodes={right and 1 or 0},freeNodes={right and 1 or 0},maxNodeSnapAngle=0}
 end
 local function append(values)for _,value in ipairs(values)do lanes[#lanes+1]=value end end
 local function mirrorSince(before)
  local last=#lanes
  for i=before+1,last do
   local original=lanes[i]
   
   local nodes={}
   for j=#original.nodes,1,-1 do
    local node=original.nodes[j]
    nodes[#nodes+1]={{L-node[1][1],node[1][2],node[1][3]},{node[2][1],-node[2][2],-node[2][3]},node[3]}
   end
   lanes[#lanes+1]={nodes=nodes,transportModes=original.transportModes,speedLimit=SPEED,forwardOnly=original.forwardOnly,needsReservation=true,linkable=false}
  end
 end
 local function curve(x0,x1,y0,y1,m0,m1,forward)
  return {x0=x0,x1=x1,y0=y0,y1=y1,m0=m0 or 0,m1=m1 or 0,forward=forward}
 end
 if cfg.oneWay then
  port(0,0,false,true);port(L,0,true,true)
 else
  for _,group in ipairs(p.groups)do
   port(-A,group.y,false,false)
   if not cfg.terminus then port(L+A,group.y,true,false)end
   local rootPair=group.rootPair
   local lower=curve(-A,0,group.y-2.5,p.tracks[rootPair.first].y,0,0,true)
   local upper=curve(-A,0,group.y+2.5,p.tracks[rootPair.last].y,0,0,false)
   local curves={lower,upper}
   local pairCurves={[rootPair]={lower,upper}}
   for _,pair in ipairs(group.attachments)do
    local x=pair.attachX
    local ly,lm=compact.at(lower,x);local uy,um=compact.at(upper,x)
    local a=curve(x,0,ly,p.tracks[pair.first].y,lm,0,true)
    local b=curve(x,0,uy,p.tracks[pair.last].y,um,0,false)
    curves[#curves+1]=a;curves[#curves+1]=b;pairCurves[pair]={a,b}
   end
   if cfg.terminus or cfg.turnback then
    for _,pair in ipairs(p.pairs)do
     local routes=pairCurves[pair]
     if routes and pair.count==2 then
     local x=-20
     local ly,lm=compact.at(routes[1],x);local uy,um=compact.at(routes[2],x)
     curves[#curves+1]=curve(x,0,ly,p.tracks[pair.last].y,lm,0,true)
     curves[#curves+1]=curve(x,0,uy,p.tracks[pair.first].y,um,0,false)
    end end
   end
   local before=#lanes
   append(compact.build(curves,cfg.terminus or cfg.turnback))
   if not cfg.terminus then mirrorSince(before)end
  end
 end
 return {plan=p,laneLists=lanes,edgeLists=ports}
end
return M
