-- Standard ULR architecture around the shared variable operational network.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local M={}
local function platform(ctx,p,index)
 local hole=ctx.holes[index]
 local y0,y1=p.y-2.5,p.y+2.5
 local function piece(x0,x1,a,b)
  if x1<=x0 or b<=a then return end
  if ctx.H>0 then G.slab(ctx,x0,x1,a,b,ctx.H,0.8)end
  G.floor(ctx,x0,x1,a,b)
 end
 if hole then
  piece(0,hole.x0,y0,y1);piece(hole.x1,ctx.L,y0,y1)
  piece(hole.x0,hole.x1,y0,hole.y0);piece(hole.x0,hole.x1,hole.y1,y1)
 else piece(0,ctx.L,y0,y1)end
 if ctx.H==0 then G.ground(ctx,G.rect(0,ctx.L,y0,y1))end
end
local function trackSupport(ctx,lane)
 for i=1,#lane.nodes,2 do
  local a,b=lane.nodes[i],lane.nodes[i+1]
  local count=math.max(1,math.ceil(math.sqrt((b[1][1]-a[1][1])^2+(b[1][2]-a[1][2])^2)/3))
  local function at(t)
   local t2,t3=t*t,t*t*t
   return {(2*t3-3*t2+1)*a[1][1]+(t3-2*t2+t)*a[2][1]+(-2*t3+3*t2)*b[1][1]+(t3-t2)*b[2][1],
    (2*t3-3*t2+1)*a[1][2]+(t3-2*t2+t)*a[2][2]+(-2*t3+3*t2)*b[1][2]+(t3-t2)*b[2][2]}
  end
  local first=at(0)
  for j=1,count do
   local last=at(j/count);local dx,dy=last[1]-first[1],last[2]-first[2]
   local len=math.sqrt(dx*dx+dy*dy)
   if len>1e-8 then
    local nx,ny=-dy/len,dx/len
    G.add(ctx,"mrnickert_ultimate_metro::/elevated_concrete.mdl",{dx/6,dy/6,0,0,nx*3.1/4,ny*3.1/4,0,0,0,0,0.76/2.4,0,first[1]-nx*1.55,first[2]-ny*1.55,ctx.H-0.04,1})
   end
   first=last
  end
 end
end
local function paving(ctx,x0,x1,y0,y1,z)
 for x=x0,x1-1e-8,3 do for y=y0,y1-1e-8,3 do
  G.add(ctx,"mrnickert_ultimate_metro::/elevated_paving.mdl",G.matrix(x,y,z,math.min(3,x1-x)/3,math.min(3,y1-y)/3,1))
 end end
end
local function stairs(ctx,p)
 local c=ctx.L/2
 local low,high=c-9,c+9
 local rise=ctx.F-0.15
 for i=1,61 do G.slab(ctx,low+(i-1)*18/61,low+i*18/61,p.y-1.2,p.y+1.2,0.15+i*rise/61,rise/61)end
 local t=G.matrix(low,p.y-1.2,0.15,18/6,2.4/4,0.25/2.4);t[3]=rise/6
 G.add(ctx,"mrnickert_ultimate_metro::/elevated_concrete.mdl",t)
 for _,y in ipairs({p.y-1.25,p.y+1.25})do
  G.fence(ctx,low,high,y,ctx.F)
  G.fence(ctx,low,high,y,0.15,rise)
 end
