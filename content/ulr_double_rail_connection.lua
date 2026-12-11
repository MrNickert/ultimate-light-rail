-- Isolated network experiment: connect a native two-track pair to one STREET
-- base node at each end. Actual lane mapping/vehicle paths require TF3 validation.
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
return function(result,L)
 local transition,stub=30,10
 local left,right=-L/2-transition,L/2+transition
 for _,e in ipairs(result.edgeLists)do
  local y=e.edges[1][1][2]
  -- Different junction tangents keep the two branches distinguishable. At the
  -- station-side end, each curve meets the accepted straight pair tangentially.
  e.edges={
   {{left,0,0},{transition,1.5*y,0}},{{-L/2,y,0},{transition,0,0}},
   {{-L/2,y,0},{L,0,0}},{{L/2,y,0},{L,0,0}},
   {{L/2,y,0},{transition,0,0}},{{right,0,0},{transition,-1.5*y,0}},
  }
  e.snapNodes={};e.freeNodes={0,1,2,3,4,5}
 end
 local function port(a,b,snap)
  result.edgeLists[#result.edgeLists+1]={type="STREET",edgeType="NORMAL",
   params={type="mrnickert_ultimate_metro::/lightrail_fenced.street_template",tramTrackType="ELECTRIC"},
   edges={{{a,0,0},{stub,0,0}},{{b,0,0},{stub,0,0}}},
   snapNodes={snap},freeNodes={0,1},alignTerrain=true}
 end
 port(left-stub,left,0)
 port(right,right+stub,1)
 result.subconstructions[1].terrainAlignmentLists={
  {type="EQUAL",faces={G.rect(left-stub,right+stub,-6.3,6.3)},slopeLow=.3,slopeHigh=.6}}
end
