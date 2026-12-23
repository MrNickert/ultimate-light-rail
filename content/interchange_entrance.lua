-- Built-in Underground Interchange only. Neither station API opts into these
-- street models. Coordinates below are metres in the fixed street frame.
local laneutil=require "::/scripts/construction/laneutil.lua"
local geometry=require "mrnickert_ultimate_metro::/underground_geometry.lua"
local green=require "mrnickert_ultimate_metro::/entrance_green.lua"
local entrance={}

local function matrix(x,y,z,s)
 s=s or 1
 return {s,0,0,0,0,s,0,0,0,0,s,0,x,y,z,1}
end

local function site(sub,design)
 local h=design.half
 local y=8+h
 sub.models[#sub.models+1]={id=design.model,transf=matrix(0,y,0)}
 for _,plant in ipairs(green[design.key]) do
  sub.models[#sub.models+1]={id=plant.id,transf=matrix(plant.x,y+plant.y,plant.z,plant.scale)}
 end
 -- Underground openings use the model's PARALLEL/DISCARD volumes, as on
 -- TF3's underground_station_surface. hole.gtex only paints sand. Pave
 -- the whole footprint for grass suppression, including the street border.
 local function pad(front,z)
  return {{-h,front,z},{h,front,z},{h,y+h,z},{-h,y+h,z}}
 end
 -- Use TF3's platform edge treatment with the town asphalt variant. The
 -- feathered outer stroke suppresses grass roots just outside the tile edge.
 sub.groundFaces={{face=pad(8,0),modes={
  {type="FILL",key="::/stations/shared/industry_floor_high_priority.gtex"},
  {type="STROKE_OUTER",key="::/infrastructure/street/shared/town_street_border.gtex"},
 }}}
 -- Follow the native one-metre setback for grade and collision. The mesh
 -- provides the straight curb at Y=8; keep the soil below the tile seams.
 sub.terrainAlignmentLists={{type="EQUAL",faces={pad(9,-.08)},slopeLow=.3,slopeHigh=.6}}
 -- As on the native entrance, leave the first metre clear of the street.
 sub.colliders=sub.colliders or {}
 sub.colliders[#sub.colliders+1]={type="BOX",params={halfExtents={h,h-.5,8}},
  transf=matrix(0,y+.5,1)}
end

-- Stair artwork is already part of each building. Only add the walking
-- centreline there, then use Core's physical stair modules below the building.
local function walk(sub,points,linkable)
 local curves={}
 for i=1,#points-1 do curves[i]={points[i],points[i+1]} end
 sub.laneLists[#sub.laneLists+1]=laneutil.createLane(curves,{"PERSON"},2,2,linkable or false)
 if linkable then
  -- Follow Station API v2: one catchment at each outside pedestrian node.
  local areas=sub.station.catchmentAreas
  areas[#areas+1]={position=points[1],radius=200}
 end
end

local function compact(sub)
 walk(sub,{{0,9,0},{0,10,0}},true)
 walk(sub,{{0,10,0},{0,11,0},{0,20,-3.75},{0,21,-3.75}})
 geometry.addStairs(sub,{{0,21,-3.75},{0,22.5,-3.75},{4,22.5,-3.75},
  {4,14,-3.75},{0,14,-3.75}})
end

local function plaza(sub)
 for _,x in ipairs({-10.5,10.5}) do
  walk(sub,{{x,9,0},{x,10,0}},true)
  walk(sub,{{x,39,0},{x,38,0}},true)
 end
 -- Both through paths meet the crosswalk between the stair enclosures.
 -- End a lane at every junction, including the two yellow stair turns.
 walk(sub,{{-10.5,10,0},{-10.5,17,0}})
 walk(sub,{{-10.5,17,0},{-10.5,23.5,0}})
 walk(sub,{{-10.5,23.5,0},{-10.5,38,0}})
 walk(sub,{{10.5,38,0},{10.5,30,0}})
 walk(sub,{{10.5,30,0},{10.5,23.5,0}})
 walk(sub,{{10.5,23.5,0},{10.5,10,0}})
 walk(sub,{{-10.5,23.5,0},{10.5,23.5,0}})
 walk(sub,{{-10.5,17,0},{-5,17,0},{4,17,-3.75},{5,17,-3.75}})
 walk(sub,{{10.5,30,0},{5,30,0},{-4,30,-3.75},{-5,30,-3.75}})
 geometry.addStairs(sub,{{5,17,-3.75},{7,17,-3.75},{7,14,-3.75},{0,14,-3.75}})
 geometry.addStairs(sub,{{-5,30,-3.75},{-7,30,-3.75},{-7,14,-3.75},{0,14,-3.75}})
end

local function hall(sub)
 -- Rotate the south flight by exact quarter turns about (0,32).
 -- The same rotation applies to the two mirrored branches on the mezzanine.
 local z=-2.85
 local function rotated(turns,points,linkable)
  for _,p in ipairs(points) do
   for i=1,turns do p[1],p[2]=-p[2],p[1] end
   p[2]=p[2]+32
  end
  walk(sub,points,linkable)
 end
 for i=0,3 do
  -- Both outside arms of each corner meet at the yellow junction. Only
  -- the one-metre lead-ins are linkable; no additional road snap is needed.
  rotated(i,{{13.5,-23,0},{13.5,-22,0}},true)
  rotated(i,{{23,-13.5,0},{22,-13.5,0}},true)
  rotated(i,{{13.5,-22,0},{13.5,-13.5,0}})
  rotated(i,{{22,-13.5,0},{13.5,-13.5,0}})
  -- Branch to the stairs where the diagonal crosses the yellow strip.
  rotated(i,{{13.5,-13.5,0},{12,-12,0}})
  rotated(i,{{12,-12,0},{8.5,-8.5,0}})
  rotated(i,{{8.5,-8.5,0},{-8.5,-8.5,0}})
  rotated(i,{{12,-12,0},{4,-12,0},{-3,-12,z},{-4,-12,z}})
 end
 for i=0,2,2 do
  rotated(i,{{-4,-12,z},{-8,-12,z},{-8,-7,z},{-7,-7,z}})
  rotated(i,{{-12,4,z},{-12,8,z},{-7,8,z},{-7,-7,z}})
  rotated(i,{{-7,-7,z},{-3,-7,z},{-3,-4,z},{-3,3,-5.7},{-3,4,-5.7}})
 end
 geometry.addStairs(sub,{{-3,36,-5.7},{-3,38,-5.7},{-7,38,-5.7},{-7,14,-5.7},{0,14,-5.7}})
 geometry.addStairs(sub,{{3,28,-5.7},{3,26,-5.7},{7,26,-5.7},{7,14,-5.7},{0,14,-5.7}})
end

local designs={
 {key="compact",half=8,depth=-3.75,paths=compact,model="mrnickert_ultimate_metro::/entrance_compact.mdl"},
 {key="plaza",half=16,depth=-3.75,paths=plaza,model="mrnickert_ultimate_metro::/entrance_plaza.mdl"},
 {key="hall",half=24,depth=-5.7,paths=hall,model="mrnickert_ultimate_metro::/entrance_hall.mdl"},
}

function entrance.add(result,choice)
 local design=designs[choice]
 if not design then return false end
 local sub=result.subconstructions[1]
 site(sub,design)
 sub.station.catchmentAreas={}
 design.paths(sub)
 -- Share the native entrance's final landing and both joints on the first
 -- concourse ring, independently of platform rotation, length or layer count.
 geometry.addStairs(sub,{{0,14,design.depth},{0,1.5,-9},{0,0,-9}})
 for side=-1,1,2 do
  geometry.addStairs(sub,{{0,0,-9},{side*1.5,0,-9},{side*6.7,0,-12},{side*8.5,0,-12}})
 end
 result.snapPoint.transf=matrix(0,8,0)
 return true
end

return entrance
