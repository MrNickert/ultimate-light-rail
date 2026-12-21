-- R18 read-only turnout preflight. Plain TRACK records only. No engine reads,
-- proposal creation, profile changes or edits to the supplied neighborhood.
local geometry=require "mrnickert_ultimate_metro::/gui/ulr_builder/geometry.lua"
local M={}
local OFFSET,RADIUS,Z_LIMIT=1.62,.8425,.75
local PAD,ISLAND,MIN=.5,5.5,5 -- planner heuristics, not engine guarantees
local EPS=1e-7
local sides={ordinary=-1,mirror=1,overhead=0,gap=0,hybrid=0}

local function number(n)
 return type(n)=="number" and math.abs(n)<1e8
end

local function id(n)
 return type(n)=="number" and n>=0 and n<2^53 and n==math.floor(n)
end

local function norm(x,y,z)
 return math.sqrt(x*x+y*y+z*z)
end

local function dist(a,b)
 return norm(a.x-b.x,a.y-b.y,a.z-b.z)
end

local function sample(ctx,edge)
 local profile=sides[edge.profile]
 if not profile then return nil,"profile" end
 for _,key in ipairs({"p0","p1","t0","t1"})do
  local p=edge[key]
  if type(p)~="table" or not number(p.x) or not number(p.y) or not number(p.z) then
   return nil,"geometry"
  end
 end
 local a,b,c,d=edge.p0,edge.p1,edge.t0,edge.t1
 local n=math.max(12,math.ceil(4*math.max(dist(a,b),norm(c.x,c.y,c.z),norm(d.x,d.y,d.z))))
 ctx.samples=ctx.samples+n
 if n>1024 or ctx.samples>8192 then return nil,"sample-limit" end
 local points,prev,length={},nil,0
 for i=0,n do
  local p=geometry.hermite(a,b,c,d,i/n)
  local t=geometry.hermiteDerivative(a,b,c,d,i/n)
  local speed=math.sqrt(t.x*t.x+t.y*t.y)
  if speed<1e-6 then return nil,"tangent" end
  if prev then
   local step=dist(prev,p)
   if step<EPS or step>1.0 then return nil,"step" end
   length=length+step
  end
  p.s=length
  p.cx=p.x-profile*OFFSET*t.y/speed
  p.cy=p.y+profile*OFFSET*t.x/speed
  if prev and (p.cx-prev.cx)^2+(p.cy-prev.cy)^2>1 then return nil,"offset-step" end
  points[i+1],prev=p,p
 end
 return {edge=edge,points=points,length=length,side=profile,hits={}}
end

-- Replicate R15's capsule test. On each interval the nearest point of PQ
-- either lies at an endpoint or moves linearly through PQ. Intersect the XY
-- quadratic with the linear height band. Return parameters on AB.
local function contact(a,b,p,q)
 local dx,dy,dz=q.x-p.x,q.y-p.y,q.z-p.z
 local den=dx*dx+dy*dy
 if den<1e-18 then return nil end
 local s=((a.cx-p.x)*dx+(a.cy-p.y)*dy)/den
 local t=((b.cx-p.x)*dx+(b.cy-p.y)*dy)/den
 local function delta(u)
  local v=math.min(1,math.max(0,s+(t-s)*u))
  return a.cx+(b.cx-a.cx)*u-p.x-v*dx,a.cy+(b.cy-a.cy)*u-p.y-v*dy,a.z+(b.z-a.z)*u-p.z-v*dz
 end
 local first,last
 local function clip(left,right)
  if left>=right then return end
  local x,y,z=delta(left)
  local xx,yy,zz=delta(right)
  local vx,vy,vz=xx-x,yy-y,zz-z
  local lo,hi=0,1
  if math.abs(vz)>1e-9 then
   local u,v=(-Z_LIMIT-z)/vz,(Z_LIMIT-z)/vz
   lo,hi=math.max(lo,math.min(u,v)),math.min(hi,math.max(u,v))
  elseif math.abs(z)>Z_LIMIT then return end
  local sq=vx*vx+vy*vy
  local mid=sq>1e-18 and -(x*vx+y*vy)/sq or 0
  local margin=RADIUS^2-(x+vx*mid)^2-(y+vy*mid)^2
  if margin< -1e-12 then return end
  if sq>1e-18 then
   local half=math.sqrt(math.max(0,margin)/sq)
   lo,hi=math.max(lo,mid-half),math.min(hi,mid+half)
  end
  if lo<=hi then
   first=first or left+(right-left)*lo
   last=left+(right-left)*hi
  end
 end
 if math.abs(t-s)>1e-9 then
  local u,v=-s/(t-s),(1-s)/(t-s)
  local f,g=math.max(0,math.min(1,math.min(u,v))),math.max(0,math.min(1,math.max(u,v)))
  clip(0,f);clip(f,g);clip(g,1)
 else clip(0,1) end
 return first,last