end
local function elevated(ctx,first,last)
 for i=1,ctx.vehicleCount do trackSupport(ctx,ctx.sub.laneLists[i])end
 for i,p in ipairs(ctx.plan.platforms)do
  platform(ctx,p,i);stairs(ctx,p)
  G.guard(ctx,0,p.y-2.5,p.y+2.5,ctx.F)
  G.guard(ctx,ctx.L,p.y-2.5,p.y+2.5,ctx.F)
  G.guard(ctx,ctx.L/2-9,p.y-1.2,p.y+1.2,ctx.F)
  for x=0,ctx.L-20,20 do G.add(ctx,"mrnickert_ultimate_metro::/platform_roof20.mdl",G.matrix(x,p.y,ctx.F))end
  local rows={2,ctx.L-2,ctx.L/2-10,ctx.L/2+10}
  local used={}
  for _,x in ipairs(rows)do
   if x>0 and x<ctx.L and not used[x]and math.abs(x-ctx.L/2)>=10 then
    used[x]=true
    G.add(ctx,"::/assets/stations/rail/era_c_perron_pillar.mdl",G.matrix(x,p.y,ctx.F,1,1,3.82385/3.7637))
    G.add(ctx,"::/assets/stations/rail/era_c_perron_holder.mdl",G.matrix(x,p.y,ctx.F+3.82385))
   end
  end
 end
 local c=ctx.L/2
 local minY,maxY=ctx.plan.minY,ctx.plan.maxY
 local y0,y1=minY-5,maxY+1
 G.slab(ctx,c-10.5,c+10.5,y0,y1,0.10,0.10,true)
 paving(ctx,c-10.5,c+10.5,y0,y1,0.151)
 G.ground(ctx,G.rect(c-10.5,c+10.5,y0,y1))
 local pads={G.rect(c-11,c+11,y0-0.5,y1+0.5)}
 -- Reuse the existing plaza-centred pier rhythm and clear road corridor.
 for _,side in ipairs({-1,1})do
  local distance=10.5
  while c+side*distance>=first+2 and c+side*distance<=last-2 do
   local x=c+side*distance
   G.slab(ctx,x-1.2,x+1.2,minY,maxY,ctx.H-0.8,0.8)
   for _,t in ipairs(ctx.plan.tracks)do
    G.add(ctx,"mrnickert_ultimate_metro::/elevated_concrete.mdl",G.matrix(x-0.75,t.y-0.75,ctx.H-1.6,1.5/6,1.5/4,(ctx.H-1.6)/2.4))
    pads[#pads+1]=G.rect(x-0.9,x+0.9,t.y-0.9,t.y+0.9)
   end
   distance=distance+20
  end
 end
 ctx.sub.terrainAlignmentLists={{type="EQUAL",faces=pads,slopeLow=0.3,slopeHigh=0.6}}
 G.fence(ctx,0,ctx.L,minY,ctx.F);G.fence(ctx,0,ctx.L,maxY,ctx.F)
end
function M.build(ctx)
 local holes=ctx.sub.groundFaces;ctx.sub.groundFaces={}
 local A=ctx.plan.approach
 local first=-A-10
 local last=ctx.options.terminus and ctx.L+8 or ctx.L+A+10
 if ctx.H>0 then elevated(ctx,first,last)
 else
  local minY=ctx.snapMinY or ctx.plan.minY
  G.ground(ctx,G.rect(first,last,minY,ctx.plan.maxY),"::/infrastructure/street/shared/street_fill.gtex")
  for i,p in ipairs(ctx.plan.platforms)do platform(ctx,p,i)end
  if ctx.head then
   G.slab(ctx,ctx.L,ctx.L+8,ctx.plan.minY,ctx.plan.maxY,0.20,0.20,true)
   paving(ctx,ctx.L,ctx.L+8,ctx.plan.minY,ctx.plan.maxY,ctx.F)
   G.ground(ctx,G.rect(ctx.L,ctx.L+8,ctx.plan.minY,ctx.plan.maxY))
  end
  if ctx.publicStair then
   local y=ctx.publicStair.y;local h=ctx.publicHole
   paving(ctx,ctx.L/2-20,h.x0,y-2.5,y+2.5,ctx.F)
   paving(ctx,h.x1,ctx.L/2+20,y-2.5,y+2.5,ctx.F)
   paving(ctx,h.x0,h.x1,y-2.5,h.y0,ctx.F);paving(ctx,h.x0,h.x1,h.y1,y+2.5,ctx.F)
   G.ground(ctx,G.rect(ctx.L/2-20,ctx.L/2+20,y-2.5,y+2.5))
  end
  ctx.sub.terrainAlignmentLists={{type="EQUAL",faces={G.rect(first,last,minY-2.5,ctx.plan.maxY+1)},slopeLow=0.3,slopeHigh=0.6}}
  if ctx.spec.fence then
   for _,y in ipairs({ctx.plan.minY,ctx.plan.maxY})do
    if ctx.options.terminus then G.fence(ctx,0,ctx.L,y,ctx.F)
    elseif tonumber(ctx.params.ulrPlatformAccess)==2 then G.fence(ctx,3,ctx.L-3,y,ctx.F)
    else
     G.fence(ctx,0,ctx.L/2+10.5,y,ctx.F);G.fence(ctx,ctx.L/2+13.5,ctx.L,y,ctx.F)
    end
   end
  end
 end
 for _,face in ipairs(holes)do ctx.sub.groundFaces[#ctx.sub.groundFaces+1]=face end
 -- Small furniture stays clear of stair holes. Standard canopy feet also do.
 for _,p in ipairs(ctx.plan.platforms)do
  G.add(ctx,"::/assets/buildings/res/grd_frn/bench_c_metal.mdl",G.matrix(3,p.y,ctx.F))
  G.add(ctx,"::/assets/buildings/com/misc/trashcan_c_01.mdl",G.matrix(ctx.L-3,p.y,ctx.F))
  if ctx.H==0 and (ctx.L>=60 or not ctx.holes[_])then
   G.add(ctx,"::/stations/street/small_stops/small_new.mdl",G.matrix(3,p.y,ctx.F))
  end
 end
 -- Native-height transverse arms stay above the existing roof envelope.
 for x=4,ctx.L-2,20 do
  local y=ctx.plan.minY-0.8
  local t=G.matrix(x,y,ctx.F,1,(ctx.plan.maxY-y)/3.13368,1)
  G.add(ctx,"::/assets/streets/tram_pole_crossbar.mdl",t)
  if ctx.H>0 then G.slab(ctx,x-0.5,x+0.5,y-0.5,y+0.5,ctx.F,0.35)end
 end
end
return M
