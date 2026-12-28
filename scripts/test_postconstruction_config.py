"""Check ULR descriptions against TF3's installed editing contract."""
from pathlib import Path
import subprocess, tempfile, zipfile

root = Path(__file__).resolve().parents[1]
game = Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with zipfile.ZipFile(game / 'base/content/gui.zip') as archive:
    source = archive.read('gui/construction/construction_react_util.tl').decode()
    start = source.index('function construction_react_util.convertScriptParamsToMenuParams(')
    body = source[start:source.index('\nend', start) + 4]
    body = body.replace(body.splitlines()[0], 'local function filter(descParams, filterByPostconstructionModifiable)')
    body = body.replace('local params : {ConstructionMenuParam} = {}', 'local params = {}')
    update = archive.read('gui/construction/construction.tl').decode()
    # Exercise the actual editor defaulting loop, including saves predating these options.
    util = archive.read('gui/main/script_param_util.tl').decode()
    start = util.index('script_param_util.getScriptParamDefaultValue = function(')
    defaults = util[start:util.index('\nend',start)+4]
    defaults = defaults.replace(defaults.splitlines()[0], 'scriptParamUtil.getScriptParamDefaultValue = function(numbers,defaultIndex)')
    start = update.index('local values : {string : number} = {}', update.index('local conParams = constructionComp.params as table'))
    values = update[start:update.index('return {', start)].replace(' : {string : number}', '').replace('val as number','val')
    assert 'local result = p.checkEnabledFn(currentValuesState:old())' in update
    assert 'return fn(v.checkEnabledScript.params, params2)' in source
    assert 'values = p.values,' in update and 'scriptParamUtil.buildScriptParamCompSimple({' in update
    assert 'react.onEvent("constructionMenuQuit"' in update
    assert 'gui/builtin/window/icons/symbol_close_18@2x.tga' in archive.namelist()
    assert 'gui/builtin/window/icons/symbol_close_18.tga' in update
    assert 'Button!fake-builtin-window-close-button' in archive.read('gui/main/builtin.css.lua').decode()
    assert 'gui_react_util.makeHorizontalSpacer = function()' in archive.read('gui/main/gui_react_util.tl').decode()
    assert 'local value = getValueOfIndex1(scriptParam, index)' in util
    start = util.index('local getValueOfIndex1 = function(')
    map_value = util[start:util.index('\nend',start)+4]
    map_value = map_value.replace(map_value.splitlines()[0], 'local getValueOfIndex1 = function(scriptParam,index)')
    assert 'if vertical == nil then' in util and 'return script_param_util.wrap(scriptParam.name, vertical, right' in util
    assert 'createProposalReplaceConstruction(paramState:old().entity, modifiedParams as table)' in update
    assert 'makeWorldBuildProposalCmd(proposal, nil, false, true)' in update, 'Native editing must retain error checks'
    entity = archive.read('gui/entity_window/entity_window_util.tl').decode()
    station_window = archive.read('gui/entity_window/station_group/station_group.tl').decode()
    if 'if param.postConstructionModifiable then' not in entity:
        # Newer TF3 moves the check to a shared helper used by both callers.
        util = archive.read('gui/construction/construction_util.tl').decode()
        check = util[util.index('construction_util.isConstructionModifiable = function'):]
        assert 'if param.postConstructionModifiable then' in check[:check.index('\nend')]
        assert 'return construction_util.isConstructionModifiable(entity)' in entity
        assert 'isModifiable = construction_util.isConstructionModifiable(constructionEntity)' in station_window
    assert '#construction.slots > 0' in station_window, 'Recheck native station-window button gate'
    assert 'usePlugins(station_group_eow.StationGroupEowExtensionPoint' in station_window

