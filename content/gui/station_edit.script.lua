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
-- Native Configure builds a new ParamForUi table per row, retaining values
-- by reference. Mark private copies of those arrays for this render only.
-- Do not change the descriptor, the normal build menu, or any native recipes.
if not constructionUtil.ulrPassengerEditInstalled and constructionUtil.convertScriptParamsToMenuParams then
 local scriptParamUtil=ug_require '::/gui/main/script_param_util.tl'
 local guiReactUtil=ug_require '::/gui/main/gui_react_util.tl'
 local convert=constructionUtil.convertScriptParamsToMenuParams
 local render=scriptParamUtil.buildScriptParamCompSimple
 local marked=setmetatable({},{__mode='k'})
 -- Check the original ScriptRefs before conversion hides their filenames.
 -- A matching label, category or a common placement key alone is not enough.
 local function station(desc,rows)
  local found={}
  for _,row in ipairs(rows)do
   if row.key==nil or row.values==nil then return false end
   found[row.key]=true
  end
  local script={}
  for _,p in ipairs(desc)do
   if p.key and p.checkEnabledScript then script[p.key]=p.checkEnabledScript.fileName end
  end
  if found.levelCount and found.levelLength1 and found.entranceType then
   return script.levelAngle1=='mrnickert_ultimate_metro::/station_menu.script@checkInterchangeLevelFn'
  end
  if not (found.stationType and found.platformLength and found.ulrPlatformAccess and found.ulrStreetAlignment)then return false end
  if found.ulrPlacement and found.ulrTrackCount then
   return script.ulrStreetAlignment=='mrnickert_ultimate_metro::/station_variable_menu.script@checkAlignmentFn'
    and script.ulrPlatformAccess=='mrnickert_ultimate_metro::/station_variable_menu.script@checkAccessFn'
  end
  return found.placement and found.fence and found.depth and found.ulrUndergroundAngle
   and script.ulrStreetAlignment=='mrnickert_ultimate_metro::/station_menu.script@checkStreetAlignmentFn'
   and script.ulrPlatformAccess=='mrnickert_ultimate_metro::/station_menu.script@checkPlatformAccessFn'
 end
 constructionUtil.convertScriptParamsToMenuParams=function(desc,editable,...)
  local rows=convert(desc,editable,...)
  if editable==true and type(rows)=='table' and station(desc,rows)then
   local copies={}
   for i,row in ipairs(rows)do
    local copy={}
    for key,value in pairs(row)do copy[key]=value end
    local values={}
    for j,value in ipairs(row.values)do values[j]=value end
    copy.values=values
    marked[values]={key=row.key,first=i==1}
    if row.key=='fence'then copy.group='ulr_station'end
    copies[i]=copy
   end
   return copies
  end
  return rows
 end
 scriptParamUtil.buildScriptParamCompSimple=function(param,...)
  local scriptParam=type(param)=='table' and param.scriptParam
  local marker=type(scriptParam)=='table' and marked[scriptParam.values]
  if not marker then return render(param,...)end
  local key=marker.key
  local compact={}
  for field,value in pairs(param)do compact[field]=value end
  -- The first label shares its line with Close. Native nil means render
  -- only the control, false means horizontal label, true means stacked.
  if marker.first then compact.vertical=nil
  else compact.vertical=key=='platformLength' or key=='entranceType' or key:match('^levelLength%d$')~=nil end
  local control=render(compact,...)
  if not marker.first then return control end
  local closeLabel='Close'
  return builtin.BoxLayout{
   orientation=builtin.type.Orientation.Vertical,
   children={
    builtin.BoxLayout{
     orientation=builtin.type.Orientation.Horizontal,
     children={
      builtin.TextView{meta={class='left-parameters, font-scale-body'},text=scriptParam.name,useUnicodeCompatibilityFont=true},
      guiReactUtil.makeHorizontalSpacer(),
      builtin.Button{
       meta={class='fake-builtin-window-close-button',tooltip=_(closeLabel)},
       content=builtin.ImageView{path='::/gui/builtin/window/icons/symbol_close_18.tga'},
       onClick=function()react.fireEvent(nil,'constructionMenuQuit')end,
      },
     },
    },
    control,
   },
  }
 end
 constructionUtil.ulrPassengerEditInstalled=true
end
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
local function actions(params)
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
end
-- Mirror the native station action position. Keep state/ref hooks inside a
-- child recipe, never conditional in the parent station-window component.
if not window.ulrStationMaintenanceInstalled and type(window.MaintenanceBar)=='function'
 and react.RegisterRecipe and react.getCurrentRecipeName then
 local previous=window.MaintenanceBar
 local stationActions=react.RegisterRecipe('ULRStationMaintenanceActions',actions)
 window.MaintenanceBar=function(params,...)
  local original=previous(params,...)
  if not original or type(params)~='table' or not params.entity then return original end
  local name=react.getCurrentRecipeName()
  local station=name=='StationGroupWindowContent' or (type(name)=='string' and name:match('::StationGroupWindowContent$'))
  local unnamed=(name==nil or name=='') and params.initialCalloutText=='' and params.maintenancePeriodText==_('Year')
  if not station and not unnamed then return original end
  -- Subscribe even if initially empty. All entity reads run in the child's
  -- step state and the child renders nothing for groups without ULR actions.
  return builtin.BoxLayout{orientation=builtin.type.Orientation.Vertical,
   children={original,stationActions{entityId=params.entity}}}
 end
 window.ulrStationMaintenanceInstalled=true
end
local ULRStationEditPlugin=react.RegisterPluginRecipe(eow.StationGroupEowExtensionPoint,'ULRStationEditPlugin',function(params)
 if not window.ulrStationMaintenanceInstalled then return actions(params)end
end)
return {ULRStationEditPlugin=ULRStationEditPlugin}
end
