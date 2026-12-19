-- Independent of Core's planner. Infer the outside edges from the selected
-- profile, then traverse the generated pedestrian graph from EACH street.
local function key(p)
 return ('%.6f:%.6f:%.6f'):format(p[1]+0,p[2]+0,p[3]+0)
end
return function(sub,n,island,L,elevated,head,alt,classic,compact)
 island=n>1 and island
 local half=0
 for i=2,n do half=half+(((i%2==0)==island) and 4 or 2.5) end
 local left=not island
 local right=(n%2==0)~=island
 local lo=-half-(left and 6.5 or 1.5)
 local hi=half+(right and 6.5 or 1.5)
 local c=L/2
 local expected,gates={},{}
 local function expect(x,y,z,gate)
  local p={x,y,z}
  expected[key(p)]=p
  if gate then gates[#gates+1]=p end
 end
 if elevated then
  expect(alt and c-10.5 or c,lo-(alt and 3.5 or 5),.15)
  expect(c-8,classic and 9 or hi+1,.15)
 else
  if head then expect(L+5,0,.25)
  elseif island then
   if alt then expect(c,lo-2,.25,true) else expect(compact and c or c+3,lo-15.5,0) end
  end
  local margin=classic and not head and not alt and L>40 and 4 or 1.5
  for _,x in ipairs({margin,c,L-margin}) do
   if left then expect(x,lo-2,.25,true) end
   if right then expect(x,hi+2,.25,true) end
  end
 end
 local graph,starts={},{}
 for _,lane in ipairs(sub.laneLists) do
  if lane.transportModes[1]=='PERSON' then
   for i=1,#lane.nodes,2 do
    local a,b=key(lane.nodes[i][1]),key(lane.nodes[i+1][1])
    graph[a]=graph[a] or {};graph[b]=graph[b] or {}
    assert(a~=b and not graph[a][b] and not graph[b][a],'duplicate or collapsed pedestrian curve '..a..' '..b)
    graph[a][b]=true
    if not lane.forwardOnly then graph[b][a]=true end
   end
   if lane.linkable then
    local a,b=key(lane.nodes[1][1]),key(lane.nodes[#lane.nodes][1])
    local start=expected[a] and a or b
    assert(expected[start],'unexpected public lane '..a..' '..b)
    if not elevated and expected[start][3]==.25 and expected[start][2]~=0 then
     local first,last=lane.nodes[1][1],lane.nodes[#lane.nodes][1]
     for _,node in ipairs(lane.nodes) do assert(node[1][1]==first[1] and node[1][3]==.25,'perpendicular public join') end
     if not (classic and not head) then
      assert(#lane.nodes==2 and start==b and math.abs(last[2]-first[2])<=2,'public segment must end at the street')
     end
    end
    starts[start]=expected[start];expected[start]=nil
   end
  end
 end
 assert(not next(expected),'missing public entry '..tostring(next(expected)))
 local count=0
 for start,p in pairs(starts) do
  count=count+1
  local seen,queue={[start]=true},{start}
  while #queue>0 do
   for point in pairs(graph[table.remove(queue)]) do
    if not seen[point] then seen[point]=true;queue[#queue+1]=point end
   end
  end
  for point in pairs(graph) do assert(seen[point],start..' cannot reach '..point) end
  for _,t in ipairs(sub.station.terminals) do
   -- Cargo terminals reuse personNodes for storage positions on CARGO lanes.
   for _,ref in ipairs(t.cargo and {} or t.personNodes) do
    assert(seen[key(sub.laneLists[ref[1]+1].nodes[ref[2]+1][1])],'unreachable terminal from '..start)
   end
  end
  if not (classic and not elevated and not head) then
   local found=0
   for _,area in ipairs(sub.station.catchmentAreas) do
    if area.position[1]==p[1] and area.position[2]==p[2] and area.radius==(elevated and 200 or 160) then found=found+1 end
   end
   assert(found==1,'missing or duplicate catchment at '..start)
  end
 end
 if not (classic and not elevated and not head) then assert(#sub.station.catchmentAreas==count) end
 for _,m in ipairs(sub.models) do
  if m.id=='mrnickert_ultimate_metro::/lightrail_fence.mdl' then
   local t=m.transf
   for _,p in ipairs(gates) do
    if math.abs(t[14]-(p[2]<0 and lo or hi))<1e-6 then
     assert(math.abs(t[13]-p[1])>=1.5+.8*math.abs(t[1])-1e-6,'fence obstructs '..key(p))
    end
   end
  end
 end
end
