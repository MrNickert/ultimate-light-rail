-- Standard ULR architecture around the shared variable operational network.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local M={}
local function platform(ctx,p,index)
 local hole=ctx.holes[index]
 local y0,y1=p.y-2.5,p.y+2.5
 local function piece(x0,x1,a,b)
  if x1<=x0 or b<=a then return end
  if ctx.H>0 then G.slab(ctx,x0,x1,a,b,ctx.H,0.8)end
  if p.modules then
   x0=ctx.components.variableFloor(ctx.sub.models,p.modules.platform,x0,x1,a,b,ctx.H)
  end
  G.floor(ctx,x0,x1,a,b)
 end
 local nativeFloor=ctx.nativeUnderpassFloors and ctx.nativeUnderpassFloors[index]
 if nativeFloor then
  -- Native assembly owns the whole 40m platform floor, not just its mouths.
  piece(0,nativeFloor.x0,y0,y1);piece(nativeFloor.x1,ctx.L,y0,y1)
 elseif hole then
  piece(0,hole.x0,y0,y1);piece(hole.x1,ctx.L,y0,y1)
  piece(hole.x0,hole.x1,y0,hole.y0);piece(hole.x0,hole.x1,hole.y1,y1)
 else piece(0,ctx.L,y0,y1)end
 if ctx.H==0 then G.ground(ctx,G.rect(0,ctx.L,y0,y1))end
end
-- One continuous foundation, not one intersecting concrete ribbon per route.
-- The station body excludes physical platform bands, which own their stair holes.
local function deckBounds(ctx,x)
 local lo,hi=math.huge,-math.huge
 for i=1,ctx.vehicleCount do
  local nodes=ctx.sub.laneLists[i].nodes
  for j=1,#nodes,2 do
   local a,b=nodes[j],nodes[j+1]
   local dx=b[1][1]-a[1][1]
   if math.abs(dx)>1e-8 then
    local t=(x-a[1][1])/dx
    if t>=-1e-8 and t<=1+1e-8 then
     t=math.max(0,math.min(1,t));local t2,t3=t*t,t*t*t
     local y=(2*t3-3*t2+1)*a[1][2]+(t3-2*t2+t)*a[2][2]+(-2*t3+3*t2)*b[1][2]+(t3-t2)*b[2][2]
     lo=math.min(lo,y-1.6);hi=math.max(hi,y+1.6)
    end
   end
  end
 end
 assert(lo<hi,"missing elevated deck cross section")
 return lo,hi
