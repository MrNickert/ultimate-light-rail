-- Native metro entrance at its authored scale; only its placement is changed.
local entrance=require "mrnickert_ultimate_metro::/underground_entrance_util.lua"
local geometry=require "mrnickert_ultimate_metro::/underground_geometry.lua"
local M={}
function M.build(ctx,depth)
 local c=ctx.L/2
 -- Native street frontage is local Y=8, with landscaping up to Y=24.
 -- Keep that footprint outside the station's outermost rail/platform edge.
 local y=ctx.plan.minY-24.5
 local native=entrance(ctx.params,{entranceOnly=true,streetAligned=true})
 native.station={catchmentAreas={}}
 geometry.transformLevel({subconstructions={native},edgeLists={},snapPoint={
  transf={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}}},
  {1,0,0,0,0,1,0,0,0,0,1,0,c,y,0,1})
 native.station=nil
 for _,field in ipairs({"models","laneLists","colliders","groundFaces"})do
  ctx.sub[field]=ctx.sub[field]or{}
  for _,value in ipairs(native[field]or{})do ctx.sub[field][#ctx.sub[field]+1]=value end
 end
 local common={c,y+12.5,depth}
 for _,side in ipairs({-1,1})do
  -- The native bottom exits are at X=+/-8.5, Z=-12. Rise outside the
  -- entrance's central staircase, then join the existing underpass depth.
  geometry.addStairs(ctx.sub,{{c+side*8.5,y,-12},{c+side*8.5,y+2,-12},
   {c+side*8.5,y+10.5,depth},{c+side*8.5,y+12.5,depth},common})
 end
 local join={c,ctx.plan.minY-3,depth}
 -- Shared corridor is emitted once, not once per entrance branch.
 geometry.addStairs(ctx.sub,{common,join})
 ctx.metroAccess={alignments=native.terrainAlignmentLists or{},origin={c,y,0}}
 ctx.snapMinY=y+9 -- station_placement_snap subtracts 1m: native frontage Y=8
 local public=native.laneLists[1].nodes[1][1]
 ctx.entry={public[1],public[2],public[3]}
 return join
end
return M
