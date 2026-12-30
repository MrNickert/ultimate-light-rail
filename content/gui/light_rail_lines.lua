-- Derived native ULR membership. No saved state, carrier expansion or world scan.
local M={}
local membership={}
local namespace = 'mrnickert_ultimate_metro'
local coreStations = {
 light_rail_station = true,
 underground_interchange = true,
 underground_interchange_four_test = true,
 underground_terminus = true,
 through_station = true,
 twin_terminus = true,
}


local function isLightRailConstruction(fileName)
 if type(fileName) ~= 'string' then return false end
 local mod, resource = fileName:match('^([^:]+)::/?([^/]+)%.con')
 if mod == namespace and coreStations[resource] then return true end

 local rep = api.res.constructionRep
 local index = rep.find(fileName)
 local desc = index and index >= 0 and rep.get(index)
 local menu = desc and desc.menuCategory
 for _, category in ipairs(menu and menu.categories or {}) do
  if category.category == 'ulr_stations' then return true end
 end
 return false
end

local function isLightRailLine(entity)
 local engine, components = api.engine, api.type.ComponentType
 if not engine.entityExists(entity) then return false end
 local line = engine.getComponent(entity, components.LINE)
 if not line then return false end
 for _, stop in ipairs(line.stops) do
  local group = engine.getComponent(stop.stationGroup, components.STATION_GROUP)
  local station = group and group.stations and type(stop.station) == 'number' and group.stations[stop.station + 1]
  if station then
   local owner = engine.system.streetConnectorSystem.getConstructionEntityForStation(station)
   if owner and engine.entityExists(owner) then
    local construction = engine.getComponent(owner, components.CONSTRUCTION)
    if construction and isLightRailConstruction(construction.fileName) then return true end
   end
  end
 end
 return false
end

local function validEntity(entity)
 return type(entity)=='number'and entity>=0 and entity%1==0 and entity<math.huge
end
function M.isLine(entity)
 if not validEntity(entity)then return false end
 -- Recheck only this entity's current native stops. Do not retain deleted or
 -- reassigned membership, or scan every owned line for each UI row.
 local ok,yes=pcall(isLightRailLine,entity)
 membership[entity]=ok and yes and true or nil
 return membership[entity]==true
end
function M.getLineIds()
 local ids,seen,nextSet={},{},{}
 local ok=pcall(function()
  local engine=api.engine
  for _,entity in ipairs(engine.system.lineSystem.getLinesForPlayer(engine.util.getPlayer()))do
   if not seen[entity]then
    seen[entity]=true
    if M.isLine(entity)then ids[#ids+1]=entity;nextSet[entity]=true end
   end
  end
 end)
 membership=ok and nextSet or{}
 return ok and ids or{}
end
function M.getLineSet()
 M.getLineIds()
 local result={};for entity in pairs(membership)do result[entity]=true end
 return result
end
function M.isVehicle(entity)
 if not validEntity(entity)then return false end
 local ok,line=pcall(function()
  if not api.engine.entityExists(entity)then return nil end
  local vehicle=api.engine.getComponent(entity,api.type.ComponentType.TRANSPORT_VEHICLE)
  return vehicle and vehicle.line
 end)
 return ok and M.isLine(line)or false
end
function M.isStationGroup(entity)
 if not validEntity(entity)then return false end
 local ok,yes=pcall(function()
  local engine,components=api.engine,api.type.ComponentType
  if not engine.entityExists(entity)then return false end
  local group=engine.getComponent(entity,components.STATION_GROUP)
  for _,station in ipairs(group and group.stations or{})do
   local owner=engine.system.streetConnectorSystem.getConstructionEntityForStation(station)
   if owner and engine.entityExists(owner)then
    local construction=engine.getComponent(owner,components.CONSTRUCTION)
    if construction and isLightRailConstruction(construction.fileName)then return true end
   end
  end
  return false
 end)
 return ok and yes or false
end
function M.isDepot(entity)
 if not validEntity(entity)then return false end
 local ok,yes=pcall(function()
  local engine,components=api.engine,api.type.ComponentType
  if not engine.entityExists(entity)or not engine.getComponent(entity,components.VEHICLE_DEPOT)then return false end
  local owner=engine.util.construction.getConstructionEntity(entity)
  if not owner or not engine.entityExists(owner)then return false end
  local construction=engine.getComponent(owner,components.CONSTRUCTION)
  -- Existing saves can still use the native tram depot.
  return construction~=nil and (construction.fileName=='::/depots/road/tram_depot/tram_depot.con'
   or construction.fileName=='mrnickert_ultimate_metro::/depot.con')
 end)
 return ok and yes or false
end
return M
