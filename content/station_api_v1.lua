-- Public, versioned contract. Geometry is owned by the core, visuals by designs.
local build=require "mrnickert_ultimate_metro::/station_layout_builder.lua"
local standard=require "mrnickert_ultimate_metro::/station_standard_design.lua"
local kit=require "mrnickert_ultimate_metro::/station_standard_kit.lua"
local components=require "mrnickert_ultimate_metro::/station_components.lua"
local levels=require "mrnickert_ultimate_metro::/station_levels.lua"
local compose=require "mrnickert_ultimate_metro::/interchange_builder.lua"
local api={apiVersion=1}
local lengths={[40]=true,[60]=true,[80]=true,[100]=true,[120]=true}
local fields={apiVersion=true,placement=true,stationType=true,platformLength=true,platformTracks=true,fence=true,turnback=true,undergroundLevel=true,level=true,design=true}
local function check(ok,message)
 if not ok then error("Ultimate Light Rail API v1: "..message,3) end
end
local function onlyFields(value,allowed,label)
 for k in pairs(value) do check(allowed[k],label..": unknown field "..tostring(k)) end
end
local function modelId(value)
 if type(value)~="string" or not value:match("^[a-z0-9_-]*::/[a-z0-9_./-]+%.mdl$") then return false end
 for part in value:gmatch("[^/]+") do if part==".." then return false end end
 return true
end
api.getMenuCategory=require("mrnickert_ultimate_metro::/station_menu.lua").getMenuCategory
api.getConfigurableStationParams=require("mrnickert_ultimate_metro::/station_menu.lua").getConfigurableStationParams
function api.getDefaultDesign() return standard() end
function api.getDefaultKit(placement)
 check(placement==nil or placement=="surface" or placement=="elevated" or placement=="underground","unsupported default-kit placement")
 return kit(placement)
end
function api.getContract()
 return {apiVersion=1,moduleLength=20,platformWidth=5,platformFloorHeight=0.25,platformTracks=2,
  platformLengths={40,60,80,100,120},levels={-4,-3,-2,-1,0,1},fixedStairs=true,fixedEntrances=true,fixedRoutes=true,
  components={"platform","shelter","canopy","trees","planters","benches","bins","lights"}}
end
function api.buildStation(spec,captureParams,constructionParams)
 check(type(spec)=="table","station specification must be a table")
 onlyFields(spec,fields,"station")
 check(spec.apiVersion==1,"apiVersion must be 1")
 local placement,depth=spec.placement,spec.undergroundLevel
 if spec.level~=nil then
  local levelPlacement=levels.placement(spec.level)
  check(levelPlacement,"level must be an integer from -4 to +1")
  check(placement==nil or placement==levelPlacement,"placement conflicts with level")
  check(depth==nil or (levelPlacement=="underground" and depth==spec.level),"undergroundLevel conflicts with level")
  placement=levelPlacement
  if placement=="underground" then depth=spec.level end
 end
 check(placement=="surface" or placement=="underground" or placement=="elevated","unsupported placement")
 check(spec.stationType=="through" or spec.stationType=="terminus","unsupported stationType")
 check(lengths[spec.platformLength],"platformLength must be 40, 60, 80, 100 or 120 metres")
 check(spec.platformTracks==nil or spec.platformTracks==2,"v1 supports exactly two platform tracks")
 check(spec.fence==nil or type(spec.fence)=="boolean","fence must be a boolean")
 check(spec.turnback==nil or type(spec.turnback)=="boolean","turnback must be a boolean")
 check(not spec.turnback or spec.stationType=="through","turnback requires a through station")
 check(depth==nil or (placement=="underground" and levels.placement(depth)=="underground"),
  "undergroundLevel must be -1, -2, -3 or -4 and requires underground placement")
 check(captureParams==nil or type(captureParams)=="table","captureParams must be a table")
 check(constructionParams==nil or type(constructionParams)=="table","constructionParams must be a table")
 local defaults=standard()
 local design=spec.design
 if design==nil then design=kit() end
 check(type(design)=="table","design must be a table")
 onlyFields(design,{apiVersion=true,id=true,assets=true,components=true},"design")
 check(design.apiVersion==1,"design apiVersion must be 1")
 check(type(design.id)=="string" and design.id:match("^[a-z0-9_-]+$"),"design id must be a lowercase identifier")
 check(not (design.assets~=nil and design.components~=nil),"choose assets or components, not both")
 local normalized={placement=placement,stationType=spec.stationType,platformLength=spec.platformLength,
  turnback=spec.turnback,undergroundLevel=depth,fence=placement~="underground" and spec.fence~=false}
 local replacements={}
 if design.components~=nil then
  components.validate(design.components,normalized)
 else
  check(type(design.assets)=="table","design assets or components must be a table")
  for role,id in pairs(design.assets) do
   check(defaults.assets[role]~=nil,"unknown asset role "..tostring(role))
   check(modelId(id),"asset "..tostring(role).." must be a mod-qualified .mdl reference")
   if placement=="underground" or (role~="undergroundBench" and role~="undergroundTicketMachine") then
    replacements[defaults.assets[role]]=id
   end
  end
 end
 local result=build(captureParams or {},constructionParams or {},normalized)
 -- Only model identifiers are replaceable. Core transforms, network references,
 -- terrain, entrances, terminal indices and safety guards stay owned by the
 -- layout. External model geometry/colliders must obey the reference envelope.
 for _,sub in ipairs(result.subconstructions or {}) do
  for _,model in ipairs(sub.models or {}) do model.id=replacements[model.id] or model.id end
 end
 if design.components~=nil then return components.apply(result,normalized,design.components) end
 return result
