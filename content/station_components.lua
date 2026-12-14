-- Optional presentation only. Fixed routes, stairs, structure and safety stay core-owned.
local M={}
local standardKit=require "mrnickert_ultimate_metro::/station_standard_kit.lua"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local PREFIX="mrnickert_ultimate_metro::/"
local keys={platform=true,shelter=true,canopy=true,trees=true,planters=true,benches=true,bins=true,lights=true}
local ids={
 shelter={"::/stations/street/small_stops/small_new.mdl"},
 trees={"::/assets/vegetation/trees/apple_01/apple_01.mdl","::/assets/streets/tree_bed_new.mdl"},
 planters={"::/assets/buildings/res/flower_pots/raised_bed_c.mdl","::/assets/vegetation/trees/azalea_01/azalea_01.mdl"},
 benches={"::/assets/buildings/res/grd_frn/bench_c_metal.mdl",PREFIX.."elevated_entrance.mdl"},
 bins={"::/assets/buildings/com/misc/trashcan_c_01.mdl"},
 lights={"::/assets/buildings/res/garden_lamp/garden_lamp_c_stand.mdl"},
}
local function fail(ok,message) if not ok then error("Ultimate Light Rail API v1: "..message,3) end end
local function modelId(value)
 if type(value)~="string" or not value:match("^[a-z0-9_-]*::/[a-z0-9_./-]+%.mdl$") then return false end
 for part in value:gmatch("[^/]+") do if part==".." then return false end end
 return true
end
function M.validate(components,spec)
 fail(type(components)=="table","design components must be a table")
 for key,value in pairs(components) do
  fail(keys[key],"unknown component "..tostring(key))
  fail(value==false or value=="default" or type(value)=="table","component "..key.." must be default, false or a model table")
  fail(key~="platform" or value~=false,"the platform is required")
  fail(spec.placement~="underground" or value=="default","custom components are not supported in the fixed underground hall")
  if type(value)=="table" then
   local modular=key=="platform" or key=="canopy"
   for field in pairs(value) do
    fail(field=="model" or (key=="benches" and field=="entranceModel")
     or (modular and (field=="moduleLength" or field=="scaleLength"))
     or (key=="platform" and (field=="scaleWidth" or field=="stairStripModel" or field=="terminusHeadModel")),
     "unknown field "..tostring(field).." in component "..key)
   end
   fail(modelId(value.model),"component "..key.." needs a qualified .mdl model")
   if value.entranceModel~=nil then fail(modelId(value.entranceModel),"entranceModel needs a qualified .mdl model") end
   if modular then
    fail(value.moduleLength==20,"component "..key.." must declare moduleLength=20")
    fail(value.scaleLength==nil or type(value.scaleLength)=="boolean","scaleLength must be a boolean")
   end
   fail(value.scaleWidth==nil or type(value.scaleWidth)=="boolean","scaleWidth must be a boolean")
   if value.stairStripModel~=nil then
    fail(spec.placement=="elevated" and modelId(value.stairStripModel),"stairStripModel needs an elevated design and a qualified .mdl model")
   end
   if value.terminusHeadModel~=nil then
    fail(modelId(value.terminusHeadModel),"terminusHeadModel needs a qualified .mdl model")
   end
  end
 end
end
-- Validate the two interchangeable kits independently. A custom side module
-- may have a back wall, so sharing it across an island is an explicit opt-in.
-- One design is selected before the player chooses its height. Elevated-only
-- strip overrides are accepted here and placed only on their matching deck.
function M.variableKit(values,spec)
 fail(type(values)=="table","design components must be a table")
 local variants={islandPlatform="platform",islandCanopy="canopy",islandShelter="shelter"}
 local side,island={},{}
 for key,value in pairs(values) do
  local role=variants[key]
  if role then island[role]=value else side[key]=value end
 end
 M.validate(side,{placement="elevated"})
 M.validate(island,{placement="elevated"})
 for _,role in pairs(variants) do
  if island[role]==nil and side[role]==false then island[role]=false end
 end
 local function resolve(kit)
  for _,role in pairs(variants) do
   if kit[role]=="default" then kit[role]=nil end
  end
  if spec.placement=="elevated" and kit.canopy==nil then kit.canopy="default" end
 end
 resolve(side);resolve(island)
 return {side=side,island=island}