end
-- Shared silhouette for the foundation and its two outside fence runs.
local function outerBounds(ctx,x)
 local A=ctx.plan.approach
 local t=x<0 and -x/A or (x-ctx.L)/A
 t=math.max(0,math.min(1,t))
 local smooth=t*t*(3-2*t)
 local half=ctx.options.oneWay and 2.9 or 5.65
 local lo=ctx.plan.minY+(ctx.plan.groups[1].y-half-ctx.plan.minY)*smooth
 local hi=ctx.plan.maxY+(ctx.plan.groups[#ctx.plan.groups].y+half-ctx.plan.maxY)*smooth
 local railLo,railHi=deckBounds(ctx,x)
 local margin=0.1*4*t*(1-t)
 return math.min(lo,railLo+0.1-margin),math.max(hi,railHi-0.1+margin)
end
M.outerBounds=outerBounds
local streetFill="::/infrastructure/street/shared/street_fill.gtex"
-- Extend only the bare side of a single-track split, outside the platform
-- and all access openings. The first face tapers to a point at the platform.
local function splitGround(ctx,faces,right)
 local A=ctx.plan.approach
 local steps=math.ceil(A/1.5)
 local start,sign=right and ctx.L or 0,right and 1 or -1
 local base=ctx.plan.maxY
 local prevX,prevY=start,base
 for i=1,steps+1 do
  local x=start+sign*(i<=steps and A*(i/steps) or A+10)
  local y=ctx.plan.groups[1].y+5.65
  if i<=steps then local _,hi=outerBounds(ctx,x);y=hi end
  local function strip(offset)
   local x0,x1,y0,y1=prevX,x,prevY,y
   if not right then x0,x1,y0,y1=x,prevX,y,prevY end
   local face={{x0,base+offset,0},{x1,base+offset,0}}
   if y1>base then face[#face+1]={x1,y1+offset,0}end
   if y0>base then face[#face+1]={x0,y0+offset,0}end
   return face
  end
  G.ground(ctx,strip(0),streetFill)
  faces[#faces+1]=strip(1)
  prevX,prevY=x,y
 end
end
local function approachFences(ctx)
 if ctx.H==0 and not ctx.spec.fence then return end
 local A=ctx.plan.approach
 local half=ctx.options.oneWay and 2.9 or 5.65
 local function endFences(right)
  local x0=right and ctx.L or 0
  local sign=right and 1 or -1
  for _,side in ipairs({1,2})do
   local bodyY=side==1 and ctx.plan.minY or ctx.plan.maxY
   local portY=side==1 and ctx.plan.groups[1].y-half or ctx.plan.groups[#ctx.plan.groups].y+half
   local previous={x0,bodyY,ctx.F}
   if A>0 then
    local steps=math.ceil(A/1.5)
    for i=1,steps do
     local t=i/steps;local x=x0+sign*A*t
     local lo,hi=outerBounds(ctx,x)
     local nextPoint={x,side==1 and lo or hi,ctx.F+(ctx.H-ctx.F)*t}
     G.fenceSegment(ctx,previous,nextPoint);previous=nextPoint
    end
   else
    local nextPoint={x0,portY,ctx.H}
    G.fenceSegment(ctx,previous,nextPoint);previous=nextPoint
   end
   -- Only the outside of the outermost ports; never fence between connections.
   G.fenceSegment(ctx,previous,{x0+sign*(A+10),portY,ctx.H})
  end
 end
 endFences(false);if not ctx.options.terminus then endFences(true)end
end
local function trackBed(ctx)
 local minY,maxY=ctx.plan.minY,ctx.plan.maxY
 local bands={};for _,p in ipairs(ctx.plan.platforms)do bands[#bands+1]={p.y-2.5,p.y+2.5}end
 table.sort(bands,function(a,b)return a[1]<b[1]end)
 local y=minY
 for _,band in ipairs(bands)do
  if band[1]>y then G.deckSlab(ctx,0,ctx.L,y,band[1],ctx.H-0.04,0.76)end
  y=math.max(y,band[2])
 end
 if y<maxY then G.deckSlab(ctx,0,ctx.L,y,maxY,ctx.H-0.04,0.76)end
 local A=ctx.plan.approach
 local function throat(first,last)
  -- Short axis-aligned slices share edges and never overlap. Conservative
  -- bounds at 0.125m intervals include each smooth tram curve and its gauge.
  for x=first,last-1e-8,0.5 do
   local finish=math.min(x+0.5,last)
   local lo,hi=math.huge,-math.huge
   for j=0,4 do local a,b=outerBounds(ctx,x+(finish-x)*j/4);lo=math.min(lo,a);hi=math.max(hi,b)end
   G.deckSlab(ctx,x,finish,lo-0.05,hi+0.05,ctx.H-0.04,0.76)
  end
 end
 -- External ten-metre bridge ports retain their own native bridge geometry.
 if A>0 then throat(-A,0);if not ctx.options.terminus then throat(ctx.L,ctx.L+A)end end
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
local function canopy(ctx,p)
  if p.modules and not p.modules.canopy then return end
  local id="mrnickert_ultimate_metro::/platform_roof20.mdl"
  if p.modules and type(p.modules.canopy)=="table" then id=p.modules.canopy.model end
  for x=0,ctx.L-20,20 do G.add(ctx,id,G.matrix(x,p.y,ctx.F))end
  local rows={2,ctx.L-2,ctx.L/2-10,ctx.L/2+10}
  if ctx.H==0 then
   rows={2,ctx.L-2}
   for x=22,ctx.L-2,20 do
    if not ctx.nativeUnderpassFloors or math.abs(x-ctx.L/2)>=11 then rows[#rows+1]=x end
   end
  end
  local used={}
  for _,x in ipairs(rows)do
   if x>0 and x<ctx.L and not used[x]and (ctx.H==0 or math.abs(x-ctx.L/2)>=10) then
    used[x]=true
    G.add(ctx,"::/assets/stations/rail/era_c_perron_pillar.mdl",G.matrix(x,p.y,ctx.F,1,1,3.82385/3.7637))
    G.add(ctx,"::/assets/stations/rail/era_c_perron_holder.mdl",G.matrix(x,p.y,ctx.F+3.82385))
   end
  end
end
local function furniture(ctx,p,index)
 local bench="::/assets/buildings/res/grd_frn/bench_c_metal.mdl"
 local bin="::/assets/buildings/com/misc/trashcan_c_01.mdl"
 local stop="::/stations/street/small_stops/small_new.mdl"
 if not ctx.spec.kit and not ctx.params.ulrPlacement then
  local L,c=ctx.L,ctx.L/2
  local facing=ctx.plan.tracks[p.tracks[1]].y<p.y and -1 or 1
  -- Only the island straddling a Combi split has a freight half to spare.
  local mixed=false
  if #p.tracks==2 and ctx.params.ulrCombiTracks then
   local n=#ctx.plan.tracks
   local freight=tonumber(ctx.params["ulrCargoTracks"..n]) or 1
   mixed=p.tracks[1]==n-math.max(1,math.min(n-1,math.floor(freight)))
  end
  local y=p.y+(mixed and -.6 or 0)
  local function seat(x)
   local m=G.matrix(x,y,ctx.F)
   m[1],m[2],m[5],m[6]=0,facing,-facing,0
   G.add(ctx,bench,m)
  end
  if ctx.H>0 then
   -- Centre a pair between each end pillar (2 m) and the stair landing.
   local x=(2+c-13)/2
   seat(x);seat(L-x)
   G.add(ctx,bin,G.matrix(x+2,y,ctx.F))
   G.add(ctx,bin,G.matrix(L-x-2,y,ctx.F))
   return
  end
  -- Snap clear of the surface mast row with the rotated model half-length
  -- plus 15 cm of mast and half a metre of walking clearance.
  local function clear(x,r)
   local mast=4+20*math.floor((x-4)/20+.5)
   if math.abs(x-mast)<r+.65 then return mast+(x<mast and -1 or 1)*(r+.65) end
   return x
  end
  local shelterX,seatX,binX=c,c/2,c*1.5
  if ctx.holes[index] then
   if L==40 then shelterX,seatX,binX=nil,6,L-6
   else
    shelterX=(c-12)/2
    seatX,binX=c+13+(c-14)*.3,c+13+(c-14)*.7
   end
  elseif not ctx.options.terminus or #p.tracks==1 then
   -- The centre of an outside Terminus platform is now a public gate.
   shelterX,seatX,binX=c/2,c*1.4,c*1.7
  end
  if shelterX then
   G.add(ctx,stop,G.matrix(clear(shelterX,3.68),p.y-(mixed and 1.25 or 0),ctx.F,1,mixed and .9 or 1))
  end
  seat(clear(seatX,1.07))
  G.add(ctx,bin,G.matrix(clear(binX,.29),y,ctx.F))
  return
 end
 local kit=ctx.spec.kit and ctx.spec.kit.side or {}
 local function place(role,default,x,y)
  if role==false then return end
  local id=type(role)=="table" and role.model or default
  if id then G.add(ctx,id,G.matrix(x,y,ctx.F)) end
 end
 place(kit.benches,bench,3,p.y)
 place(kit.bins,bin,ctx.L-3,p.y)
 place(kit.lights,nil,ctx.L-6,p.y)
 local shelter=p.modules and p.modules.shelter
 if type(shelter)=="table" or (ctx.H==0 and (ctx.L>=60 or not ctx.holes[index])) then
  local x=(type(shelter)=="table" or ctx.hasRoof or (ctx.H==0 and #p.tracks==1)) and 7 or 3
  place(shelter,stop,x,p.y)
 end
end
local function elevated(ctx,first,last)
 trackBed(ctx)
 for i,p in ipairs(ctx.plan.platforms)do
  platform(ctx,p,i);stairs(ctx,p)
  G.guard(ctx,0,p.y-2.5,p.y+2.5,ctx.F)
  G.guard(ctx,ctx.L,p.y-2.5,p.y+2.5,ctx.F)
  G.guard(ctx,ctx.L/2-9,p.y-1.2,p.y+1.2,ctx.F)
  canopy(ctx,p)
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
   local left,right=minY,maxY
   if x<0 or x>ctx.L then
    -- Keep the crossbeam and columns below the actual taper, not the full
    -- platform width projected into empty space at the approach.
    left,right=deckBounds(ctx,x)
   end
   G.slab(ctx,x-1.2,x+1.2,left,right,ctx.H-0.8,0.8)
   local count=math.max(1,math.ceil((right-left)/13))
   for column=1,count do
    local y=left+(right-left)*(column-0.5)/count
    G.add(ctx,"mrnickert_ultimate_metro::/elevated_concrete.mdl",G.matrix(x-0.75,y-0.75,ctx.H-1.6,1.5/6,1.5/4,(ctx.H-1.6)/2.4))
    pads[#pads+1]=G.rect(x-0.9,x+0.9,y-0.9,y+0.9)
   end
   distance=distance+20
  end
 end
 ctx.sub.terrainAlignmentLists={{type="EQUAL",faces=pads,slopeLow=0.3,slopeHigh=0.6}}
 -- Mast pads sit 0.8m outside the body and are 1m wide. Join their entire
 -- footprint to the main deck, rather than leaving isolated floating blocks.
 -- Visual-only shoulders retain the existing placement/collision envelope.
 for _,band in ipairs({{minY-1.3,minY},{maxY,maxY+1.3}})do
  G.slab(ctx,0,ctx.L,band[1],band[2],ctx.H,0.8,true)
  G.add(ctx,"mrnickert_ultimate_metro::/elevated_deck_finish.mdl",G.matrix(0,band[1],ctx.H+0.025,ctx.L/6,(band[2]-band[1])/4,1))
 end
 G.fence(ctx,0,ctx.L,minY,ctx.F);G.fence(ctx,0,ctx.L,maxY,ctx.F)
end
function M.build(ctx)
 local holes=ctx.sub.groundFaces;ctx.sub.groundFaces={}
 local A=ctx.plan.approach
 local first=-A-10
 local last=ctx.options.terminus and ctx.L+(ctx.H>0 and 8 or 7) or ctx.L+A+10
 if ctx.H>0 then
  elevated(ctx,-A,ctx.options.terminus and ctx.L or ctx.L+A)
 else
  local minY=ctx.metroAccess and ctx.plan.minY or (ctx.snapMinY or ctx.plan.minY)
  G.ground(ctx,G.rect(first,ctx.options.terminus and ctx.L or last,minY,ctx.plan.maxY),streetFill)
  for i,p in ipairs(ctx.plan.platforms)do
   platform(ctx,p,i)
   if p.modules and p.modules.canopy then canopy(ctx,p) end
  end
  if ctx.head then
   -- Same rotated physical platform head as the existing two-track builder.
   if not ctx.components or not ctx.components.variableHead(ctx.sub.models,ctx.spec.kit.side.platform,ctx.L,ctx.plan.minY,ctx.plan.maxY)then
    G.add(ctx,"mrnickert_ultimate_metro::/surface_platform.mdl",{0,(ctx.plan.maxY-ctx.plan.minY)/40,0,0,-1,0,0,0,0,0,0.25/1.1,0,ctx.L+2.5,ctx.plan.minY,0,1})
   end
   G.ground(ctx,G.rect(ctx.L,ctx.L+7,ctx.plan.minY,ctx.plan.maxY))
  end
  ctx.sub.terrainAlignmentLists={{type="EQUAL",faces={G.rect(first,last,minY-2.5,ctx.plan.maxY+1)},slopeLow=0.3,slopeHigh=0.6}}
  if ctx.spec.splitGround then
   local faces=ctx.sub.terrainAlignmentLists[1].faces
   splitGround(ctx,faces,false)
   if not ctx.options.terminus then splitGround(ctx,faces,true)end
  end
  if ctx.metroAccess then
   for _,alignment in ipairs(ctx.metroAccess.alignments)do
    ctx.sub.terrainAlignmentLists[#ctx.sub.terrainAlignmentLists+1]=alignment
   end
  end
  if ctx.spec.fence then
   for _,side in ipairs({-1,1})do
    local y=side<0 and ctx.plan.minY or ctx.plan.maxY
    if ctx.outer[side] or (ctx.crossing and side<0) then
     local c=ctx.L/2
     G.fence(ctx,3,c-1.5,y,ctx.F)
     G.fence(ctx,c+1.5,ctx.L-3,y,ctx.F)
    else G.fence(ctx,0,ctx.L,y,ctx.F)end
   end
  end
 end
 approachFences(ctx)
 for _,face in ipairs(holes)do ctx.sub.groundFaces[#ctx.sub.groundFaces+1]=face end
 -- Small furniture stays clear of stair holes. Standard canopy feet also do.
 for index,p in ipairs(ctx.plan.platforms)do furniture(ctx,p,index) end
 -- Native-height transverse arms stay above the existing roof envelope.
 for x=4,ctx.L-2,20 do
  if ctx.H==0 and not ctx.hasRoof then
   -- Keep both the mast and its native BOX collider inside the platforms.
   -- Stretching one arm across the entire station also stretches the negative
   -- side of that box past the street-facing edge (even for three tracks).
   for index,p in ipairs(ctx.plan.platforms)do
    local hole=ctx.holes[index]
    if not hole or x+0.15<=hole.x0 or x-0.15>=hole.x1 then
    for _,owner in ipairs(p.tracks)do
     local direction=ctx.plan.tracks[owner].y<p.y and -1 or 1
     local distance=math.abs(ctx.plan.tracks[owner].y-p.y)
     local t=G.matrix(x,p.y,ctx.F,direction,direction*track.armScale(distance),track.mastScale(ctx.F-ctx.H))
     G.add(ctx,"::/assets/streets/tram_pole_crossbar.mdl",t)
     G.add(ctx,track.ISOLATOR_MODEL,G.matrix(x,ctx.plan.tracks[owner].y,ctx.H+track.WIRE_HEIGHT))
    end
    end
   end
  else
   -- Keep surface pads clear of the street snap plane, 1m from the edge.
   local margin=ctx.H==0 and 0.5 or 0.8
   local left,right=ctx.plan.minY-margin,ctx.plan.maxY+margin
   for _,y in ipairs({left,right})do
    -- Scaling the combined pole/crossbar model also thickens its shaft.
    -- Use native-sized poles with a separate thin transverse suspension wire.
    G.add(ctx,"::/assets/streets/tram_pole.mdl",G.matrix(x,y,ctx.F))
    local pad=ctx.H==0 and 0.25 or 0.5
    G.slab(ctx,x-pad,x+pad,y-pad,y+pad,ctx.F,0.35)
   end
   G.add(ctx,track.WIRE_MODEL,{0,right-left,0,0,-track.WIRE_THICKNESS,0,0,0,0,0,track.WIRE_THICKNESS,0,x,left,ctx.H+track.ARM_UNDERSIDE,1})
   for _,t in ipairs(ctx.plan.tracks)do G.add(ctx,track.ISOLATOR_MODEL,G.matrix(x,t.y,ctx.H+track.WIRE_HEIGHT))end
  end
 end
end
return M
