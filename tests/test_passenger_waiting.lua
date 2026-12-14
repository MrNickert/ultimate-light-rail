return function(resource)
 local waiting=require "mrnickert_ultimate_metro::/passenger_waiting_util.lua"
 local api=require "mrnickert_ultimate_metro::/station_api_v1.lua"
 local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
 local orient=waiting.orient
 local function copy(v)
  if type(v)~="table" then return v end
  local r={};for k,x in pairs(v) do r[k]=copy(x) end;return r
 end
 local function same(a,b)
  assert(type(a)==type(b),"type changed")
  if type(a)~="table" then assert(a==b,"unrelated value changed");return end
  for k,v in pairs(a) do same(v,b[k]) end
  for k in pairs(b) do assert(a[k]~=nil,"extra field") end
 end
 local function equalPoint(a,b)
  return a[1]==b[1] and a[2]==b[2] and a[3]==b[3]
 end
 local checked=0
 local function verify(before,after)
  local restored=copy(after)
  for s,sub in ipairs(after.subconstructions) do
   local old=before.subconstructions[s]
   local reset=restored.subconstructions[s]
   local maps={}
   for i,lane in ipairs(sub.laneLists) do
    local original=old.laneLists[i]
    for j=1,#lane.nodes,2 do
     if not equalPoint(lane.nodes[j][1],original.nodes[j][1]) then
      assert(not lane.forwardOnly,"one-way walking must not change")
      assert(equalPoint(lane.nodes[j][1],original.nodes[j+1][1]))
      assert(equalPoint(lane.nodes[j+1][1],original.nodes[j][1]))
      for axis=1,3 do
       assert(lane.nodes[j][2][axis]==-original.nodes[j+1][2][axis])
       assert(lane.nodes[j+1][2][axis]==-original.nodes[j][2][axis])
      end
      -- Reversing both Hermite endpoints and tangents preserves the full curve.
      reset.laneLists[i].nodes[j]=copy(original.nodes[j])
      reset.laneLists[i].nodes[j+1]=copy(original.nodes[j+1])
      maps[i-1]=maps[i-1] or {}
      maps[i-1][j-1],maps[i-1][j]=j,j-1
     end
    end
   end
   for t,terminal in ipairs(sub.station.terminals) do
    for n,ref in ipairs(terminal.personNodes) do
     local oldRef=old.station.terminals[t].personNodes[n]
     same(sub.laneLists[ref[1]+1].nodes[ref[2]+1][1],old.laneLists[oldRef[1]+1].nodes[oldRef[2]+1][1])
     local map=maps[ref[1]]
     if map and map[ref[2]] then reset.station.terminals[t].personNodes[n][2]=map[ref[2]] end
    end
    -- Supported track profiles have straight platform rails. Test against
    -- their infinite centreline, independently of the helper's nearest edge.
    local rail=sub.laneLists[terminal.vehicleNode[1]+1].nodes
    local p,q=rail[1][1],rail[#rail][1]
    local dx,dy=q[1]-p[1],q[2]-p[2]
    local len=dx*dx+dy*dy
    for _,ref in ipairs(terminal.personEdges) do
     local lane=sub.laneLists[ref[1]+1]
     local a,b=lane.nodes[2*ref[2]+1][1],lane.nodes[2*ref[2]+2][1]
     local x,y=(a[1]+b[1])/2,(a[2]+b[2])/2
     local u=((x-p[1])*dx+(y-p[2])*dy)/len
     local side=(b[1]-a[1])*(p[2]+u*dy-y)-(b[2]-a[2])*(p[1]+u*dx-x)
     assert(side>=-1e-7,"waiting edge faces away from its track")
     checked=checked+1
    end
   end
   local duplicate=copy(sub);orient(duplicate);same(duplicate,sub)
  end
  same(restored,before) -- All geometry, routes, terminals, visuals and terrain.
 end
 -- A curved waiting edge keeps its shape, widths and shared source vectors;
 -- an adjacent unregistered edge and a one-way edge stay byte-for-byte equal.
 local curve=track.lane({{0,5,0},{40,5,0}},{"PERSON"},false,false,
  {{{12,3,1},{19,-2,-1}}})
 curve.nodes[1][3],curve.nodes[2][3]=1.5,2.5
 local fixture={laneLists={track.lane({{0,0,0},{40,0,0}},{"TRAM"},true,false),curve,
  track.lane({{0,7,0},{40,7,0}},{"PERSON"},false,false),copy(curve)},station={terminals={
  {passengers=true,vehicleNode={0,0},personEdges={{1,0},{3,0}},personNodes={{1,0},{1,1},{3,0}}}}}}
 fixture.laneLists[4].forwardOnly=true
 local original=copy(fixture)
 local sourceTangent=curve.nodes[1][2]
 orient(fixture)
 same(sourceTangent,original.laneLists[2].nodes[1][2])
 same(fixture.laneLists[3],original.laneLists[3])
 same(fixture.laneLists[4],original.laneLists[4])
 assert(fixture.laneLists[2].nodes[1][3]==2.5 and fixture.laneLists[2].nodes[2][3]==1.5)
 assert(fixture.station.terminals[1].personNodes[1][2]==1)
 assert(fixture.station.terminals[1].personNodes[2][2]==0)
 -- Do not run the two-sided facing assertion on the intentionally one-way fixture.
 local function compare(build)
  waiting.orient=function(sub) return sub end
  local ok,before=pcall(build)
  waiting.orient=orient
  assert(ok,before)
  verify(before,build())
 end
 for _,placement in ipairs({"surface","elevated","underground"}) do
  for _,kind in ipairs({"through","terminus"}) do
   for _,length in ipairs({40,60,80,100,120}) do
    for _,turnback in ipairs({false,true}) do if not turnback or kind=="through" then
     local spec={apiVersion=1,placement=placement,stationType=kind,platformLength=length,turnback=turnback}
     compare(function() return api.buildStation(spec) end)
    end end
   end
  end
 end
 for level=-1,-4,-1 do for angle=1,4 do
  compare(function() return api.buildStation({apiVersion=1,level=level,stationType="through",platformLength=80,turnback=true},nil,{ulrUndergroundAngle=angle}) end)
 end end
 for _,length in ipairs({40,60,80,100,120}) do
  compare(function() return api.buildStation({apiVersion=1,level=0,stationType="through",platformLength=length},nil,{ulrPlatformAccess=2}) end)
 end
 for _,script in ipairs({"twin_terminus.script.lua","through_station.script.lua","underground_terminus.script.lua","underground_interchange.script.lua"}) do
  compare(function() return resource(script).updateFn({}, {seed=42}) end)
 end
 compare(function() return api.buildInterchange({apiVersion=1,layers={{level=-1,rotation=0},{level=-2,rotation=45},{level=-3,rotation=90},{level=-4,rotation=135}}}) end)
 compare(function() return api.buildInterchange({apiVersion=1,layers={{level=-1},{level=0},{level=1}}}) end)
 -- Rotations and a reflected layout must follow geometry, not a fixed Y side.
 for _,mirror in ipairs({-1,1}) do for _,angle in ipairs({0,45,90,135,246}) do
  local r=math.rad(angle);local c,s=math.cos(r),math.sin(r)
  local sub={laneLists={track.lane({{0,0,0},{40,0,0}},{"TRAM"},true,false)},station={terminals={}}}
  for i,side in ipairs({-1,1}) do
   sub.laneLists[i+1]=track.lane({{0,side*5,0},{20,side*5,0},{40,side*5,0}},{"PERSON"},false,false)
   sub.station.terminals[i]={passengers=true,vehicleNode={0,0},personEdges={{i,0},{i,1}},personNodes={{i,0},{i,1},{i,3}}}
  end
  local seen={}
  for _,lane in ipairs(sub.laneLists) do for _,node in ipairs(lane.nodes) do
   for k=1,2 do if not seen[node[k]] then
    seen[node[k]]=true
    local x,y=node[k][1]*mirror,node[k][2];node[k][1],node[k][2]=c*x-s*y,s*x+c*y
   end end
  end end
  local before={subconstructions={copy(sub)}};orient(sub);verify(before,{subconstructions={sub}})
 end end
 -- Run the existing independent v2 synthetic configurations through the same
 -- invariant checks (three levels, six terminals, all operations and rotations).
 waiting.orient=function(sub)
  local before=copy(sub);local result=orient(sub)
  verify({subconstructions={before}},{subconstructions={sub}})
  return result
 end
 local ok,err=pcall(function() assert(loadfile('tests/test_station_api_v2.lua'))()() end)
 waiting.orient=orient;assert(ok,err)
 assert(checked>1000)
 print('PASS: '..checked..' waiting edges face their track; exact undirected curves, boarding positions, routes and all other construction fields preserved; rotations, reflection, v1/v2 and legacy stations.')
end
