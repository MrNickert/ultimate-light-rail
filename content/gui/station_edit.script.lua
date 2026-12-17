-- Supplement the native station window, which only offers Configure for slots.
-- No construction mutation here: the button delegates to the native editor.
function data()
local react=ug_require '::/gui/main/react.lua'
local builtin=ug_require '::/gui/main/builtin.lua'
local engineReact=ug_require '::/gui/main/engine_react_util.tl'
local eow=ug_require '::/gui/entity_window/station_group/station_group_eow.script.tl'
local window=ug_require '::/gui/entity_window/entity_window_util.tl'
local entityUtil=ug_require '::/scripts/entity_util.tl'
local supported={configurable_light_rail_station=true,light_rail_station=true,underground_interchange=true,
 cargo_light_rail_station=true,combi_light_rail_station=true}
local function resourceOf(con)
 return con and type(con.fileName)=='string' and (
  con.fileName:match('^mrnickert_ultimate_metro::/([^/]+)%.con$')or
  con.fileName:match('^mrnickert_ultimate_metro::/([^/]+)%.con%.lua$'))
end
local function descriptorOf(con)
 local file=con and con.fileName
 local rep=api.res and api.res.constructionRep
 if type(file)~='string' or not rep then return nil end
 local index=rep.find(file)
 if index and index>=0 then return rep.get(index)end
end
-- Recognise the public configurable v1 menu independently of the creator's
-- namespace, resource name and subfolder. Category alone also includes fixed
-- stations and legacy designs, which must retain their own editing behaviour.
local function configurable(con,desc)
 if not desc or #(con.slots or {})>0 then return false end
 local menu=desc.menuCategory
 for _,category in ipairs(menu and menu.categories or {})do
  if category.category=='ulr_stations' then
   local placement,tracks=false,false
   for _,p in ipairs(desc.params or {})do
    if p.postConstructionModifiable==true then
     if p.key=='ulrPlacement' then placement=true end
     if p.key=='ulrTrackCount' then tracks=true end
    end
   end
   return placement and tracks
  end
 end
 return false
end
-- Parameter-only editing has no definition/layer config. Supplying our layer
-- prevents the module category's unconditional white-screen fallback. The
-- native caller still merges any player-selected data layer afterwards.
local constructionUtil=ug_require '::/gui/construction/construction_react_util.tl'
if not constructionUtil.ulrStationEditLayersInstalled then
 local previous=constructionUtil.getActionParams
 constructionUtil.getActionParams=function(definition,params,repository,isGamepad,refParams,entity,...)
  local result=previous(definition,params,repository,isGamepad,refParams,entity,...)
  if definition~=nil or not entity or entity<0 or not result or result.layerConfig~=nil then return result end
  local con=api.engine.getComponent(entity,api.type.ComponentType.CONSTRUCTION)
  if not con or not entityUtil.isOwnedByPlayer(entity)then return result end
  local resource=resourceOf(con)
  if not supported[resource] and not configurable(con,descriptorOf(con))then return result end
  local config=api.type.LayerConfig.new()
  config.undergroundMode=supported[resource]==true and (resource=='underground_interchange' or tonumber((con.params or {}).placement)==1)
  if config.undergroundMode then
   local colors=api.gui.genericRep.get(api.gui.genericRep.find('::/gui/layers/layer_colors.gres')).data
   constructionUtil.makeWhiteScreen(config,colors)
  end
  local copy={};for k,v in pairs(result)do copy[k]=v end
  copy.layerConfig=config
  return copy
 end
 constructionUtil.ulrStationEditLayersInstalled=true
end
local traced=false
local function targets(groupId)
 local result,seen={},{}
 local group=api.engine.getComponent(groupId,api.type.ComponentType.STATION_GROUP)
 for _,station in ipairs(group and group.stations or {})do
  local owner=api.engine.system.streetConnectorSystem.getConstructionEntityForSubconstruction(station)
  if owner and owner>=0 and not seen[owner]then
   seen[owner]=true
   local con=api.engine.getComponent(owner,api.type.ComponentType.CONSTRUCTION)
   if con and entityUtil.isOwnedByPlayer(owner)then
    local desc=descriptorOf(con)
    local editable=configurable(con,desc)
    if supported[resourceOf(con)]then
     for _,p in ipairs(desc and desc.params or {})do editable=editable or p.postConstructionModifiable==true end
    end
    -- Do not duplicate the native button if a future ULR version has slots.
    if editable and not (#group.stations==1 and #(con.slots or {})>0)then result[#result+1]=owner end
   end
  end
 end
 table.sort(result)
 return result
end
local ULRStationEditPlugin=react.RegisterPluginRecipe(eow.StationGroupEowExtensionPoint,'ULRStationEditPlugin',function(params)
 local state=engineReact.useStepState(function()return targets(params.entityId)end)
 local focus=react.useNodeRef()
 local ids=state:old()
 if #ids==0 then return nil end
 if not traced then traced=true;log.message('[ULR UI] Configure button available for editable ULR stations')end
 local children={}
 -- "Configure" is an existing base-game translation, shared with its button.
 local nativeLabel='Configure'
 local baseLabel=_(nativeLabel)
 for _,owner in ipairs(ids)do
  local label=baseLabel
  if #ids>1 then label=label..' — '..(api.engine.util.getEntityName(owner)or tostring(owner))end
  children[#children+1]=window.ActionButtonBar(react.ref(focus),{primaryButtons={{
   description=label,icon='::/gui/entity_window/icons/symbol_wrench.tga',
   onClick=window.makeConfigureOnClickFunction(owner),tag='ulr.station.configure.'..owner,
  }}})
 end
 return builtin.BoxLayout{orientation=builtin.type.Orientation.Vertical,children=children}
end)
return {ULRStationEditPlugin=ULRStationEditPlugin}
end
