"""Verify the shipped bar rules with the installed TF3 stylesheet parser."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
game = Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with zipfile.ZipFile(game / 'base/content/gui.zip') as archive:
    css = archive.read('gui/game_bar/game_bar.css.lua').decode()
    parser = archive.read('gui/main/stylesheetutil.lua')

states = ('tool-construction-menu-modules', 'tool-construction-menu-module-bulldozer')
assert "id='menu.construction.light_rail',categoryId='light_rail'" in (root/'content/gui/ui_bridge.lua').read_text(encoding='utf-8')
assert 'meta={id=param.id,' in (root/'content/gui/additive_bar.lua').read_text(encoding='utf-8')
for state in states:
    selector = f'#mainView!{state} #menu.construction.rail'
    assert selector in css
    rule = css.split(selector, 1)[1].split(']]', 1)[1]
    assert re.match(r',\s*\{\s*visibility\s*=\s*"transparent"\s*\}', rule)

# Shim only string extensions and table copy used by the native parser.
test = r'''
function string.split(s,sep)
 local fields={}
 for text in s:gmatch('[^'..sep..']+') do fields[#fields+1]=text end
 return fields
end
function string.strip(s)return (s:gsub('^%s+',''):gsub('%s+$',''))end
function string.ends(s,ending)return s:sub(-#ending)==ending end
function require(path)
 if path=='/scripts/table_util.tl' then
  return {copy=function(t)local c={} for k,v in pairs(t)do c[k]=v end return c end}
 end
 assert(path=='::/gui/main/stylesheetutil.lua',path)
 return dofile('stylesheetutil.lua')
end
dofile('content/gui/native_bar.css.lua')
local rules=data()
local native=require('::/gui/main/stylesheetutil.lua')
local function equal(a,b)
 if type(a)~='table' or type(b)~='table'then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
assert(#rules==2,'expected only two module editing rules')
local pending={['tool-construction-menu-modules']=true,['tool-construction-menu-module-bulldozer']=true}
for _,rule in ipairs(rules)do
 assert(#rule.levels==2)
 local ancestor,leaf=rule.levels[1],rule.levels[2]
 assert(ancestor.id=='mainView' and #ancestor.classList==1 and pending[ancestor.classList[1]])
 pending[ancestor.classList[1]]=nil
 assert(leaf.id=='menu.construction.light_rail','parsed selector must match the complete ULR button id')
 local reference={}
 native.makeAdder(reference)('#mainView!'..ancestor.classList[1]..' #menu.construction.rail',{visibility='transparent'})
 assert(reference[1].levels[2].id=='menu.construction.rail')
 reference[1].levels[2].id=leaf.id
 assert(equal(rule,reference[1]),'ULR rule differs from native rail rule beyond button ID')
 assert(rule.styleSheet.visibility=='transparent')
 for key in pairs(rule.styleSheet)do assert(key=='visibility')end
end
assert(not next(pending))
'''
with tempfile.TemporaryDirectory(prefix='ulr-bar-check-') as tmp:
    work = Path(tmp)
    for path in ('scripts/build_ui.py', 'artwork/light_rail_reference.png'):
        (work/path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root/path, work/path)
    (work/'content/gui').mkdir(parents=True)
    subprocess.run([sys.executable, 'scripts/build_ui.py', '--game', str(game)], cwd=work, check=True)
    for filename in ('native_bar.css.lua', 'native_construction.css.lua'):
        path = 'content/gui/' + filename
        assert (work/path).read_text(encoding='utf-8') == (root/path).read_text(encoding='utf-8'), path + ' differs from generated file'
    (work/'stylesheetutil.lua').write_bytes(parser)
    (work/'test.lua').write_text(test, encoding='utf-8')
    subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe', 'run', 'test.lua'], cwd=work, check=True)
print('PASS: generated ULR visibility rules match the two installed native edit states only.')
