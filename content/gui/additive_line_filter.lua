-- Add one Lines filter to the native controls. Only carrier lists created by
-- this filter take the extra path through the native selection predicates.
local M = {}
local installed = false
local traced = {}

local function traceOnce(key, message)
 if traced[key] then return end
 traced[key] = true
 log.message('[ULR UI] Light Rail line filter: ' .. message)
end
local filterKey = 'ulrOnly'
local lightRailLines = ug_require 'mrnickert_ultimate_metro::/gui/light_rail_lines.lua'
local scopedCategories=setmetatable({}, {__mode='k'})

local function copy(source)
 local result = {}
 for key, value in pairs(source) do result[key] = value end
 return result
end

-- The extra visual slot is translated to a named flag. The game only receives
-- its original indices when computing its own transport mode selection.
local function extendControls(nativeFilter, slot, categories, kind, oldState, transform, ...)
 local choices = copy(categories)
 table.insert(choices, slot, {
  imageFile = 'mrnickert_ultimate_metro::/gui/light_rail_line_filter.tga',
  tooltip = kind=='Lines' and _("ULR_SHOW_LIGHT_RAIL_LINES") or _("ULR_SHOW_LIGHT_RAIL"),
  carrier = categories[slot - 1].carrier,
 })
 local function visualState(native)
  scopedCategories[native.category]=true
  local state = copy(native)
  state.category = {}
  for i = 1, #categories do
   state.category[i < slot and i or i + 1] = native.category[i]
  end
  state.category[slot] = native.category[filterKey]
  return state
 end
 return nativeFilter(choices, kind, function()
  return visualState(oldState())
 end, function(change)
  transform(function(current)
   local nextState = change(visualState(current))
   local visual = nextState.category
   nextState.category = copy(current.category)
   for i = 1, #categories do
    nextState.category[i] = visual[i < slot and i or i + 1]
   end
   -- Explicit false identifies a scoped native-only selection after a toggle.
   nextState.category[filterKey] = visual[slot] and true or false
   return nextState
  end)
 end, ...)
end

