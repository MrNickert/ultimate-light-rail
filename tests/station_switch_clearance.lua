-- Validate the actual generated rail cover and support against the engine
-- lane splines. Independent of the renderer's choice of route or guard.
local abs,max,sqrt=math.abs,math.max,math.sqrt
local function box(t,half,low,high)
 local scale=sqrt(t[1]^2+t[2]^2)
 local y=(low+high)/2
 return {x=t[13]+y*t[5],y=t[14]+y*t[6],dx=t[1]/scale,dy=t[2]/scale,a=scale*half,b=(high-low)/2}
end
local function distance2(b,x,y)
 x,y=x-b.x,y-b.y
 local dx=max(0,abs(x*b.dx+y*b.dy)-b.a)
 local dy=max(0,abs(x*b.dy-y*b.dx)-b.b)
 return dx*dx+dy*dy
end
local function separate(a,b,seam)
 local x,y=a.x-b.x,a.y-b.y
 local c=abs(a.dx*b.dx+a.dy*b.dy)
 local s=abs(a.dx*b.dy-a.dy*b.dx)
 return abs(x*a.dx+y*a.dy)>=a.a+b.a*c+b.b*s-seam or abs(x*a.dy-y*a.dx)>=a.b+b.a*s+b.b*c-seam
  or abs(x*b.dx+y*b.dy)>=b.a+a.a*c+a.b*s-seam or abs(x*b.dy-y*b.dx)>=b.b+a.a*s+a.b*c-seam
end
local function sample(lane,points,L,group)
 for i=1,#lane.nodes,2 do
  local a,b=lane.nodes[i],lane.nodes[i+1]
  local steps=math.ceil(abs(b[1][1]-a[1][1])*10)
  for j=0,steps do
   local f=j/steps
   local function at(k)
    return (1+f*f*(2*f-3))*a[1][k]+f*(f-1)^2*a[2][k]+f*f*(3-2*f)*b[1][k]+f*f*(f-1)*b[2][k]
   end
   local x=at(1)
   if x<2 or x>L-2 then
    local bucket=math.floor(x)
    points[bucket]=points[bucket] or {}
    table.insert(points[bucket],{x,at(2),group})
   end
  end
 end
