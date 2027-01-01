-- Use the native builder fixture's actual planner, before its lifecycle stubs.
-- A native two-lane Tram Track terminus owns ONE node at the centre.
-- Both Light Rail endpoints reference that ID but retain distinct positions.
return function(planner,shared,world,prototype,copy,equal)
 local octree=api.engine.util.octree
 local original=octree.findEntitiesInCircle
 local oldConfig=api.type.ComponentType.BASE_NODE_CONFIG
 api.type.ComponentType.BASE_NODE_CONFIG="config"
 local root="mrnickert_ultimate_metro::/"
 local native="::/infrastructure/street/tram/tram_new.street_template"
 local profile,tram,ownerFile
 local function selectProfile(name,file,qualified)
  local env=setmetatable({},{__index=_G})
  assert(loadfile("content/"..name..".street_template.lua","t",env))()
  tram=env.data()
  tram.roadType=api.type.enum.RoadType.STREET
  profile=qualified or file and native or root..name..".street_template"
  ownerFile=file
 end
 local getTemplate=api.res.streetTemplateRep.get
 api.res.streetTemplateRep.get=function(id)
  if id==profile then return tram end
  return getTemplate(id)
 end
 local oldConnector=api.engine.system.streetConnectorSystem
 local oldConstruction=api.type.ComponentType.CONSTRUCTION
 local oldExists=api.engine.entityExists
 api.type.ComponentType.CONSTRUCTION="construction"
 api.engine.entityExists=function(id)return world[id]~=nil end
 api.engine.system.streetConnectorSystem={getConstructionEntityForEdge=function(id)
  if (id==201 or id==202) and ownerFile then return 420 end
  return -1
 end}
 local function clear()for id in pairs(world)do world[id]=nil end end
 local function node(id,p)world[id]={node={position=p},segments={}}end
 local function add(id,c)
  world[id]={edge=c}
  for _,n in ipairs({c.node0,c.node1})do table.insert(world[n].segments,id)end
 end
 -- Include edge bounds as well as nodes in the native spatial query.
 octree.findEntitiesInCircle=function(p,r,kind)
  local found={}
  for id,w in pairs(world)do
   local obj=w[kind]
   if obj then
    local a,b=obj.position or obj.position0,obj.position or obj.position1
    local function delta(x,u,v)return math.max(math.min(u,v)-x,x-math.max(u,v),0)end
    if delta(p.x,a.x,b.x)^2+delta(p.y,a.y,b.y)^2<=r*r then found[#found+1]=id end
   end
  end
  table.sort(found)
  return found
 end
 local function edge(i,j,a,b,isTram)
  local c=copy(prototype)
  c.node0,c.node1=i,j
  c.position0,c.position1=a,b
  c.tangent0={x=b.x-a.x,y=b.y-a.y,z=b.z-a.z}
  c.tangent1=copy(c.tangent0)
  if isTram then
   c.roadType=api.type.enum.RoadType.STREET
   c.roadTemplate=profile
   c.roadStyle=tram.streetStyle
   c.laneConfigs=copy(tram.laneConfigs)
  end
  return c
 end
 local function scenario(direction,preview,kind,height)
  clear()
  if ownerFile then world[420]={construction={fileName=ownerFile}}end
  local function at(x,y)
   if kind=="rotated" then
    -- Normal to a measured 2.5 m offset, with millimetre precision.
    return{x=direction*(.988*x-.1548*y),y=direction*(.1548*x+.988*y),z=.877}
   end
   return{x=x*direction,y=y*direction,z=height or 1.25}
  end
  local side=kind=="wrong-side" and -2.5 or 2.5
  local join=height and -10 or -60
  node(10,at(join,side));node(11,at(0,side))
  local street=edge(10,11,at(join,side),at(0,side),true)
  if direction<0 then street=edge(11,10,at(0,side),at(join,side),true)end
  if kind=="foreign-v2" then street.roadTemplate="other_mod::/station_v2_double.street_template" end
  if kind=="foreign" then street.roadTemplate=native end
  if kind=="other-mod" then street.roadTemplate="other_mod::/lightrail_double.street_template" end
  if kind=="single" then street.roadTemplate=root.."station_power_single.street_template" end
  if kind=="bad-angle" then street.tangent0.y=4;street.tangent1.y=4 end
  if kind=="not-owned" then world[420].construction.fileName="other_mod::/configurable_light_rail_station.con" end
  if kind=="unknown-owner" then world[420].construction.fileName=root.."nonstation.con" end
  if kind=="stale-owner" then world[420]=nil end
  if kind=="one-lane" then street.laneConfigs[2]=nil end
  if kind=="within" or kind=="beyond" then
   world[11].node.position.z=height+(kind=="within" and .049 or .051)
   street["position"..(direction<0 and 0 or 1)].z=world[11].node.position.z
  end
  if kind=="elevation" then world[11].node.position.z=2 end
  if kind=="crossing" then
   world[10].node.position=at(0,-60)
   street=edge(10,11,at(0,-60),at(0,side),true)
  end
  if kind=="target" then
   node(10,at(-60,0));node(11,at(0,0))
   node(17,at(-60,5));node(18,at(0,5))
   add(201,edge(10,11,at(-60,0),at(0,0)))
   add(206,edge(17,18,at(-60,5),at(0,5)))
  else
   add(201,street)
  end
  if kind=="ambiguous" then
   node(14,at(-60,12));add(203,edge(14,11,at(-60,12),at(0,side),true))
  elseif kind=="occupied" then
   node(14,at(60,5));add(203,edge(11,14,at(0,5),at(60,5)))
  elseif kind=="separate-node" then
   node(14,at(-60,5));node(19,at(0,5))
   add(203,edge(14,19,at(-60,5),at(0,5)))
  end
  local target=kind=="both" or kind=="target" or kind=="rotated"
  if target then
   node(12,at(100,2.5));node(13,at(160,2.5))
   add(202,direction<0 and edge(13,12,at(160,2.5),at(100,2.5),true)
    or edge(12,13,at(100,2.5),at(160,2.5),true))
  elseif kind~="free" then
   node(12,at(100,0));node(13,at(100,5))
   node(15,at(160,0));node(16,at(160,5))
   add(204,edge(12,15,at(100,0),at(160,0)))
   add(205,edge(13,16,at(100,5),at(160,5)))
  end
  local id=preview and -101 or 101
  local c=edge(11,12,at(0,0),at(100,0))
  local raw={addedSegments={{entity=id,type=0,comp=c}},addedNodes={},removedNodes={},
   removedSegments={},nodeConfigsToAdd={},nodeConfigsToRemove={}}
  if kind=="free" then
   -- The drag can consist of multiple edges with temporary new node IDs.
   local mid,last=preview and -21 or 21,preview and -22 or 22
   raw.addedNodes={{entity=mid,comp={position=at(50,0)}},{entity=last,comp={position=at(100,0)}}}
   raw.addedSegments[1].comp=edge(11,mid,at(0,0),at(50,0))
   raw.addedSegments[2]={entity=id*2,type=0,comp=edge(mid,last,at(50,0),at(100,0))}
   if not preview then node(mid,at(50,0));node(last,at(100,0)) end
  end
  if not preview then for _,segment in ipairs(raw.addedSegments)do add(segment.entity,segment.comp)end end
  local opts=preview and {overlay=raw,reverse=false,nodeConfigs={}} or {step=5,reverse=false}
  if kind=="both" then
   local cfg={laneConnections={{segment0=201,lane0=1,segment1=id,lane1=0,withTram=true}}}
   if preview then
    raw.nodeConfigsToAdd={{entity=11,comp=cfg}}
    opts.nodeConfigs[11]=cfg
   else world[11].config=cfg end
  end
  local before,originalWorld=copy(raw),copy(world)
  local drawn=planner.collectDrawnSegments(raw,api.type.enum.RoadType.TRACK)
  local joins={}
  local function logger(text)
   if string.find(text,"  join node ",1,true) then joins[#joins+1]=text end
  end
  local proposal,stats=planner.makeProposal(drawn,{-5},height and logger or nil,false,opts)
  assert(#joins<=2)
  if preview then assert(#joins==0) end
  if height and not preview and kind=="continuation" then
   assert(#joins==1 and joins[1]:find("join node 11 port 201 "..root.."station_v2_double.street_template primary 101 mate=shared",1,true),tostring(joins[1]))
   assert(joins[1]:find("portT=",1,true) and joins[1]:find("railT=",1,true) and #joins[1]<400)
   local streetZ,railZ=joins[1]:match("profileZ=([%d%.]+)/([%d%.]+)$")
   assert(tonumber(streetZ)==0 and math.abs(tonumber(railZ)-.53)<1e-6,joins[1])
   assert(joins[1]:find(string.format("centreZ=%.3f portZ=%.3f railZ=%.3f lateral=2.500",height,height,height),1,true),joins[1])
  end
  equal(raw,before,"live primary");equal(world,originalWorld,"existing network")
  local label=profile.." "..kind.." "..(preview and "preview" or "applied").." direction="..direction
  if kind=="free" then
   local sp=proposal.streetProposal
   assert(#stats.problems==0 and #sp.edgesToAdd>0,label.." failed")
   local first,last=sp.edgesToAdd[1].comp,sp.edgesToAdd[#sp.edgesToAdd].comp
   assert(first.node0==11 and last.node1<0,label.." must reuse only the tram node")
   equal(first.position0,at(0,5),label.." start")
   equal(last.position1,at(100,5),label.." end")
   for i=2,#sp.edgesToAdd do
    assert(sp.edgesToAdd[i-1].comp.node1==sp.edgesToAdd[i].comp.node0,label.." disconnected parallel")
   end
  elseif target or kind=="continuation" or kind=="within" then
   assert(#stats.problems==0,label.." refused")
   local sp=proposal.streetProposal
   assert(#sp.edgesToAdd==1 and #sp.nodesToAdd==0,label.." created a detached mate")
   assert(#sp.edgesToRemove==0 and #sp.nodesToRemove==0,label.." removed existing geometry")
   assert(#sp.nodeConfigsToAdd==0 and #sp.nodeConfigsToRemove==0,label.." unexpected lane config")
   local function check(mate)
    assert(mate.node0==(kind=="target" and 18 or 11) and mate.node1==(target and 12 or 13),label.." node IDs")
    for _,i in ipairs({0,1})do
     local p=mate["position"..i]
     local q=at(100*i,5)
     assert(math.abs(p.x-q.x)<1e-5 and math.abs(p.y-q.y)<1e-5 and math.abs(p.z-q.z)<1e-5,label.." lost lane offset")
    end
    equal(mate.laneConfigs,c.laneConfigs,label.." lanes")
   end
   check(sp.edgesToAdd[1].comp)
   if preview then
    local joined=planner.joinWithBuilder(raw,proposal,shared.RAIL).streetProposal
    assert(#joined.edgesToAdd==2 and #joined.nodesToAdd==0,label.." joined graph")
    equal(joined.nodeConfigsToAdd,raw.nodeConfigsToAdd,label.." primary config")
    check(joined.edgesToAdd[2].comp)
   end
  else
   for _,e in ipairs(proposal.streetProposal.edgesToAdd)do
    if e.comp.roadTemplate==shared.RAIL then
     assert(e.comp.node0~=11 and e.comp.node1~=11,label.." reused an ineligible tram node")
    end
   end
  end
 end
 for _,direction in ipairs({1,-1})do
  for _,preview in ipairs({true,false})do
   for _,name in ipairs({"lightrail_fenced","lightrail_double","lightrail_station_approach",
    "station_power_through","station_power_through_fenced","station_power_terminus","station_power_terminus_fenced"})do
    selectProfile(name)
    for _,kind in ipairs({"both","continuation","target","rotated","free","wrong-side","foreign","crossing",
     "ambiguous","occupied","one-lane","elevation","separate-node","other-mod","single","bad-angle"})do
     scenario(direction,preview,kind)
    end
   end
   -- Exercise a v2 creator's ten-metre approach. The native profile used
   -- by old saves remains protected unless a known Core owner is present.
   local external="mrnickert_metropolitan_exchange::/mx_station.con"
   selectProfile("station_v2_double",external,root.."station_v2_double.street_template")
   for _,height in ipairs({-72,-54,-36,-18,0,12}) do
    for _,kind in ipairs({"continuation","free","both","foreign-v2","occupied","one-lane",
                          "within","beyond","bad-angle","ambiguous","wrong-side","crossing"}) do
     scenario(direction,preview,kind,height)
    end
   end
   selectProfile("station_v2_double",external)
   scenario(direction,preview,"foreign",12)
   selectProfile("station_v2_double")
   scenario(direction,preview,"foreign",12)
   -- The through port without a fence uses the native two-lane tram profile.
   -- The same profile on a loose road or a foreign station must not opt in.
   for _,suffix in ipairs({".con",".con.lua"})do
    selectProfile("lightrail_fenced",root.."configurable_light_rail_station"..suffix)
    for _,kind in ipairs({"both","target","continuation","occupied","not-owned","unknown-owner","stale-owner"})do
     scenario(direction,preview,kind)
    end
   end
  end
 end
 clear()
 octree.findEntitiesInCircle=original
 api.type.ComponentType.BASE_NODE_CONFIG=oldConfig
 api.type.ComponentType.CONSTRUCTION=oldConstruction
 api.engine.system.streetConnectorSystem=oldConnector
 api.engine.entityExists=oldExists
 api.res.streetTemplateRep.get=getTemplate
 print("PASS: shared Tram Track and station endpoints, both directions, overlay and world, ownership and exclusions")
end