function M.install()
 if installed then return true end
 local react = ug_require '::/gui/main/react.lua'
 local builtin = ug_require '::/gui/main/builtin.lua'
 local stats = ug_require '::/gui/statistics/statistics_react_util.tl'
 local lines = ug_require '::/gui/line_vehicle_mgmt/line_util.tl'
 local native = api.engine.util.line
 local tram = api.type['enum'].Carrier.TRAM
 local rail = api.type['enum'].Carrier.RAIL
 local createFilter = stats.createCarrierCategoryFilter
 local getCarriers = stats.getCarrierFilterFromCategories
 local depotMatches = stats.areCarriersContainedInTransportModes
 local lineMatches = lines.filterLine
 local compatible = native.isLineCompatibleWithAnyCarrier
 local carrierMatches = native.filterLineCarriers
 -- Chain the existing constructor leaf, retaining the exported recipe function
 -- and its GetRecipeId/useNodeRef identity. Never replace native recipe bodies.
 local idOK,dataTableId=pcall(function()return react.GetRecipeId(builtin.DataTable)end)
 local registry=_react and _react.recipeReplace
 local originals=_react and _react.originalRecipeFn
 if not idOK or type(dataTableId)~='number'or type(registry)~='table'or type(originals)~='table'then
  return false,'native DataTable constructor registry unavailable'
 end
 local oldTableLeaf=registry[dataTableId]
 local dataTable=oldTableLeaf or originals[dataTableId]
 local dependencies = {
  { 'react.getCurrentRecipeName', react.getCurrentRecipeName },
  { 'statistics.createCarrierCategoryFilter', createFilter },
  { 'statistics.getCarrierFilterFromCategories', getCarriers },
  { 'statistics.areCarriersContainedInTransportModes', depotMatches },
  { 'line_util.filterLine', lineMatches },
  { 'engine.util.line.isLineCompatibleWithAnyCarrier', compatible, true },
  { 'engine.util.line.filterLineCarriers', carrierMatches, true },
  { 'DataTable constructor leaf', dataTable },
  { 'ULR.isLine', lightRailLines.isLine },
  { 'ULR.isVehicle', lightRailLines.isVehicle },
  { 'ULR.isStationGroup', lightRailLines.isStationGroup },
  { 'ULR.isDepot', lightRailLines.isDepot },
  { 'streetConnectorSystem.getConstructionEntityForStation', api.engine.system.streetConnectorSystem.getConstructionEntityForStation, true },
  { 'construction.getConstructionEntity', api.engine.util.construction and api.engine.util.construction.getConstructionEntity, true },
 }
 local missing = {}
 for _, dependency in ipairs(dependencies) do
  local name, value, engineBinding = table.unpack(dependency)
  local valueType = type(value)
  -- TF3 also exports native functions as callable tables. Their metatable
  -- is managed by the game, so only accept tables for known engine bindings.
  if valueType ~= 'function' and not (engineBinding and valueType == 'table') then
   missing[#missing + 1] = name .. ' (' .. valueType .. ')'
  end
 end
 if #missing > 0 then return false, 'missing native helpers: ' .. table.concat(missing, ', ') end

 local marked = setmetatable({}, {__mode = 'k'})
 local frame
 local function filterLine(original, carriers, entity, ...)
  local selection = marked[carriers]
  if selection == nil then return original(carriers, entity, ...) end
  if lightRailLines.isLine(entity)then
   if selection.ulr then return true end
   return selection.other and original(selection.other,entity,...)or false
  end
  return selection.hasNative and original(carriers, entity, ...)or false
 end

 -- The stock table and bulk-selection code call different predicates. Only
 -- marked Lua lists are intercepted, leaving every other caller untouched.
 local function compatibleWithFilter(entity, carriers, ...)
  return filterLine(function(selection, id, ...)
   return compatible(id, selection, ...)
  end, carriers, entity, ...)
 end
 local function filterLineRow(carriers, entity, ...)
  return filterLine(lineMatches, carriers, entity, ...)
 end
 local function filterNativeLine(carriers,entity,...)
  return filterLine(carrierMatches,carriers,entity,...)
 end
 local function filterDepot(modes, carriers, ...)
  local selection=marked[carriers]
  if selection and not selection.hasNative then return false end
  return depotMatches(modes, carriers, ...)
 end
 local function resolveCarriers(categories, active, ...)
  local scoped=frame~=nil or(active and(active[filterKey]~=nil or scopedCategories[active]))
  if not scoped then return getCarriers(categories, active, ...)end
  local ulr=active and active[filterKey]and true or false
  local nativeActive = copy(active or{})
  nativeActive[filterKey] = nil
  local carriers = getCarriers(categories, nativeActive, ...)
  local hasNative=carriers~=nil
  local restricted,other=false,{}
  for _,carrier in ipairs(carriers or{})do
   if carrier==tram or carrier==rail then restricted=true else other[#other+1]=carrier end
  end
  if #other==0 then other=nil end
  if frame then
   frame.reject=false
   if ulr then
    if frame.classifier(frame.key)then return nil end
    frame.reject=not hasNative
   elseif restricted and not frame.sharedDepot and frame.classifier(frame.key)then
    -- Mixed station groups may still match an explicitly selected Road/Water/Air
    -- category. Ask the original callback to apply only those remaining choices.
    frame.reject=other==nil
    return other
   end
   -- Only the carrier constraint is bypassed for an accepted ULR category.
   -- The original callback still evaluates visibility, capacity and search.
   return carriers
  end
  if not ulr and not restricted then return carriers end
  local selection = carriers and copy(carriers) or {}
  marked[selection] = {ulr=ulr,hasNative=hasNative,other=other}
  return selection
 end
 local classifiers={
  ['menu.statistics.vehicles']=lightRailLines.isVehicle,
  ['menu.statistics.stations']=lightRailLines.isStationGroup,
  ['menu.statistics.depots']=lightRailLines.isDepot,
 }
 local function dataTableWithFilter(...)
  local args=table.pack(...)
  local params=args[2]
  local classifier=type(params)=='table'and params.meta and classifiers[params.meta.id]
  if not classifier or type(params.fnUserFilter)~='function'then return dataTable(table.unpack(args,1,args.n))end
  local original=params.fnUserFilter
  local cloned=copy(params)
  cloned.fnUserFilter=function(key,...)
   local previous,scope=frame,{reject=false,key=key,classifier=classifier,
    sharedDepot=classifier==lightRailLines.isDepot}
   frame=scope
   local result=table.pack(pcall(original,key,...))
   frame=previous
   if not result[1]then error(result[2],0)end
   if result[2]and scope.reject then result[2]=false end
   -- TF3 ignores table.unpack range arguments; this native callback requires one boolean.
   return result[2]
  end
  args[2]=cloned
  return dataTable(table.unpack(args,1,args.n))
 end
 local function createControls(categories, kind, oldState, transform, ...)
  local inScope = false
  if kind=='Lines'or kind=='Vehicles'or kind=='Stations'or kind=='Depots'then
   local ok, name = pcall(react.getCurrentRecipeName)
   traceOnce('scope-' .. tostring(name)..'-'..kind, kind..' controls called from ' .. tostring(name))
   inScope=ok and(name=='StatisticsContainer'or(kind=='Lines'and name=='LineManagerActionButtons'))
  end
  if inScope then
   for i, category in ipairs(categories) do
    if category.carrier == tram then
     traceOnce('button-'..kind, 'added to native '..kind..' controls')
     return extendControls(createFilter, i + 1, categories, kind, oldState, transform, ...)
    end
   end
  end
  return createFilter(categories, kind, oldState, transform, ...)
 end
 -- Roll back earlier hooks if a later export cannot be wrapped. In particular,
 -- a list-only filter would leave the stock Select All action out of sync.
 local hooks = {
  {native, 'isLineCompatibleWithAnyCarrier', compatible, compatibleWithFilter},
  {native, 'filterLineCarriers', carrierMatches, filterNativeLine},
  {lines, 'filterLine', lineMatches, filterLineRow},
  {stats, 'areCarriersContainedInTransportModes', depotMatches, filterDepot},
  {stats, 'getCarrierFilterFromCategories', getCarriers, resolveCarriers},
  {stats, 'createCarrierCategoryFilter', createFilter, createControls},
  {registry,dataTableId,oldTableLeaf,dataTableWithFilter},
 }
 for index, hook in ipairs(hooks) do
  local target, key, _, wrapper = table.unpack(hook,1,4)
  local ok, reason = pcall(function()
   target[key] = wrapper
   assert(target[key] == wrapper, 'export did not retain the wrapper')
  end)
  if not ok then
   for previous = index, 1, -1 do
    local object, field, original, replacement = table.unpack(hooks[previous],1,4)
    if object[field] == replacement then object[field] = original end
   end
   return false, 'cannot wrap ' .. key .. ': ' .. tostring(reason)
  end
 end
 installed = true
 return true
end
return M