end
return function(result,rails,p,n)
 local L=20+20*p.platformLength
 local sub=result.subconstructions[1]
 local points,obstacles,parts={},{},{}
 local groups=#result.edgeLists/(p.stationType==1 and 2 or 1)
 local switched=groups==1 and (p.stationType==2 or p.turnback==2 or p.ulrCombiTracks~=nil)
 local splitIsland=n==5 and p.ulrIsland==2 and groups>1 and (p.stationType==2 or p.turnback==2 or p.ulrCombiTracks~=nil)
 local leftIsland=switched and p.ulrIsland==2 and n>=3 and n<=5
 local rightIsland=leftIsland and n<=4
 local shortOuter=switched and p.ulrIsland==1 and n==5
 local blended=switched and p.ulrIsland==2 and n==6
 local function member(lane)
  for _,node in ipairs(lane.nodes)do
   if node[1][1]==0 or node[1][1]==L then
    for i,term in ipairs(sub.station.terminals)do
     local ref=term.vehicleNode
     local y=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1][2]
     if abs(y-node[1][2])<1e-6 then
      return math.min(groups,math.ceil(i/(n==6 and groups==2 and 3 or 2)))
     end
    end
   end
  end
  error("Unknown terminal on switched lane")
 end
 for _,lane in ipairs(sub.laneLists)do
  if lane.transportModes[1]=="TRAM" then sample(lane,points,L,member(lane))end
 end
 for _,m in ipairs(sub.models)do
  if m.id=="mrnickert_ultimate_metro::/lightrail_fence.mdl" then
   obstacles[#obstacles+1]=box(m.transf,.814,-.028,.028)
  end
 end
 local approach=-result.edgeLists[1].edges[2][1][1]
 local coverage={{0,0},{0,0}}
 local flankCount=0
 -- Switched flanks append after all R116 platform and port spans.
 -- In a five-track layout adjacent clear pairs remain in the obstacle set.
 local lastPlatform=0
 for i,t in ipairs(rails)do if t[13]>0 and t[13]<L then lastPlatform=i end end
 for i=lastPlatform+1,#rails do
  local t=rails[i]
  local x=t[13]
  local cover=box(t,1.5,-.09,.09)
  local foot=box(t,.085,.0745,.4225)
  assert((x<0 or x>L) and abs(t[3])<1e-6,"New flank outside the flat approach")
  local at=x<0 and -x or x-L
  local half=1.5*abs(t[1])
  assert(at-half>=-1e-5 and at+half<=approach+1e-5,"Third rail overruns throat")
  local datum=p.placement==3 and 12 or 0
  assert(cover.a>=.69 and cover.a<=2 and abs(t[15]+.49-datum)<1e-6 and abs(t[11]-1)<1e-6,string.format("Invalid switch span %.3f at %.3f,%.3f",cover.a*2,x,t[14]))
  local endIndex=x<0 and 1 or 2
  local side=t[14]<0 and 1 or 2
  local below,above={},{}
  local nearest=math.huge
  for k=math.floor(x-4),math.floor(x+4)do
   for _,q in ipairs(points[k] or {})do
    if abs(q[1]-x)<.1 then
     if q[2]<t[14] then below[q[3]]=true else above[q[3]]=true end
    end
    nearest=math.min(nearest,distance2(cover,q[1],q[2]))
    assert(distance2(foot,q[1],q[2])>=.9^2,"Support in running path")
   end
  end
  local rightFlank=rightIsland and above[1] and not below[1] and side==1
  if splitIsland and groups==3 and t[14]>9 then
   if t[14]>13 then
    assert(below[3] and not above[3] and at-half>=approach*.24 and at+half<=approach*.79,"Outer rail intrudes at platform or port")
   else
    assert(above[3] and not below[3] and at+half<=approach*.86,"Inner rail outside singleton throat")
   end
  elseif splitIsland and groups==2 and above[2] and not below[2] and below[1] and not above[1] then
   assert(at+half<=15.01 and t[14]>=-1.62 and t[14]<1,"Exposed flank outside the middle platform continuation")
  elseif n==1 or rightFlank or ((leftIsland or shortOuter) and below[1] and not above[1] and side==2)then
   if rightFlank then assert(at+half<=22 and at-half>=-1e-6,"Right island flank should stop before the port")end
   if shortOuter then assert(at-half>=16 and at+half<=24,"Five-track outside rail extended beyond the selected gap")end
   coverage[endIndex][side]=coverage[endIndex][side]+2*half
   flankCount=flankCount+1
  else
   local inside=false
   for g=1,groups do
    local singleton=n==5 and groups==3 and g==3
    if not singleton and below[g] and above[g]then inside=true end
   end
   assert(inside,"External rail on switched multi-track group")
  end
  -- The central chord of the six-track island bend blends two separate
  -- lane axes. Check its joined ends below, allowing the cover to swing
  -- 10 cm farther away from the guide here only. Keep the minimum gap.
  local blendCentre=blended and abs(at-18)<.01 and abs(t[14]-6.1)<.1
  assert(nearest>=1.25^2 and nearest<(blendCentre and 1.8 or 1.7)^2,string.format("Nearest cover distance %.3f at %.3f,%.3f",sqrt(nearest),x,t[14]))
  for _,f in ipairs(obstacles)do
   if abs(f.x-x)<4 and abs(f.y-t[14])<4 then
    if p.placement==3 then
     local seat={x=x+.288*t[5],y=t[14]+.288*t[6],dx=1,dy=0,a=.12,b=.16}
     assert(separate(seat,f,0),"Elevated footing intersects guard")
    end
    assert(separate(cover,f,0) and separate(foot,f,0),string.format("Rail (%.2f,%.2f) intersects fence (%.2f,%.2f)",x,t[14],f.x,f.y))
   end
  end
  parts[#parts+1]={t=t,cover=cover,foot=foot}
 end
 for _,a in ipairs(parts)do
  for _,t in ipairs(rails)do
   if t~=a.t and abs(t[13]-a.t[13])<4.2 and abs(t[14]-a.t[14])<4.2 then
    local cover,foot=box(t,1.5,-.09,.09),box(t,.085,.0745,.4225)
    -- Adjacent curved spans meet at a mitre, allowing up to 2 cm at the corner.
    assert(separate(a.cover,cover,.02) and separate(a.foot,foot,0)
     and separate(a.cover,foot,0) and separate(a.foot,cover,0),string.format("Overlap %.2f %.2f vs %.2f %.2f",a.t[13],a.t[14],t[13],t[14]))
   end
  end
 end
 if n==1 or leftIsland then
  local total=0
  for i=1,p.stationType==1 and 2 or 1 do
   if rightIsland then
    assert(coverage[i][1]>=20 and coverage[i][1]<=22,"Expected a short right island flank from the platform")
    total=total+coverage[i][1]
   end
   for side=leftIsland and 2 or 1,2 do
    local length=coverage[i][side]
    assert(length>=approach*.85,"Too little coverage on an unobstructed outer flank")
    total=total+length
   end
  end
  assert(total>=2.3*flankCount,"Excessive support density on outer flanks")
 end
 if n>=2 and (groups==1 or splitIsland)then
  -- Inspect the two ends independently, measuring X away from the platform.
  for index=1,p.stationType==1 and 2 or 1 do
   local function railAt(distance,target,tolerance)
    for _,part in ipairs(parts)do
     local t=part.t
     local x=index==1 and -distance or L+distance
     local localX=(x-t[13])/t[1]
     if abs(localX)<=1.50001 and abs(t[14]+localX*t[2]-target)<=tolerance then return true end
    end
    return false
   end
   if splitIsland and groups==3 then
    assert(railAt(0,11.38,.001) and railAt(.5*approach,10.625,.3) and railAt(.84*approach,10,.3),"Incomplete singleton inner rail")
    assert(railAt(.3*approach,15.55,.4) and railAt(.5*approach,16.5,.3) and railAt(.74*approach,17.6,.3),"Incomplete singleton outer rail")
   elseif splitIsland then
    assert(railAt(0,-1.62,.001) and railAt(7,-.9,.2) and railAt(15,.95,.1),"Detached middle platform continuation")
    assert(railAt(16.6,6.8,.15) and railAt(19.9,5.58,.15),"Missing diagonal leg of V")
    assert(railAt(14.6,5.62,.15) and railAt(17.9,5.25,.15),"Missing straight leg of V")
    local v={}
    for _,part in ipairs(parts)do
     local t=part.t
     local at=index==1 and -t[13] or t[13]-L
     if at>14 and at<20 and t[14]>5 and t[14]<7 then v[#v+1]=t end
    end
    assert(#v==2,"Unexpected V subdivisions")
    for i,t in ipairs(v)do
     local axis=box(v[3-i],1.5,0,0)
     for _,d in ipairs({-1.5,1.5})do
      assert(distance2(axis,t[13]+d*t[1],t[14]+d*t[2])>=.9^2,"V legs pinch")
     end
    end
   else
   for _,side in ipairs({-1,1})do
    assert(railAt(approach,.88*side,.0001),"Missing median extension at port")
    assert(railAt(approach-1.9,.88*side,.5),"Truncated port extension")
   end
   for i=2,n-1 do
    local term=sub.station.terminals[i]
    local node=term.vehicleNode
    local y=sub.laneLists[node[1]+1].nodes[node[2]+1][1][2]
    assert(railAt(2,y+1.62,.45) or railAt(2,y-1.62,.45),"No internal strip for platform track "..i)
   end
   if n==6 and p.ulrIsland==1 then
    for _,side in ipairs({-1,1})do
     assert(railAt(2,8.88*side,.3) and railAt(2,4.12*side,.3),"Missing strip between platform pairs")
     -- Staggered attachments shift the two diagonal pairs laterally.
     local axis=side<0 and -7.15 or 5.2
     assert(railAt(21,axis-.7,.45) and railAt(21,axis+.7,.45),"Missing diagonal rail in open switch pocket")
    end
    assert(railAt(23,0,1.1),"Missing central rail between switch conflicts")
   end
   if switched and n==4 and p.ulrIsland==1 then
    for _,side in ipairs({-1,1})do
     assert(railAt(17.5,side*3,.65) and railAt(20,side*2.7,.65),"Missing short four-track pocket")
    end
   elseif shortOuter then
    assert(coverage[index][2]>=5 and coverage[index][2]<=7,"Five-track outside strip must stay short")
    assert(railAt(20,9.2,.35) and not railAt(21.5,5.4,.4),"Use only the left exterior of the diagonal")
   elseif switched and n==6 and p.ulrIsland==2 then
    -- Looking from the port towards the platform, +Y is the left side.
    assert(not railAt(28,1.4,.5),"Isolated lower middle strip remained")
    assert(railAt(15.5,8.2,1.1) and railAt(17.5,6.1,.9),"Left diagonal missing")
    assert(railAt(20,5,.35) and railAt(21.9,5,.45),"Left vertical pocket missing")
    local bend={}
    for _,part in ipairs(parts)do
     local t=part.t
     local at=index==1 and -t[13] or t[13]-L
     if at>14 and at<22 and t[14]>4.7 and t[14]<10 then
      local half=(index==1 and -1 or 1)*1.5*(t[1]>0 and 1 or -1)
      local span=abs(half*t[1])
      -- Exclude the separate diagonal parallel to the new bend.
      if t[14]<9.15-(at-14)*.51 then
       bend[#bend+1]={at-span,t[14]-half*t[2],at+span,t[14]+half*t[2]}
      end
     end
    end
    table.sort(bend,function(a,b)return a[1]<b[1]end)
    assert(#bend>1)
    local function onGuide(at,y,diagonal)
     local x=index==1 and -at or L+at
     local d=math.huge
     for k=math.floor(x-2),math.floor(x+2)do
      for _,q in ipairs(points[k] or {})do
       if (diagonal and q[2]>5 and q[2]<9) or (not diagonal and q[2]>3 and q[2]<4)then
        d=math.min(d,(q[1]-x)^2+(q[2]-y)^2)
       end
      end
     end
     assert(d>=1.5^2 and d<=1.7^2,"Bend endpoint detached from its tram guide")
    end
    local x,y=14,bend[1][2]
    onGuide(x,y,true)
    for _,segment in ipairs(bend)do
     assert(abs(x-segment[1])<1e-5 and abs(y-segment[2])<1e-5,"Gap in smoothed crossover bend")
     x,y=segment[3],segment[4]
    end
    assert(abs(x-22)<1e-5,"Detached bend at spine")
    onGuide(x,y,false)
   end
   if rightIsland then
    local y=n==3 and -7.86 or -11.86
    assert(railAt(0,y,.001),"Right flank detached from island platform")
    assert(railAt(20,n==3 and -5.2 or -6.3,.35),"Premature end of right flank")
   end
   if switched and p.ulrIsland==2 then
    if n==3 then
     assert(railAt(1.6,-4.7,.3) and railAt(7,-2.25,.4),"Upper three-track diagonal missing")
     assert(railAt(17,-.65,.3) and railAt(19.8,-1.85,.3),"Lower three-track diagonal missing")
    elseif n==6 then
     assert(railAt(1.6,-15.18,.3) and railAt(6.9,-12,.4),"Upper six-track diagonal missing")
    end
   end
   end
  end
 end
end