end
function api.buildInterchange(spec,captureParams,constructionParams)
 check(captureParams==nil or type(captureParams)=="table","captureParams must be a table")
 check(constructionParams==nil or type(constructionParams)=="table","constructionParams must be a table")
 return compose(spec,captureParams or {},constructionParams or {},api.buildStation,check,onlyFields)
end

-- Only the explicitly selected creator route accepts variable layout controls.
-- Legacy buildStation and buildInterchange continue to validate their old schema.
function api.buildConfigurableStation(spec,captureParams,constructionParams)
 check(type(spec)=="table","station specification must be a table")
 onlyFields(spec,{apiVersion=true,design=true,capabilities=true},"configurable station")
 check(spec.apiVersion==1,"apiVersion must be 1")
 check(captureParams==nil or type(captureParams)=="table","captureParams must be a table")
 check(constructionParams==nil or type(constructionParams)=="table","constructionParams must be a table")
 local c=require("mrnickert_ultimate_metro::/station_param_rows.lua").capabilities(spec.capabilities)
 local p=constructionParams or {}
 check(p.placement==nil and p.depth==nil and p.level==nil and p.undergroundLevel==nil and p.layers==nil,
  "use ulrPlacement for a single surface or elevated station")
 local function selection(key,default,maximum)
  if p[key]==nil then return default end
  local n=tonumber(p[key])
  check(n and n%1==0 and n>=1 and n<=maximum,"invalid "..key.." selection")
  return n
 end
 local n=selection("ulrTrackCount",math.min(2,c.maxTracks),c.maxTracks)
 local island=n>1 and selection("ulrIsland",1,2)==2
 check(not island or c.islandPlatforms,"islandPlatforms disabled by design")
 local connections=1
 if n>=4 then connections=selection(n==4 and "ulrConnectionsFour" or "ulrConnectionsSix",1,n==4 and 2 or 3) end
 check(connections==1 or c.multipleConnections,"multipleConnections disabled by design")
 local terminus=selection("stationType",2,2)==2
 local turnback=not terminus and selection("turnback",1,2)==2
 local length=20*(selection("platformLength",3,5)+1)
 local operation=terminus and "terminus" or turnback and "throughTurnback" or "through"
 local options=require("mrnickert_ultimate_metro::/station_profile.lua").options({
  tracks=n,platforms=island and "island" or "standard",connections=connections},length,operation)
 local normalized={placement=selection("ulrPlacement",1,2)==1 and "surface" or "elevated",
  stationType=terminus and "terminus" or "through",turnback=turnback,platformLength=length,
  fence=selection("fence",2,2)==2}
 local design=spec.design
 if design~=nil then
  check(type(design)=="table","design must be a table")
  onlyFields(design,{apiVersion=true,id=true,components=true},"design")
  check(design.apiVersion==1,"design apiVersion must be 1")
  check(type(design.id)=="string" and design.id:match("^[a-z0-9_-]+$"),"design id must be a lowercase identifier")
  normalized.kit=components.variableKit(design.components,normalized)
 end
 return require("mrnickert_ultimate_metro::/station_variable_builder.lua").build(normalized,p,options)
end
return api