end
local function copy(t)local r={};for k,v in pairs(t) do r[k]=v end;return r end
local function transform(x,y,z,angle)
 local c,s=math.cos(angle or 0),math.sin(angle or 0)
 return {c,s,0,0,-s,c,0,0,0,0,1,0,x,y,z,1}
end
local EPSILON=1e-8
local PLATFORM=PREFIX.."surface_platform.mdl"
local ROOF=PREFIX.."elevated_platform_roof.mdl"

local function fitLength(models,id,x,y,z,length,width)
 -- Keep full modules where possible. Split the last two evenly if the
 -- remainder would otherwise be shorter than half a module.
 while length>EPSILON do
  local span=math.min(length,20)
  if length>20+EPSILON and length<30-EPSILON then span=length/2 end
  local t=transform(x,y,z)
  t[1]=span/20
  if width then t[6]=width/5 end
  models[#models+1]={id=id,transf=t}
  x=x+span
  length=length-span
 end
end

local function fitHead(models,id,x,z,length,width,minY)
 models[#models+1]={id=id,
  transf={0,width/20,0,0,-length/5,0,0,0,0,0,1,0,x+length/2,minY or -width/2,z,1}}
end

-- Return the unfilled start of the strip so that Core retains its native
-- infill when a 20m module cannot be resized to fit a particular opening.
function M.variableFloor(models,platform,x0,x1,y0,y1,z)
 if type(platform)~="table" then return x0 end
 local width=y1-y0
 local y=(y0+y1)/2
 if width<5-EPSILON then
  if platform.stairStripModel and math.abs(width-1.3)<EPSILON and math.abs(x1-x0-18)<EPSILON then
   models[#models+1]={id=platform.stairStripModel,transf=transform(x0,y,z)}
   return x1
  end
  if not platform.scaleWidth then return x0 end
 end
 local finish=platform.scaleLength and x1 or x0+20*math.floor((x1-x0+EPSILON)/20)
 fitLength(models,platform.model,x0,y,z,finish-x0,width)
 return finish
end
function M.variableHead(models,platform,x,minY,maxY)
 if type(platform)~="table" then return false end
 local width=maxY-minY
 if platform.terminusHeadModel and math.abs(width-18)<EPSILON then
  models[#models+1]={id=platform.terminusHeadModel,transf=transform(x,(minY+maxY)/2,0)}
 elseif platform.scaleLength then
  -- Keep each rotated module at or below its declared 20m length even
  -- across the widest multi-track station heads.
  local count=math.ceil(width/20)
  local span=width/count
  for i=0,count-1 do fitHead(models,platform.model,x,0,5,span,minY+i*span) end
 else return false end
 return true
end

local function fitUnderpass(models,model,platform)
 local t=model.transf
 local x,y,z=t[13],t[14],0 -- Surface modules use the local track plane.
 models[#models+1]={id=PREFIX.."surface_underpass_stairs.mdl",transf=t}
 -- The terrain cutout is wider than the two visible stair mouths.
 local firstStart,firstEnd,secondStart,secondEnd=13.75,17,23,26.25
 fitLength(models,platform,x,y,z,firstStart)
 fitLength(models,platform,x+firstEnd,y,z,secondStart-firstEnd)
 fitLength(models,platform,x+secondEnd,y,z,40-secondEnd)
 for _,side in ipairs({-1,1}) do
  local stripY=y+side*1.75
  fitLength(models,platform,x+firstStart,stripY,z,firstEnd-firstStart,1.5)
  fitLength(models,platform,x+secondStart,stripY,z,secondEnd-secondStart,1.5)
 end
end
function M.variableUnderpass(models,platform,t)
 if type(platform)~="table" or not platform.scaleLength or not platform.scaleWidth then return false end
 fitUnderpass(models,{transf=t},platform.model)
 return true
end

local function fitPlatformRun(models,source,index,platform,L)
 local t=source[index].transf
 local x,y,z=t[13],t[14],t[15]
 local finish=x+40*t[1]
 -- Rejoin consecutive native 40m chunks within the same band. Keep the
 -- approach boundaries so the boarding area retains its original origin.
 while math.abs(finish)>EPSILON and math.abs(finish-L)>EPSILON do
  local nextModel=source[index+1]
  if not nextModel or nextModel.id~=PLATFORM then break end
  local nextTransform=nextModel.transf
  if nextTransform[6]~=1 or nextTransform[14]~=y or nextTransform[15]~=z
   or math.abs(nextTransform[13]-finish)>EPSILON then break end
  index=index+1
  finish=finish+40*nextTransform[1]
 end
 fitLength(models,platform.model,x,y,z,finish-x)
 return index
end

function M.apply(result,spec,components)
 if spec.placement=="underground" then return result end
 -- Resolve defaults to the same explicit kit used by our bundled stations.
 -- Preserve false: it means absent, not fallback.
 local defaults=standardKit(spec.placement).components
 local resolved={}
 for key in pairs(keys) do
  local value=components[key]
  if value==nil or value=="default" then value=defaults[key] end
  resolved[key]=value
 end
 components=resolved
 local elevated=spec.placement=="elevated"
 local L,centre=spec.platformLength,spec.platformLength/2
 local floor=elevated and 12.25 or 0.25
 local platform,canopy=components.platform,components.canopy
 local fitWidth=type(platform)=="table" and platform.scaleLength and platform.scaleWidth
 local function add(models,id,x,y,z,angle)
  models[#models+1]={id=id,transf=transform(x,y,z,angle)}
 end
 for _,sub in ipairs(result.subconstructions) do
  local models={}
  local hasHeadTiles=false
  local source=sub.models or {}
  local index=1
  while index<=#source do
   local m=source[index]
   local keep=true;local replacement
   for key,list in pairs(ids) do
    for i,id in ipairs(list) do if m.id==id then
     if components[key]==false then keep=false
     elseif type(components[key])=="table" and (i==1 or key=="benches") then
      replacement=(key=="benches" and i==2 and components[key].entranceModel) or components[key].model
     end
    end end
   end
   if m.id==ROOF or m.id=="::/assets/stations/rail/era_c_perron_pillar.mdl" or m.id=="::/assets/stations/rail/era_c_perron_holder.mdl" then
    if components.canopy==false then keep=false
    elseif type(canopy)=="table" and m.id==ROOF then
     keep=m.transf[13]<0 or m.transf[13]>=L
     if keep and canopy.scaleLength then
      local t=m.transf
      fitLength(models,canopy.model,t[13],t[14],floor,40*t[1])
      keep=false
     end
    end
   end
   if keep and type(platform)=="table" and m.id==PREFIX.."surface_head_tile.mdl" then
    hasHeadTiles=true
    keep=false
   end
   if fitWidth and m.id==PREFIX.."surface_underpass.mdl" then
    fitUnderpass(models,m,platform.model)
    keep=false
   end
   if keep and type(platform)=="table" and m.id==PLATFORM then
    -- Native perron_5 floor vertices are at z=1.1, verified from the installed
    -- mesh. All core infills in a custom kit must meet the fixed 0.25m floor.
    local t=copy(m.transf);t[11]=0.25/1.1;m={id=m.id,transf=t}
    local span=40*t[1]
    if elevated and t[14]==0 then
     if platform.terminusHeadModel then
      add(models,platform.terminusHeadModel,t[13],0,t[15])
      keep=false
     elseif fitWidth then
      fitHead(models,platform.model,t[13],t[15],span,5*t[6])
      keep=false
     end
    elseif elevated and t[6]<1 then
     if platform.stairStripModel then
      add(models,platform.stairStripModel,t[13],t[14],t[15])
      keep=false
     elseif fitWidth then
      fitLength(models,platform.model,t[13],t[14],t[15],span,5*t[6])
      keep=false
     end
    elseif t[6]==1 and platform.scaleLength then
     index=fitPlatformRun(models,source,index,platform,L)
     keep=false
    elseif math.abs(t[6]-1)<EPSILON and t[13]>=0 and t[13]+span<=L+EPSILON then
     local count=math.floor((span+1e-8)/20)
     if count>0 then
      keep=false
      for i=0,count-1 do
       local module=copy(t);module[1]=1;module[11]=1;module[13]=t[13]+20*i
       models[#models+1]={id=platform.model,transf=module}
      end
      local tail=span-count*20
      if tail>1e-8 then
       t[1]=tail/40;t[13]=t[13]+20*count
       models[#models+1]={id=m.id,transf=t}
      end
     end
    end
   end
   if keep then
    if replacement then m={id=replacement,transf=copy(m.transf)} end
    models[#models+1]=m
   end
   index=index+1
  end
  if hasHeadTiles then
   if platform.terminusHeadModel then
    add(models,platform.terminusHeadModel,L,0,0)
   elseif platform.scaleLength then
    fitHead(models,platform.model,L,0,5,18)
   else
    models[#models+1]={id=PLATFORM,
     transf={0,18/40,0,0,-1,0,0,0,0,0,0.25/1.1,0,L+2.5,-9,0,1}}
   end
  end
  -- Optional elevated shelters use fixed safe positions clear of the stairs.
  if elevated and type(components.shelter)=="table" then
   for _,side in ipairs({-1,1}) do
    add(models,components.shelter.model,L==40 and 4 or 10,side*7.9,floor,side<0 and math.pi or 0)
   end
  end
  if type(canopy)=="table" then
   for _,side in ipairs({-1,1}) do
    for x=0,L-20,20 do add(models,canopy.model,x,side*6.5,floor) end
   end
   if not elevated then
    -- Native reference roof has no feet. The core owns supports and avoids the
    -- fixed +/-10m stair opening in a through station.
    local rows={2,L-2}
    for x=22,L-2,20 do rows[#rows+1]=x end
    local placed={}
    for _,x in ipairs(rows) do
     if not placed[x] and (spec.stationType~="through" or math.abs(x-centre)>=11) then
      placed[x]=true
      for _,side in ipairs({-1,1}) do
       local t=transform(x,side*6.5,floor);t[11]=3.82385/3.7637
       models[#models+1]={id="::/assets/stations/rail/era_c_perron_pillar.mdl",transf=t}
       add(models,"::/assets/stations/rail/era_c_perron_holder.mdl",x,side*6.5,floor+3.82385)
      end
     end
    end
    -- Move masts outside the roof; contact-wire position and vehicle lanes stay.
    local crossings=track.crossingPoles(models)
    for _,m in ipairs(models) do if m.id=="::/assets/streets/tram_pole_crossbar.mdl" then
     m.transf=copy(m.transf);m.transf[14]=m.transf[14]<0 and -9.8 or 9.8
     track.fitArm(m,9.8,crossings)
     -- Retain the outboard footing/reach; compensate its floor-to-track offset.
     m.transf[11]=track.mastScale(m.transf[15]-(elevated and 12 or 0))
    elseif m.id=="::/stations/street/small_stops/small_new.mdl" or (type(components.shelter)=="table" and m.id==components.shelter.model) then
     -- Keep the reference shelter footprint clear of canopy columns at y=6.5.
     m.transf=copy(m.transf);m.transf[14]=m.transf[14]<0 and -7.9 or 7.9
    end end
   end
  end
  sub.models=models
 end
 return result
end
return M