lua = r'''
local function convertScriptParamToMenuParam(p)return p end
__FILTER__
local scriptParamUtil={}
__DEFAULTS__
__MAP_VALUE__
local function restore(menuParams,conParams)
 __VALUES__
 return values
end
local cache={}
function require(name)
 local path=assert(name:match('^mrnickert_ultimate_metro::/(.+)$'))
 if not cache[path]then cache[path]=assert(loadfile('content/'..path))()end
 return cache[path]
end
local function resource(path)
 local env=setmetatable({_ = function(k)return k end},{__index=_G})
 assert(loadfile('content/'..path,'t',env))();return env.data()
end
for name,count in pairs({['configurable_light_rail_station.con.lua']=17,['light_rail_station.con.lua']=9,['underground_interchange.con.lua']=11,
 ['cargo_light_rail_station.con.lua']=15,['combi_light_rail_station.con.lua']=20})do
 local desc=resource(name)
 if name=='configurable_light_rail_station.con.lua' then
  for i,key in ipairs({'placement','stationType','ulrTrackCount','ulrConnectionFixed','ulrConnectionsFour',
   'ulrConnectionsSix','ulrIsland','platformLength','ulrHall','ulrCanopy','fence','turnback','depth',
   'ulrPlatformAccess','ulrUndergroundAngle','ulrStreetAlignment','ulrPowerSupply'})do
   assert(desc.params[i].key==key,'Changed menu order at '..key)
  end
 end
 local editable=filter(desc.params,true)
 assert(#editable==count,name..': editable parameters missing')
 if name~='light_rail_station.con.lua' then
  assert(editable[count].key=='ulrPowerSupply' and not editable[count].checkEnabledScript)
  assert(restore(editable,{}).ulrPowerSupply==1)
  assert(restore(editable,{ulrPowerSupply=2}).ulrPowerSupply==2)
 end
 if name=='configurable_light_rail_station.con.lua' then
  for _,saved in ipairs({{}, {placement=2,stationType=2}, {placement=2,stationType=1},
    {placement=1,stationType=2}, {placement=3,stationType=2}, {ulrHall=2,ulrCanopy=2,platformLength=5},
    {ulrPowerSupply=2}, {ulrPowerSupply=2,ulrIsland=2}, {ulrPowerSupply=2,ulrTrackCount=3}}) do
   local current=restore(editable,saved)
   assert(current.platformLength==(saved.platformLength or 3))
   assert(current.ulrPowerSupply==(saved.ulrPowerSupply or 1))
   assert(editable[8].values[5]=='120 m' and getValueOfIndex1(editable[8],5)==5)
   for _,i in ipairs({9,10})do
    local row=editable[i]
    assert(current[row.key]==(saved[row.key] or 1))
    local ref=row.checkEnabledScript
    local file,fn=ref.fileName:match('::/(.-)@(.+)$')
    local expected=current.placement==2 and (i==10 or current.stationType==2)
    assert(resource(file..'.lua')[fn](ref.params,current)==(expected and 'Enabled' or 'Hidden'))
   end
  end
  print('PASS: native parameter hydration and both visibility callbacks for missing and saved controls')
 end
 for i,p in ipairs(desc.params)do
  assert(p.postConstructionModifiable==true and editable[i]==p)
  assert(p.defaultIndex>=1 and p.defaultIndex<=#p.values)
 end
 print('PASS: '..name..' exposes '..count..' existing settings through native editing')
end
local external={key='external',values={'fixed'},defaultIndex=1}
assert(#filter({external},true)==0 and external.postConstructionModifiable==nil)
assert(#filter({external},false)==1)
for _,name in ipairs({'through_station.con.lua','twin_terminus.con.lua','underground_terminus.con.lua','underground_interchange_four_test.con.lua'})do
 assert(#filter(resource(name).params or {},true)==0,'Unrelated resource modified: '..name)
end
local checks=resource('station_menu.script.lua')
assert(checks.checkPlatformAccessFn({},{placement=2,stationType=1})=='Enabled')
assert(checks.checkPlatformAccessFn({},{placement=3,stationType=1})=='Hidden')
assert(checks.checkTurnbackFn({},{stationType=2})=='Disabled')
print('PASS: external parameters stay opt-in, conditional controls retained; native replacement keeps ignoreErrors=false')
'''
with tempfile.TemporaryDirectory(prefix='ulr-reconfiguration-') as tmp:
    path = Path(tmp) / 'test.lua'
    path.write_text(lua.replace('__FILTER__', body).replace('__DEFAULTS__',defaults).replace('__VALUES__',values)
                    .replace('__MAP_VALUE__',map_value), encoding='utf-8')
    subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe', 'run', str(path)], cwd=root, check=True)
subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe', 'run', 'tests/test_station_edit_button.lua'], cwd=root, check=True)
