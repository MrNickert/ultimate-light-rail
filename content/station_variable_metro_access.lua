-- Both entrances share the same 16 m plot, street line and two bottom exits.
local entrance=require "mrnickert_ultimate_metro::/underground_entrance_util.lua"
local geometry=require "mrnickert_ultimate_metro::/underground_geometry.lua"
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local M={}
local function streetEntrance(ctx,c,y)
 local sub={models={},laneLists={},station={}}
 local result={subconstructions={sub},edgeLists={},snapPoint={transf=G.matrix(0,0,0)}}
 local boxes
 if ctx.spec.compactEntrance then
  require("mrnickert_ultimate_metro::/interchange_entrance.lua").add(result,1)
  -- The level transform handles point clouds only. Compact has a BOX,
  -- positioned by matrix instead. Translate it once in the street frame.
  boxes=sub.colliders
  sub.colliders=nil
  for _,box in ipairs(boxes)do
   box.transf[13]=box.transf[13]+c
   box.transf[14]=box.transf[14]+y
  end
  -- The station's grade starts at minY-2.5. Leave 0.5 m for the 8 cm
  -- transition from the recessed Compact bed. Keep the full grass mask.
  for _,p in ipairs(sub.terrainAlignmentLists[1].faces[1])do
   p[2]=math.min(p[2],ctx.plan.minY-3-y)
  end
 else
  sub=entrance(ctx.params,{entranceOnly=true,streetAligned=true})
  sub.station={catchmentAreas={}}
  result.subconstructions[1]=sub
 end
 geometry.transformLevel(result,G.matrix(c,y,0))
 if boxes then sub.colliders=boxes end
 -- The station access builder registers the transformed public node once.
 sub.station=nil
 return sub
end
function M.build(ctx,depth)
 local c=ctx.L/2
 -- Native street frontage is local Y=8, with landscaping up to Y=24.
 -- Keep that footprint outside the station's outermost rail/platform edge.
 local y=ctx.plan.minY-24.5
 local native=streetEntrance(ctx,c,y)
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