end

-- One-metre grid for neighbouring running track centrelines. The previous
-- sample step guard bounds each segment's cell fan-out even on bad inputs.
local function gridFor(track)
 if track.grid then return track.grid end
 local grid={}
 for i=2,#track.points do
  local a,b=track.points[i-1],track.points[i]
  for x=math.floor(math.min(a.x,b.x)),math.floor(math.max(a.x,b.x))do
   local col=grid[x] or {}
   grid[x]=col
   for y=math.floor(math.min(a.y,b.y)),math.floor(math.max(a.y,b.y))do
    local cell=col[y] or {}
    col[y]=cell
    cell[#cell+1]=i
   end
  end
 end
 track.grid=grid
 return grid
end

local function compare(ctx,source,other)
 local grid=gridFor(other)
 local seen={}
 for i=2,#source.points do
  local a,b=source.points[i-1],source.points[i]
  local xmin,xmax=math.min(a.cx,b.cx)-RADIUS,math.max(a.cx,b.cx)+RADIUS
  local ymin,ymax=math.min(a.cy,b.cy)-RADIUS,math.max(a.cy,b.cy)+RADIUS
  local start,finish
  for x=math.floor(xmin),math.floor(xmax)do
   local col=grid[x]
   if col then
    for y=math.floor(ymin),math.floor(ymax)do
     local cell=col[y]
     if cell then
      for _,j in ipairs(cell)do
       if seen[j]~=i then
        seen[j]=i
        ctx.checks=ctx.checks+1
        if ctx.checks>128000 then return nil,"pair-limit" end
        local p,q=other.points[j-1],other.points[j]
        if math.max(p.x,q.x)>=xmin and math.min(p.x,q.x)<=xmax
         and math.max(p.y,q.y)>=ymin and math.min(p.y,q.y)<=ymax then
         local lo,hi=contact(a,b,p,q)
         if lo then
          start=math.min(start or 1,lo)
          finish=math.max(finish or 0,hi)
         end
        end
       end
      end
     end
    end
   end
  end
  if start then
   local hits=source.hits
   hits[#hits+1]={a.s+start*(b.s-a.s)-PAD,a.s+finish*(b.s-a.s)+PAD}
  end
 end
 return true
end

local function arm(track,node)
 local e=track.edge
 local sign=e.node0==node and 1 or -1
 local t=sign==1 and e.t0 or e.t1
 local scale=sign/math.sqrt(t.x*t.x+t.y*t.y)
 return t.x*scale,t.y*scale,t.z*scale,track.side*sign
end

-- Carry any unused safety margin through the node, but only to an actual
-- tangent continuation on the same physical side. No propagation across a gap.
local function spill(ctx,track,node,amount)
 if amount<=EPS then return true end
 local group=ctx.nodes[node]
 if not group.complete then return nil,"spill-unknown" end
 local x,y,z,side=arm(track,node)
 for _,other in ipairs(group.tracks)do
  local u,v,w,opposite=arm(other,node)
  if opposite==-side and x*u+y*v<=-.9995 and math.abs(z+w)<=.04 then
   local length=other.length
   if length<MIN then return nil,"short-edge" end
   other.hits[#other.hits+1]=other.edge.node0==node and {0,amount} or {length-amount,length}
  end
 end
 return true
end

local function merge(hits)
 table.sort(hits,function(a,b)return a[1]<b[1]end)
 local result={}
 for _,hit in ipairs(hits)do
  local last=result[#result]
  if last and hit[1]-last[2]<ISLAND-EPS then last[2]=math.max(last[2],hit[2])
  else result[#result+1]=hit end
 end
 return result
end

local function parameter(track,s)
 if s<=0 then return 0 end
 if s>=track.length then return 1 end
 local points=track.points
 local lo,hi=1,#points
 while hi-lo>1 do
  local m=math.floor((lo+hi)/2)
  if points[m].s>s then hi=m else lo=m end
 end
 return (lo-1+(s-points[lo].s)/(points[hi].s-points[lo].s))/(#points-1)
end

local function finishTrack(plan,track)
 local length=track.length
 if length<MIN then return nil,"short-edge" end
 local spans=merge(track.hits)
 for _,hit in ipairs(spans)do
  local grow=math.max(0,(MIN-(hit[2]-hit[1]))/2)
  local a,b=math.max(0,hit[1]-grow),math.min(length,hit[2]+grow)
  if a==0 then b=math.max(b,MIN) end
  if b==length then a=math.min(a,length-MIN) end
  hit[1]=a<MIN-EPS and 0 or a
  hit[2]=length-b<MIN-EPS and length or b
 end
 local item={id=track.edge.id,profile=track.edge.profile,length=length,cuts={},splits={}}
 local prev=0
 for _,hit in ipairs(merge(spans))do
  local a,b=hit[1],hit[2]
  if a<prev or b>length or b-a<MIN-EPS or (a>0 and a-prev<MIN-EPS)
      or (b<length and length-b<MIN-EPS) then return nil,"piece" end
  local u,v=parameter(track,a),parameter(track,b)
  if a>0 then item.splits[#item.splits+1]=u end
  if b<length then item.splits[#item.splits+1]=v end
  item.cuts[#item.cuts+1]={start=a,finish=b,u0=u,u1=v,length=b-a}
  plan.spans=plan.spans+1
  plan.cutLength=plan.cutLength+b-a
  prev=b
 end
 plan.splits=plan.splits+#item.splits
 plan.edges[#plan.edges+1]=item
 return true
end

function M.plan(edges,degrees)
 if type(edges)~="table" or type(degrees)~="table" or #edges==0 then return nil,"empty" end
 if #edges>48 then return nil,"edge-limit" end
 local ctx={samples=0,checks=0,nodes={}}
 local tracks,ids={},{}
 local plan={edges={},cutLength=0,splits=0,spans=0,partial=0}
 for _,edge in ipairs(edges)do
  if type(edge)~="table" or not id(edge.id) or ids[edge.id] or not id(edge.node0)
    or not id(edge.node1) or edge.node0==edge.node1 then return nil,"topology" end
  ids[edge.id]=true
  local track,why=sample(ctx,edge)
  if not track then return nil,why end
  tracks[#tracks+1]=track
  for _,node in ipairs({edge.node0,edge.node1})do
   local p=node==edge.node0 and edge.p0 or edge.p1
   local group=ctx.nodes[node] or {tracks={},point=p,degree=degrees[node],far={}}
   local far=node==edge.node0 and edge.node1 or edge.node0
   if not id(group.degree) or group.degree<1 then return nil,"degree" end
   -- Mixed tram/rail nodes at the outer boundary can legitimately share
   -- one ID for positions 5 m apart. Never infer continuity through them.
   if group.far[far] or dist(group.point,p)>.1 then group.ambiguous=true end
   group.far[far]=true
   group.tracks[#group.tracks+1]=track
   if #group.tracks>group.degree then return nil,"degree" end
   ctx.nodes[node]=group
  end
 end
 for _,group in pairs(ctx.nodes)do
  group.complete=not group.ambiguous and #group.tracks==group.degree
  if not group.complete then plan.partial=plan.partial+1 end
  if group.degree==3 or group.degree==4 then
   for _,track in ipairs(group.tracks)do
    if track.side~=0 then
     for _,other in ipairs(group.tracks)do
      if other~=track then
       local ok,why=compare(ctx,track,other)
       if not ok then return nil,why end
      end
     end
    end
   end
  end
 end
 for _,track in ipairs(tracks)do
  local left,right=0,0
  for _,hit in ipairs(track.hits)do
   left=math.max(left,-hit[1])
   right=math.max(right,hit[2]-track.length)
   hit[1],hit[2]=math.max(0,hit[1]),math.min(track.length,hit[2])
  end
  local ok,why=spill(ctx,track,track.edge.node0,left)
  if not ok then return nil,why end
  ok,why=spill(ctx,track,track.edge.node1,right)
  if not ok then return nil,why end
 end
 for _,track in ipairs(tracks)do
  if #track.hits>0 then
   if not ctx.nodes[track.edge.node0].complete or not ctx.nodes[track.edge.node1].complete then
    return nil,"partial-joint"
   end
   local ok,why=finishTrack(plan,track)
   if not ok then return nil,why end
  end
 end
 plan.checks,plan.samples=ctx.checks,ctx.samples
 plan.reason=plan.spans==0 and "clear" or "candidate"
 return plan
end

return M
