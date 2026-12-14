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
local components={STATION_GROUP='group',CONSTRUCTION='con'}
api={type={ComponentType=components,LayerConfig={new=function()return{}end}},gui={genericRep={find=function()return 1 end,get=function()return{data={native=true}}end}},engine={
 getComponent=function(id,kind)return objects[id]and objects[id][kind]end,
 system={streetConnectorSystem={getConstructionEntityForSubconstruction=function(id)return objects[id]and objects[id].owner or -1 end}},
 util={getEntityName=function(id)return 'station '..id end},
},res={constructionRep={find=function(name)for i,n in ipairs(resourceNames)do if n==name then return i end end;return -1 end,get=function(i)return descriptors[resourceNames[i]]end}}}
local react={RegisterPluginRecipe=function(point,name,fn)assert(point==extension and name=='ULRStationEditPlugin');recipe=fn;return fn end,
 useNodeRef=function()return{}end,ref=function(v)return v end}
local window={ActionButtonBar=function(ref,p)assert(ref);return p end,
 makeConfigureOnClickFunction=function(id)return function()actions[#actions+1]=id end end}
function ug_require(name)
 if name=='::/gui/main/react.lua'then return react end
 if name=='::/gui/main/builtin.lua'then return{BoxLayout=function(p)return p end,type={Orientation={Vertical=1}}}end
 if name=='::/gui/main/engine_react_util.tl'then return{useStepState=function(fn)local v=fn();return{old=function()return v end}end}end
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
scriptEnv.data();assert(constructionUtil.getActionParams==wrapper,'Install wrapper only once')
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
local function example(kind)
 local env=setmetatable({},{__index=_G})
 env.require=function(name)
  local file=assert(name:match('^mrnickert_ultimate_metro::/([%w_]+%.lua)$'))
  return assert(loadfile('content/'..file,'t',env))()
 end
 assert(loadfile('examples/'..kind..'/station.con.lua','t',env))()
 return env.data()
end
local path='external_author::/nested/stations/modular.con'
objects[4]={con={fileName=path,slots={},params={ulrPlacement=1,ulrTrackCount=4}}}
objects[104]={owner=4}
objects[500].group.stations={104}
resourceNames[#resourceNames+1]=path
local authored=example('modular_tracks')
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
print('PASS: external modular station editing uses two modifiable profile controls and ULR membership. Fixed, foreign, slotted and unrelated stations remain native.')
local env={};assert(loadfile('content/gui/station_edit.res.lua','t',env))()
local res=env.data();assert(res.type=='react-plugin ::StationGroupEowExtensionPoint' and res.data.filePath=='mrnickert_ultimate_metro::/gui/station_edit.script@ULRStationEditPlugin' and res.data.order==-10)
print('PASS: slotless station button, existing/current IDs, grouped interchange, ownership, external isolation, native-editor delegation and plugin resource registration')
print('PASS: normal Surface/Elevated edit colours; native Underground/Interchange view; original actions/layers retained; idempotent and external-safe')
end
local ok,err=xpcall(main,debug.traceback)
if not ok then print(err);os.exit(1)end
