local function engineBinding(fn)
 return setmetatable({}, {__call = function(_, ...) return fn(...) end, __metatable = false})
end
-- scripts/table_util.tl:90-100, the owning native copy operation is recursive.
local function nativeCopy(value)
 if type(value)~='table'then return value end
 local result={};for key,item in pairs(value)do result[nativeCopy(key)]=nativeCopy(item)end
 return result
end

local function harness(readOnly, tableMode, noLegacy)
 local currentRecipe = 'LineManagerActionButtons'
 local stats = {
  createCarrierCategoryFilter = function(categories, kind, get, transform, extra)
   local controls={categories = categories, kind = kind, get = get, transform = transform, extra = extra,buttons={}}
   -- Native statistics_react_util.tl:165-184: recursive table_util.copy,
   -- then mutation of the copied category table.
   local old=get()
   for index in ipairs(categories)do
    controls.buttons[index]={value=old.category[index]and 1 or 0,onValueChange=function(value)
     transform(function(cur)
      local result=nativeCopy(cur)
      result.category[index]=(value==1)
      return result
     end)
    end}
   end
   return controls
  end,
  getCarrierFilterFromCategories = function(categories, active)
   local result
   for index, enabled in pairs(active or {}) do
    if enabled then
     assert(type(index) == 'number' and categories[index])
     result = result or {}
     result[#result + 1] = categories[index].carrier
    end
   end
   return result
  end,
  areCarriersContainedInTransportModes = function() return true end,
 }
 local function nativeMatches(carriers, entity)
  for _,carrier in ipairs(carriers)do
   local actual=(entity==5 or entity==7)and 'rail'or entity==8 and 'road'or 'tram'
   if carrier==actual then return true end
  end
  return false
 end
 local carrierApi = {filterLineCarriers=engineBinding(nativeMatches),
 isLineCompatibleWithAnyCarrier = engineBinding(function(entity, carriers, flag)
  assert(flag == false)
  return nativeMatches(carriers, entity)
 end)}
 if readOnly then
  carrierApi = setmetatable({}, {__index = carrierApi, __newindex = function() error('read-only') end})
 end
 -- TF3 line_util.filterLine forwards to the current engine binding. Native
 -- bulk checks are independent and never re-enter this deprecated helper.
 local lines = {}
 if not noLegacy then
  function lines.filterLine(carriers, entity)
   return carrierApi.filterLineCarriers(carriers, entity)
  end
 end
 local byComponent = {
  LINE = {
   [1] = {stops = {{stationGroup = 10, station = 0}}},
   [2] = {stops = {{stationGroup = 10, station = 1}}},
   [3] = {stops = {{stationGroup = 12, station = 0}}},
   [4] = {stops = {}},
   [5] = {stops = {{stationGroup = 10, station = 0}}},
   [6] = {stops = {{stationGroup = 10, station = 2}}},
   [7] = {stops = {{stationGroup = 10, station = 1}}},
   [8] = {stops = {{stationGroup = 10, station = 1}}},
  },
  STATION_GROUP = {[10] = {stations = {20, 21}}, [12] = {stations = {22}}},
  CONSTRUCTION = {
   [30] = {fileName = 'mrnickert_ultimate_metro::/underground_interchange.con'},
   [31] = {fileName = '::/ordinary_tram_stop.con'},
   [32] = {fileName = 'addon::/station.con.lua'},
  },
 }
 local captures={}
 local leaf=function(...)
  captures[#captures+1]=table.pack(...)
  return 'native-table',nil,23
 end
 local registry={}
 if tableMode=='foreign' then
  registry[41]=function(...)captures.foreign=(captures.foreign or 0)+1;return leaf(...)end
 elseif tableMode=='readonly' then
  setmetatable(registry,{__newindex=function()error('read-only registry')end})
 end
 local builtin={DataTable=function(...)return (registry[41]or leaf)(...)end}
 local react = {getCurrentRecipeName = function() return currentRecipe end,
  GetRecipeId=function(fn)assert(fn==builtin.DataTable);return 41 end}
 local membership
 local env
 env = setmetatable({
  _ = function(key) return key end,
  log = {message = function() end},
  _react={recipeReplace=registry,originalRecipeFn={[41]=leaf}},
  ug_require = function(path)
   if path=='mrnickert_ultimate_metro::/gui/light_rail_lines.lua' then
    membership=membership or assert(loadfile('content/gui/light_rail_lines.lua','t',env))()
    return membership
   end
   if path=='::/gui/main/builtin.lua'then return builtin end
   if path:find('statistics_react_util', 1, true) then return stats end
   if path:find('line_util', 1, true) then
    assert(not noLegacy, 'deprecated line utility is unavailable')
    return lines
   end
   return react
  end,
  api = {
   type = {['enum'] = {Carrier = {TRAM = 'tram',RAIL='rail',ROAD='road',WATER='water',AIR='air'}}, ComponentType = {
    LINE = 'LINE', STATION_GROUP = 'STATION_GROUP', CONSTRUCTION = 'CONSTRUCTION',
   }},
   engine = {
    util = {line = carrierApi,construction={getConstructionEntity=function(entity)return entity+100 end}},
    system = {streetConnectorSystem = {getConstructionEntityForStation = engineBinding(function(entity) return entity + 10 end)}},
    entityExists = function(entity) return entity ~= 9 end,
    getComponent = function(entity, component) return byComponent[component][entity] end,
   },
   res = {constructionRep = {
    find = function(file) return file == 'addon::/station.con.lua' and 0 or -1 end,
    get = function(index) assert(index == 0); return {menuCategory = {categories = {{category = 'ulr_stations'}}}} end,
   }},
  },
 }, {__index = _G})
 local adapter = assert(loadfile('content/gui/additive_line_filter.lua', 't', env))()
 return adapter, stats, lines, carrierApi, function(name) currentRecipe = name end, membership, byComponent, env, builtin, captures, registry
end

local adapter, stats, lines, carrierApi, setRecipe = harness()
local originalForwarder=lines.filterLine
assert(adapter.install() and adapter.install())
assert(lines.filterLine==originalForwarder,'must not patch the deprecated native forwarder')
local categories = {{carrier = 'road'}, {carrier = 'foreign'}, {carrier = 'tram'}, {carrier = 'rail'}}
local state = {category = {[4] = true}, search = 'City', onlyVisible = true}
local function get() return state end
local function transform(change) state = change(state) end
local function draw(kind) return stats.createCarrierCategoryFilter(categories, kind, get, transform, 'foreign argument') end
local rendered = draw('Lines')
assert(#categories == 4 and #rendered.categories == 5 and rendered.categories[3] == categories[3])
assert(rendered.categories[4].imageFile == 'mrnickert_ultimate_metro::/gui/light_rail_line_filter.tga')
assert(rendered.get().category[5] and rendered.extra == 'foreign argument')
rendered.transform(function(next) next.category[4] = true; return next end)
assert(state.category.ulrOnly and state.category[4] and state.search == 'City' and state.onlyVisible)
local selection = stats.getCarrierFilterFromCategories(categories, state.category)
assert(lines.filterLine(selection, 1) and lines.filterLine(selection,7), 'ULR and ordinary Rail selections form a union')
rendered.transform(function(next)
 next.category[5] = false
 next.onlyVisible = false
 return next
end)
assert(state.category.ulrOnly and not state.category[4] and not state.onlyVisible and state.search == 'City')
selection = stats.getCarrierFilterFromCategories(categories, state.category)
for _, entity in ipairs({1, 3, 5}) do
 assert(lines.filterLine(selection, entity))
 assert(carrierApi.isLineCompatibleWithAnyCarrier(entity, selection, false))
end
for _, entity in ipairs({2, 4, 6, 9}) do
 assert(not lines.filterLine(selection, entity))
 assert(not carrierApi.isLineCompatibleWithAnyCarrier(entity, selection, false))
end
assert(not stats.areCarriersContainedInTransportModes({}, selection))
assert(lines.filterLine({'tram'}, 2))
assert(carrierApi.isLineCompatibleWithAnyCarrier(2, {'tram'}, false))
assert(stats.areCarriersContainedInTransportModes({}, {'tram'}))
rendered.transform(function(next) next.category[4] = false; next.category[3] = true; return next end)
assert(not state.category.ulrOnly and state.category[3])
assert(stats.getCarrierFilterFromCategories(categories, state.category)[1] == 'tram')
setRecipe('Unrelated')
assert(draw('Lines').categories == categories)
setRecipe('LineManagerActionButtons')
assert(draw('Vehicles').categories == categories)
assert(stats.createCarrierCategoryFilter({{carrier = 'road'}}, 'Lines', get, transform).categories[2] == nil)

do
 local modern,s,legacy,native=harness(false,nil,true)
 assert(modern.install() and modern.install() and legacy.filterLine==nil)
 for _,case in ipairs({
  {active={ulrOnly=true},yes={1,3,5},no={2,7,8}},
  {active={[3]=true,ulrOnly=false},yes={2},no={1,3,5,7,8}},
  {active={[4]=true,ulrOnly=false},yes={7},no={1,2,3,5,8}},
  {active={[1]=true,ulrOnly=true},yes={1,3,5,8},no={2,7}},
 })do
  local selected=s.getCarrierFilterFromCategories(categories,case.active)
  for _,id in ipairs(case.yes)do
   assert(native.filterLineCarriers(selected,id) and native.isLineCompatibleWithAnyCarrier(id,selected,false))
  end
  for _,id in ipairs(case.no)do
   assert(not native.filterLineCarriers(selected,id) and not native.isLineCompatibleWithAnyCarrier(id,selected,false))
  end
 end
 assert(native.filterLineCarriers({'tram'},1) and native.filterLineCarriers({'rail'},5))
 assert(not native.filterLineCarriers({'rail'},1) and native.isLineCompatibleWithAnyCarrier(1,{'tram'},false))
end
local disabled, untouchedStats = harness(true)
local original = untouchedStats.createCarrierCategoryFilter
local installed, reason = disabled.install()
assert(not installed and reason:find('cannot wrap isLineCompatibleWithAnyCarrier', 1, true))
assert(untouchedStats.createCarrierCategoryFilter == original)
-- The shared derived registry reuses the actual station policy and native IDs.
local _,_,_,_,_,registry,components,environment=harness()
local engine=environment.api.engine
local scans=0
engine.util.getPlayer=function()return 7 end
engine.system.lineSystem={getLinesForPlayer=function(player)
 assert(player==7);scans=scans+1;return {1,2,3,4,5,6,9,1}
end}
local ids=registry.getLineIds()
assert(#ids==3 and ids[1]==1 and ids[2]==3 and ids[3]==5 and scans==1)
local set=registry.getLineSet()
assert(set[1] and set[3] and set[5] and not set[2] and scans==2)
set[2]=true;assert(not registry.isLine(2),'caller cannot mutate shared membership')
for _=1,3 do assert(registry.isLine(1) and registry.isLine(3))end
assert(scans==2,'row predicate must not enumerate all player lines')
components.LINE[7]={stops={{stationGroup=10,station=1},{stationGroup=10,station=0}}}
assert(registry.isLine(7),'mixed route qualifies by any ULR station, independent of carrier')
components.LINE[8]={stops={{stationGroup=10,station=-1}}}
assert(not registry.isLine(8),'automatic/unresolved station is not guessed')
environment.api.type.ComponentType.TRANSPORT_VEHICLE='TRANSPORT_VEHICLE'
components.TRANSPORT_VEHICLE={[40]={line=1},[41]={line=2},[42]={},[43]={line=-1}}
assert(registry.isVehicle(40) and not registry.isVehicle(41) and not registry.isVehicle(42)
 and not registry.isVehicle(43) and not registry.isVehicle(99))
components.TRANSPORT_VEHICLE[40].line=3;assert(registry.isVehicle(40))
components.TRANSPORT_VEHICLE[40].line=2;assert(not registry.isVehicle(40),'native reassignment is immediate')
components.LINE[1]={stops={}}
components.LINE[3]=nil
local remaining=registry.getLineSet()
assert(not remaining[1] and not remaining[3] and remaining[5],'deleted/edited lines are pruned')
assert(not registry.isLine(1) and not registry.isLine(3))
components.STATION_GROUP[10]=nil
assert(not registry.isLine(5),'missing station group fails closed')
engine.getComponent=function()error('native component unavailable')end
assert(not registry.isLine(5) and not registry.isVehicle(40))
engine.system.lineSystem.getLinesForPlayer=function()error('native line enumeration unavailable')end
assert(next(registry.getLineSet())==nil,'failed enumeration clears stale membership')
for _,invalid in ipairs({-1,0.5,'1',math.huge})do
 assert(not registry.isLine(invalid) and not registry.isVehicle(invalid))
end
assert(not registry.isLine(nil) and not registry.isVehicle(nil))
assert(loadfile('tests/test_light_rail_overviews.lua'))()(harness)
print('PASS: shared station membership, mixed routes, addon stations, assigned/reassigned vehicles, pruning, errors and bounded row queries.')
print('PASS: callable engine bindings, additive line controls, foreign categories, light rail station detection, list and bulk-selection predicates, and read-only API fallback.')
