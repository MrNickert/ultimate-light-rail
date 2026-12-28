-- Interior strips in a switched Surface throat. Follow the main tram lanes,
-- keeping every crossover in the obstacle set even when it is not a guide.
local curves=require "mrnickert_ultimate_metro::/station_track_curves.lua"
local function guide(lanes,t,sign,centre)
 local best
 for _,path in ipairs(lanes)do
  if path.y==t.y and (not best or path.length>best.length or
   (path.length==best.length and sign*(path.endY-centre)>0))then best=path end
 end
 return best
end

local function at(path,x)
 for _,c in ipairs(path)do
  if x>=c.x0 and x<=c.x1 then return curves.at(c,x)end
 end
end

return function(ctx,group,lanes,samples,clear,origin,dir,strip,deckZ,fan,crossover,triple)
 local guides,lo,hi={},{},{}
 local island=ctx.variable and ctx.variable.island
 -- In the three-island fan the diagonal from the outer platform and
 -- the spine bound a single open pocket. Trace their common envelope.
 local diagonal
 if fan and island and group.count==6 then
  for _,path in ipairs(lanes)do
   if path.y==ctx.plan.tracks[group.last].y and path.length<ctx.plan.approach
    and (not diagonal or path.length<diagonal.length)then diagonal=path end
  end
 end
 local rails={}
 local function available(a,b)
  -- Two inward brackets extend at most 2 x 0.4225 m between covers.
  return clear(samples,a,b) and clear(rails,a,b,.90)
 end
 for i=group.first,group.last do
  local t=ctx.plan.tracks[i]
  local pair=ctx.plan.pairs[t.pair]
  local side=i==pair.first and -1 or 1
  local path=guide(lanes,t,side,group.y)
  local g={side=side,track=t,port=pair==group.rootPair,used={},n=path.length*2}
  guides[#guides+1]=g
  for j=0,g.n do
   local y,m=at(path,j/2)
   g[j]={y,1.62*math.sqrt(1+m*m)}
   lo[j]=math.min(lo[j]or math.huge,y)
   hi[j]=math.max(hi[j]or -math.huge,y)
  end
 end
 -- Search in half-metre cells. Fit normal support spacing only after
 -- finding the uninterrupted stretch, then check the actual chords.
 local function scan(g,side,anchor)
  local spine=g.port and g.side==1
  local bend=diagonal and spine and side>0 and not anchor
  -- Leave only the connected median extension on this side of the spine.
  if diagonal and spine and side<0 and not anchor then return end
  local function point(j)
   local y=g[j][1]+side*g[j][2]
   if bend and j/2<=diagonal.length then
    local v,m=at(diagonal,j/2)
    y=math.max(y,v+1.62*math.sqrt(1+m*m))
   end
   if y<=lo[j] or y>=hi[j]then return end
   return {j/2,y}
  end
  local function emit(first,last)
   local span=(last-first)/2
   if anchor=="platform" and first>3 then return end
   local attached=anchor=="port" or (first==0 and side==g.track.side and not ctx.crossing)
   -- One complete support bay fits beside each outside pair of a
   -- four-track side fan. Keep the same clearance to the tram lanes.
   local short=anchor=="junction" or anchor=="fork" or fan and not island and group.count==4 and not anchor
    and side==-g.side and (g==guides[1] or g==guides[#guides])
   if span<(attached and 2 or short and 3.5 or 4)then return end
   local a,b=point(first),point(last)
   local length=math.sqrt(span^2+(b[2]-a[2])^2)
   local n=math.max(math.ceil(length/4),math.floor(length/3+.5))
   -- Ease the change from diagonal to spine. Match the spine tangent
   -- at the exit and distribute the turn over shorter, checked chords.
   local slope
   if bend then
    slope=(b[2]-point(last-1)[2])*2
    n=math.ceil(length/2)
   end
   local points={}
   for i=0,n do
    local f=i/n
    local p
    if bend then
     p={a[1]+span*f,b[2]-slope*span*(1-f)+(a[2]-b[2]+slope*span)*(1-f)^2}
    else p=point(first+math.floor((last-first)*f+.5))end
    if i>0 and not available(points[i-1],p)then return end
    points[i]=p
   end
   strip(ctx,-dir*side,n,function(f)
    local p=points[math.floor(n*f+.5)]
    return origin+dir*p[1],p[2],deckZ
   end)
   for j=first+1,last do g.used[j]=true end
   -- Subsequent branches must also clear the selected strip.
   for i=1,n do
    local a,b=points[i-1],points[i]
    local count=math.ceil((b[1]-a[1])*4)
    for k=0,count do
     rails[#rails+1]={a[1]+(b[1]-a[1])*k/count,a[2]+(b[2]-a[2])*k/count}
    end
   end
  end
  local start=side==g.track.side and 0 or 3
  local last=g.n
  for j=g.n,start+1,-1 do
   local a,b=point(j-1),point(j)
   if g.used[j] or not a or not b or not available(a,b)then
    emit(j,last)
    if anchor=="port" or anchor=="junction" then return end
    last=j-1
   end
  end
  emit(start,last)
 end
 -- Anchor the median port rails and platform gaps first. Give the
 -- diagonals between each pair priority over isolated outward strips.
 for _,g in ipairs(guides)do if g.port then scan(g,-g.side,"port")end end
 for _,g in ipairs(guides)do scan(g,g.side,"platform")end
 for _,g in ipairs(guides)do scan(g,-g.side)end
 for _,g in ipairs(guides)do scan(g,g.side)end
 -- Extra island pockets take only space left by the completed strips.
 if triple then
  for _,path in ipairs(lanes)do
   if path.y==guides[2].track.y and path.length<ctx.plan.approach then crossover=path end
  end
 end
 if crossover and (group.count==3 or group.count==6)then
  local function extra(path,track,side,anchor)
   local g={track=track,used={},n=crossover.length*2}
   for j=0,g.n do
    local y,m=at(path,j/2)
    g[j]={y,1.62*math.sqrt(1+m*m)}
   end
   scan(g,side,anchor)
  end
  if not triple then extra(crossover,guides[1].track,1,"platform")end
  if group.count==3 then
   local last=guides[#guides].track
   extra(guide(lanes,last,-1,group.y),last,-1,"junction")
   if triple then extra(crossover,guides[2].track,1,"fork")end
  end
 end
end
