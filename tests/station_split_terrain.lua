-- Render the shipped descriptors. A single platform track splits into
-- two at an end with a crossover. The far branch used to run into grass.
return function(resource,equal)
 local function near(a,b)return math.abs(a-b)<1e-6 end
 local function valid(face)
  assert(#face>=3)
  local area=0
  for i,a in ipairs(face)do
   local b=face[i%#face+1]
   assert(a[3]==0 and (not near(a[1],b[1]) or not near(a[2],b[2])),"Collapsed split face")
   area=area+a[1]*b[2]-a[2]*b[1]
  end
  assert(area>1e-6,"Degenerate or reversed split face")
 end
 -- Merge the intervals cut by a transverse line. Checking only the outside
 -- silhouette would miss grass or a terrain seam between the two branches.
 local function extent(faces,x)
  local segments={}
  for _,face in ipairs(faces)do
   local lo,hi=math.huge,-math.huge
   for i,a in ipairs(face)do
    local b=face[i%#face+1]
    if b[1]~=a[1] then
     local f=(x-a[1])/(b[1]-a[1])
     if f>=-1e-7 and f<=1+1e-7 then
      local y=a[2]+f*(b[2]-a[2])
      lo,hi=math.min(lo,y),math.max(hi,y)
     end
    end
   end
   if hi>=lo then segments[#segments+1]={lo,hi}end
  end
  table.sort(segments,function(a,b)return a[1]<b[1]end)
  local lo,hi=math.huge,-math.huge
  for i,s in ipairs(segments)do
   if i==1 then lo=s[1]else assert(s[1]<=hi+1e-6,"Uncovered split seam at "..x)end
   hi=math.max(hi,s[2])
  end
  return lo,hi
 end
 local function check(result,L,through)
  local sub=result.subconstructions[1]
  local ground,alignment={},sub.terrainAlignmentLists[1]
  assert(alignment.type=="EQUAL")
  for _,piece in ipairs(sub.groundFaces)do
   if piece.modes[1].key=="::/infrastructure/street/shared/street_fill.gtex" then
    valid(piece.face)
    ground[#ground+1]=piece.face
   end
  end
  for _,face in ipairs(alignment.faces)do valid(face)end
  assert(#result.edgeLists==(through and 2 or 1))
  for _,edge in ipairs(result.edgeLists)do
   local x=edge.edges[edge.snapNodes[1]+1][1][1]
   local start,sign=x<0 and 0 or L,x<0 and -1 or 1
   local distance=math.abs(x-start)
   local split=distance-10
   assert(split>0 and (sign==-1 or through))
   for i=0,distance*4 do
    local at=start+sign*i/4
    local t=math.min(1,i/4/split)
    local axis=2.5*t*t*(3-2*t)
    local lo,hi=extent(ground,at)
    local low,high=extent(alignment.faces,at)
    assert(lo<=-axis-1.5+1e-6 and hi>=axis+1.5-1e-6,"Incomplete double approach at "..at)
    assert(low<=lo and near(high,hi+1),"Incorrect grading along split at "..at)
    if t==1 then assert(near(hi,5.65),"Incomplete port shoulder")end
   end
  end
  local _,top=extent(ground,1)
  assert(near(top,1.5),"Split fill must stop at platform")
 end
 local cases=0
 for _,name in ipairs({"configurable_light_rail_station","cargo_light_rail_station"})do
  local ref=resource(name..".con.lua").updateScript
  local script,fn=ref.fileName:match("::/(.-)@(.+)$")
  local run=resource(script..".lua")[fn]
  for kind=1,2 do for fence=1,2 do for length=1,5 do
   local previous
   for power=1,2 do
    local p={placement=2,stationType=kind,platformLength=length,ulrTrackCount=1,turnback=2,
     ulrPlatformAccess=1+length%2,fence=fence,ulrPowerSupply=power,seed=42}
    local result=run(ref.params,p)
    check(result,20+length*20,kind==1)
    local sub=result.subconstructions[1]
    if previous then
     assert(equal(previous.groundFaces,sub.groundFaces) and equal(previous.terrainAlignmentLists,sub.terrainAlignmentLists))
    end
    previous=sub
    cases=cases+1
   end
  end end end
 end
 print("PASS: "..cases.." single-track split terrain layouts, both branches and complete STREET port coverage.")
end
