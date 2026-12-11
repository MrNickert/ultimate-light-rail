-- Deliberately a straight, level placement test, not the eventual free-drawing tool.
-- Both TRACK edges are returned together; no post-build event or second command.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local connect=require "mrnickert_ultimate_metro::/ulr_double_rail_connection.lua"
local valid={[40]=true,[80]=true,[120]=true,[160]=true,[240]=true}
local traced={}
return function(params)
 local L=tonumber((params or {}).ulrDoubleLength)or 80
 if not valid[L]then L=80 end
 local sub={models={},terrainAlignmentLists={}}
 local result={edgeLists={},subconstructions={sub},cost=0,maintenanceCost=0}
 for _,y in ipairs({-3,3})do
  -- Exactly one rail lane comes from the shared native TRACK profile.
  result.edgeLists[#result.edgeLists+1]={type="TRACK",edgeType="NORMAL",
   params={type="mrnickert_ultimate_metro::/ulr_double_rail_test.street_template"},
   edges={{{-L/2,y,0},{L,0,0}},{{L/2,y,0},{L,0,0}}},
   snapNodes={0,1},freeNodes={0,1},alignTerrain=true}
 end
 -- Explicit outside decoration in this POC avoids relying on the unproven
 -- automatic parallel-strip grouping. Hidden rail profile has no auto fences/poles.
 local ctx={sub=sub}
 for _,y in ipairs({-6.15,6.15})do G.fence(ctx,-L/2,L/2,y,0)end
 local function add(id,t)G.add(ctx,id,t)end
 local intervals=math.max(1,math.ceil(L/24))
 for i=0,intervals do
  local x=-L/2+L*i/intervals
  -- Accepted unscaled native crossbar: feet on the outer 3m shoulders,
  -- arms point inward and meet their own contact wire at Z=5.20m.
  add("::/assets/streets/tram_pole_crossbar.mdl",G.matrix(x,-6,0))
  add("::/assets/streets/tram_pole_crossbar.mdl",{-1,0,0,0,0,-1,0,0,0,0,1,0,x,6,0,1})
  -- Reuse the same thin native transverse support as the ULR station builder.
  -- This is purely visual: native TRACK profiles generate the two live contact wires.
  local thin=.03
  add("::/infrastructure/track/shared/single_rail.mdl",
   {0,12/4,0,0,-thin,0,0,0,0,0,thin,0,x,0,5.2-.53*thin,1})
 end
 sub.terrainAlignmentLists={{type="EQUAL",faces={G.rect(-L/2,L/2,-6.3,6.3)},slopeLow=.3,slopeHigh=.6}}
 local shared=tonumber((params or {}).ulrDoubleConnection)==2
 if shared then connect(result,L)end
 local key=L..(shared and "/STREET"or "/TRACK")
 if not traced[key]then
  local message="[ULR DOUBLE POC] length="..L.."m; connections="..(shared and "STREET: 1 shared port per end, 2 TRACK branches per junction"or "TRACK: 2 ports per end").."; wires 5.20m; one construction result"
  if type(debugPrint)=="function"then debugPrint(message)
  elseif log and log.message then log.message(message)end
  traced[key]=true
 end
 return result
end
