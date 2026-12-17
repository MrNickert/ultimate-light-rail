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
    assert 'createProposalReplaceConstruction(paramState:old().entity, modifiedParams as table)' in update
    assert 'makeWorldBuildProposalCmd(proposal, nil, false, true)' in update, 'Native editing must retain error checks'
    entity = archive.read('gui/entity_window/entity_window_util.tl').decode()
    assert 'if param.postConstructionModifiable then' in entity
    station_window = archive.read('gui/entity_window/station_group/station_group.tl').decode()
    assert '#construction.slots > 0' in station_window, 'Recheck native station-window button gate'
    assert 'usePlugins(station_group_eow.StationGroupEowExtensionPoint' in station_window

lua = r'''
local function convertScriptParamToMenuParam(p)return p end
__FILTER__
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
for name,count in pairs({['configurable_light_rail_station.con.lua']=14,['light_rail_station.con.lua']=9,['underground_interchange.con.lua']=10})do
 local desc=resource(name)
 local editable=filter(desc.params,true)
 assert(#editable==count,name..': editable parameters missing')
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
    path.write_text(lua.replace('__FILTER__', body), encoding='utf-8')
    subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe', 'run', str(path)], cwd=root, check=True)
subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe', 'run', 'tests/test_station_edit_button.lua'], cwd=root, check=True)
