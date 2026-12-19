local function main()
local recipe
local extension={id='::StationGroupEowExtensionPoint'}
local actions={}
local objects={}
local descriptors={}
local resourceNames={}
local foreign={}
local originalAction={constructionActionParams={retained=true},hudIconManagerParams={retained=true}}
local calls=0
local constructionUtil={getActionParams=function(...)calls=calls+1;return originalAction end,
 makeWhiteScreen=function(config,colors)assert(colors.native);config.nativeWhiteScreen=true end}
local sent={}
local function identity(v)return v end
local scriptParamUtil={buildScriptParamCompSimple=function(param,tag)
 assert(tag=='chained')
 return {native=param}
end}
constructionUtil.convertScriptParamsToMenuParams=function(desc,editable,tag)
 assert(tag=='chained')
 local result={}
 for _,row in ipairs(desc)do
  if not editable or row.postConstructionModifiable then
   local copy={}
   for k,v in pairs(row)do copy[k]=v end
   result[#result+1]=copy
  end
 end
 return result
end
local components={STATION_GROUP='group',CONSTRUCTION='con'}
local inStep=false
api={type={ComponentType=components,LayerConfig={new=function()return{}end}},gui={genericRep={find=function()return 1 end,get=function()return{data={native=true}}end}},engine={
 getComponent=function(id,kind)
  if kind=='group'then assert(inStep,'station group read outside step state') end
  return objects[id]and objects[id][kind]
 end,
 system={streetConnectorSystem={getConstructionEntityForSubconstruction=function(id)return objects[id]and objects[id].owner or -1 end}},
 util={getEntityName=function(id)return 'station '..id end},
},res={constructionRep={find=function(name)for i,n in ipairs(resourceNames)do if n==name then return i end end;return -1 end,get=function(i)return descriptors[resourceNames[i]]end}}}
local react={RegisterPluginRecipe=function(point,name,fn)assert(point==extension and name=='ULRStationEditPlugin');recipe=fn;return fn end,
 fireEvent=function(target,name)assert(target==nil);sent[#sent+1]=name end,
 useNodeRef=function()return{}end,ref=function(v)return v end}
local window={ActionButtonBar=function(ref,p)assert(ref);return p end,
 makeConfigureOnClickFunction=function(id)return function()actions[#actions+1]=id end end}
function ug_require(name)
 if name=='::/gui/main/react.lua'then return react end
 if name=='::/gui/main/builtin.lua'then return{TextView=identity,Button=identity,ImageView=identity,BoxLayout=identity,type={Orientation={Vertical=1,Horizontal=2}}}end
 if name=='::/gui/main/gui_react_util.tl'then return{makeHorizontalSpacer=function()return{meta={class='horizontal-spacer'}}end}end
 if name=='::/gui/main/script_param_util.tl'then return scriptParamUtil end
 if name=='::/gui/main/engine_react_util.tl'then return{useStepState=function(fn)
  inStep=true;local v=fn();inStep=false
  return{old=function()return v end}
 end}end
 if name=='::/gui/entity_window/station_group/station_group_eow.script.tl'then return{StationGroupEowExtensionPoint=extension}end
 if name=='::/gui/entity_window/entity_window_util.tl'then return window end
 if name=='::/scripts/entity_util.tl'then return{isOwnedByPlayer=function(id)return not foreign[id]end}end
 if name=='::/gui/construction/construction_react_util.tl'then return constructionUtil end
 error(name)
end
function _(s)return s end
log={message=function()end}
-- ScriptRef/useFn loads a Lua script through data(), not its module return.
local scriptEnv=setmetatable({},{__index=_G})
assert(loadfile('content/gui/station_edit.script.lua','t',scriptEnv))()
assert(type(scriptEnv.data)=='function','TF3 ScriptRef requires function data()')
local plugin=scriptEnv.data()
assert(plugin.ULRStationEditPlugin==recipe)
local function station(id,name,slots)
 local res='mrnickert_ultimate_metro::/'..name..'.con'
 objects[id]={con={fileName=res,slots=slots or {}}}
 objects[id+100]={owner=id}
 descriptors[res]={params={{key='length',postConstructionModifiable=true}}}
 resourceNames[#resourceNames+1]=res
 return id+100
end
local a=station(1,'configurable_light_rail_station')
local b=station(2,'light_rail_station')
local c=station(3,'underground_interchange')
local function layer(entity,definition)return constructionUtil.getActionParams(definition,{},nil,false,nil,entity)end
local normal=layer(1)
assert(normal~=originalAction and normal.layerConfig.undergroundMode==false and normal.layerConfig.nativeWhiteScreen==nil)
assert(normal.constructionActionParams==originalAction.constructionActionParams and normal.hudIconManagerParams==originalAction.hudIconManagerParams)
assert(originalAction.layerConfig==nil,'Do not mutate prior wrappers or native result')
objects[1].con.params={placement=3};assert(layer(1).layerConfig.undergroundMode==false)
objects[1].con.params.placement=1
assert(layer(1).layerConfig.undergroundMode==true and layer(1).layerConfig.nativeWhiteScreen)
assert(layer(3).layerConfig.undergroundMode==true,'Interchange must open underground view')
assert(layer(1,{action='ACTION_CONSTRUCTION_BUILDER'})==originalAction,'Normal placement must be unchanged')
assert(layer(-1)==originalAction and layer(nil)==originalAction)
foreign[1]=true;assert(layer(1)==originalAction);foreign[1]=nil
originalAction.layerConfig={preferred=true};assert(layer(1)==originalAction,'Keep explicit layers');originalAction.layerConfig=nil
local wrapper=constructionUtil.getActionParams
local render=scriptParamUtil.buildScriptParamCompSimple
local convert=constructionUtil.convertScriptParamsToMenuParams
scriptEnv.data();assert(constructionUtil.getActionParams==wrapper,'Install wrapper only once')
assert(scriptParamUtil.buildScriptParamCompSimple==render and constructionUtil.convertScriptParamsToMenuParams==convert)
objects[500]={group={stations={a}}}
local view=recipe{entityId=500}
assert(#view.children==1 and view.children[1].primaryButtons[1].description=='Configure','Slotless native UI must receive a button')
view.children[1].primaryButtons[1].onClick();assert(actions[1]==1)
objects[500].group.stations={c,c,b,a}
view=recipe{entityId=500};assert(#view.children==3,'Interchange subconstructions must be deduplicated')
for i,child in ipairs(view.children)do child.primaryButtons[1].onClick();assert(actions[i+1]==i)end
foreign[1]=true;objects[500].group.stations={a};assert(recipe{entityId=500}==nil)
foreign[1]=nil;objects[1].con.slots={1};assert(recipe{entityId=500}==nil,'Do not duplicate a native modular button')
objects[1].con.slots={};descriptors[objects[1].con.fileName].params={};assert(recipe{entityId=500}==nil)
objects[1].con.fileName='external_author::/configurable_light_rail_station.con';assert(recipe{entityId=500}==nil,'External stations must not be editable through ULR')
assert(layer(1)==originalAction,'External edit layers unchanged')
objects[500].group.stations={999};assert(recipe{entityId=500}==nil)
objects[500].group.stations={};assert(recipe{entityId=500}==nil)

-- Use the shipped construction descriptions so the menu and editable flags
-- come from the same API as those supplied to a real creator's station.
local function example(kind,file)
 local env=setmetatable({},{__index=_G})
 env.require=function(name)
  local file=assert(name:match('^mrnickert_ultimate_metro::/([%w_]+%.lua)$'))
  return assert(loadfile('content/'..file,'t',env))()
 end
 assert(loadfile(file or 'examples/'..kind..'/station.con.lua','t',env))()
 return env.data()
end
local path='external_author::/nested/stations/modular.con'
objects[4]={con={fileName=path,slots={},params={ulrPlacement=1,ulrTrackCount=4}}}
objects[104]={owner=4}
objects[500].group.stations={104}
resourceNames[#resourceNames+1]=path
local authored=example('modular_tracks')
local passenger=example(nil,'content/configurable_light_rail_station.con.lua')
local function checkEditor(desc,edit,scoped)
 local rows=convert(desc.params,edit,'chained')
 local closeCount=0
 for i,row in ipairs(rows)do
  local selected={}
  local function change(v)selected[#selected+1]=v end
  local param={scriptParam={name=row.name,values=row.values},currentValue=1,onValueChange=change,vertical=true}
  local output=render(param,'chained')
  if scoped and i==1 then
   assert(output.orientation==1 and #output.children==2)
   local top=output.children[1]
   assert(top.orientation==2 and #top.children==3 and top.children[2].meta.class=='horizontal-spacer')
   assert(top.children[1].text==row.name and row.name~=nil and top.children[1].useUnicodeCompatibilityFont)
   local close=top.children[3]
   assert(close.meta.class=='fake-builtin-window-close-button' and close.meta.tooltip=='Close')
   assert(close.content.path=='::/gui/builtin/window/icons/symbol_close_18.tga')
   close.onClick()
   assert(#selected==0)
   assert(sent[#sent]=='constructionMenuQuit')
   closeCount=closeCount+1
   output=output.children[2]
  end
  assert(output.native and output.native.onValueChange==change and output.native.currentValue==1 and param.vertical==true)
  if scoped then
   local length=row.key=='platformLength' or row.key:match('^levelLength%d$')~=nil
   if i==1 then assert(output.native.vertical==nil,'do not repeat the label below Close')
   else assert(output.native.vertical==(length or row.key=='entranceType'),'reserve full width for length and entrance') end
   if length then
    local choices=output.native.scriptParam.values
    assert(#choices==5 and choices[5]=='120 m')
    for j,value in ipairs(choices)do assert(value==desc.params[i].values[j])end
    output.native.onValueChange(5)
    assert(#selected==1 and selected[1]==5,'120 m must retain the native callback')
   end
   assert(row.values~=desc.params[i].values,'editor must not flag shared value arrays')
   if row.key=='fence'then assert(desc.params[i].group=='ulr_fences' and row.group=='ulr_station')end
  else
   assert(output.native==param and row.values==desc.params[i].values,'native/creator editor modified')
  end
 end
 assert(closeCount==(scoped and 1 or 0))
end
checkEditor(passenger,true,true)
checkEditor(passenger,false,false)
checkEditor(authored,true,true)
checkEditor(authored,false,false)
for _,name in ipairs({'light_rail_station','cargo_light_rail_station','combi_light_rail_station','underground_interchange'})do
 local descriptor=example(nil,'content/'..name..'.con.lua')
 checkEditor(descriptor,true,true)
 checkEditor(descriptor,false,false)
 for _,row in ipairs(descriptor.params)do row.checkEnabledScript=nil end
 checkEditor(descriptor,true,false)
end
checkEditor(passenger,true,true)
assert(#sent==7)
print('PASS: single labelled Close row across five ULR and modular v1 editors, callbacks intact and normal/foreign controls untouched')
descriptors[path]=authored
assert(authored.menuCategory.categories[1].category=='ulr_stations')
local fields={}
for _,row in ipairs(authored.params)do fields[row.key]=row end
assert(fields.ulrPlacement.postConstructionModifiable and fields.ulrTrackCount.postConstructionModifiable)
for placement=1,2 do
 objects[4].con.params.ulrPlacement=placement
 local edit=layer(4)
 assert(edit~=originalAction and edit.layerConfig.undergroundMode==false and not edit.layerConfig.nativeWhiteScreen)
 assert(layer(4,{action='ACTION_CONSTRUCTION_BUILDER'})==originalAction)
 local buttons=recipe{entityId=500}
 assert(#buttons.children==1 and #buttons.children[1].primaryButtons==1)
 buttons.children[1].primaryButtons[1].onClick()
 assert(actions[#actions]==4,'External station must open its own native editor')
end
local function unchanged()
 assert(recipe{entityId=500}==nil,'Unexpected Configure button outside editable ULR profiles')
 assert(layer(4)==originalAction,'Unexpected layer override outside editable ULR profiles')
end
foreign[4]=true;unchanged();foreign[4]=nil
objects[4].con.slots={1};unchanged();objects[4].con.slots={}
descriptors[path]=example('fixed_tracks');unchanged()
descriptors[path]=authored
for _,field in ipairs({'ulrPlacement','ulrTrackCount'})do
 fields[field].postConstructionModifiable=false;unchanged()
 fields[field].postConstructionModifiable=true
end
authored.menuCategory.categories[1].category='other_stations';unchanged()
authored.menuCategory=nil;unchanged()
local registered,caller=0,'StationGroupWindowContent'
local nativeBar={}
window.MaintenanceBar=function(params,tag)assert(tag=='prior');nativeBar.params=params;return nativeBar end
react.RegisterRecipe=function(name,fn)
 assert(name=='ULRStationMaintenanceActions')
 registered=registered+1
 return fn
end
react.getCurrentRecipeName=function()return caller end
scriptEnv.data()
local bar=window.MaintenanceBar
scriptEnv.data()
assert(registered==1 and bar==window.MaintenanceBar,'duplicate action installation')
local function bottom(expected)
 local params={entity=500,initialCalloutText='',maintenancePeriodText='Year'}
 assert(not recipe{entityId=500},'duplicate plugin button')
 local result=bar(params,'prior')
 assert(nativeBar.params==params)
 if not expected then
  assert(result==nativeBar or (result.children[1]==nativeBar and #result.children==1),'extra maintenance action')
  return
 end
 assert(result.orientation==1 and result.children[1]==nativeBar and #result.children==2)
 local controls=result.children[2].children
 assert(#controls==#expected)
 for i,id in ipairs(expected)do
  assert(#controls[i].primaryButtons==1)
  controls[i].primaryButtons[1].onClick()
  assert(actions[#actions]==id)
 end
end
bottom()
descriptors[path]=example('modular_tracks');bottom({4})
foreign[4]=true;bottom();foreign[4]=nil
objects[4].con.slots={1};bottom();objects[4].con.slots={}
objects[500].group.stations={c,c,b,104,a};bottom({2,3,4})
objects[500].group.stations={b}
caller='::StationGroupWindowContent';bottom({2})
caller=nil;bottom({2})
caller='VehicleWindowContent'
assert(bar({entity=500,initialCalloutText='',maintenancePeriodText='Year'},'prior')==nativeBar)
assert(bar({entity=500,initialCalloutText='maintenance'},'prior')==nativeBar)
assert(bar({entity=501,initialCalloutText='',maintenancePeriodText='Year'},'prior')==nativeBar)
objects[500].group.stations={};bottom()
print('PASS: native maintenance order, chained calls, single installation, deduplication, ownership, slots and fallback')
print('PASS: external modular station editing uses two modifiable profile controls and ULR membership. Fixed, foreign, slotted and unrelated stations remain native.')
local env={};assert(loadfile('content/gui/station_edit.res.lua','t',env))()
local res=env.data();assert(res.type=='react-plugin ::StationGroupEowExtensionPoint' and res.data.filePath=='mrnickert_ultimate_metro::/gui/station_edit.script@ULRStationEditPlugin' and res.data.order==-10)
print('PASS: slotless station button, existing/current IDs, grouped interchange, ownership, external isolation, native-editor delegation and plugin resource registration')
print('PASS: normal Surface/Elevated edit colours; native Underground/Interchange view; original actions/layers retained; idempotent and external-safe')
end
local ok,err=xpcall(main,debug.traceback)
if not ok then print(err);os.exit(1)end
