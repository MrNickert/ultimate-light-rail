"""Verify the shipped bar rules with the installed TF3 stylesheet parser."""
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
game = Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with zipfile.ZipFile(game / 'base/content/gui.zip') as archive:
    css = archive.read('gui/game_bar/game_bar.css.lua').decode()
    parser = archive.read('gui/main/stylesheetutil.lua')
    bar = archive.read('gui/game_bar/game_bar.tl').decode()
    setup = archive.read('gui/main/game.tl').decode()
    # Normal play and sandbox use the same routes. Sandbox adds separate
    # builder buttons, leaving both separator gaps next to routes intact.
    for flag in ('hasLineVehicleManager', 'hasInfrastructures'):
        assert re.search(rf'{flag}\s*=\s*not params.isMapEditor,', setup)
    assert 'hasTownBuilder = params.isMapEditor or params.isSandboxMode' in setup
    upper = bar.split('class = "upper-layout"', 1)[1].split('react.ref(roadsWarehousesGroupRef)', 1)[0]
    assert re.search(r'hasLineVehicleManager and builtin.Component\{ meta = \{ class = "separator"', upper)
    assert re.search(r'buttonData = routesGroup \}\) or nil,\s*param.hasInfrastructures and builtin.Component\{ meta = \{ class = "separator"', upper)
    assert re.findall(r'\bConstructionToolButtonGroup\(react.ref\((\w+)\)', bar) == [
        'routesGroupRef', 'roadsWarehousesGroupRef', 'perksLandscapeGroupRef', 'builderGroupRef', 'bulldozerGroupRef']
    routes = bar.split('local routesGroup :', 1)[1].split('forwardInputActionToGroup(', 1)[0]
    assert re.findall(r'id = "menu.construction.(\w+)"', routes) == ['road', 'rail', 'water', 'air']
    icons = re.findall(r'iconPath = "::/([^"]+)\.tga"', routes)
    assert len(icons) == 4
    for icon in icons:
        assert struct.unpack_from('<HH', archive.read(icon+'@2x.tga'), 12) == (60, 60)
    assert struct.unpack_from('<HH', (root/'content/gui/light_rail.tga').read_bytes(), 12) == (30, 30)
    assert re.search(r'R::GameBarMenuMiddle !upper-layout,[^{}]+\{[^}]+\}\s*,\s*innerSpacing = \{ 25, 0 \}', css)
    assert re.search(r'R::ConstructionToolButtonGroup > BoxLayout,[^{}]+\{\s*innerSpacing = \{ 10, 0 \}', css)
    assert re.search(r'R::GameBarMenuMiddle !upper-layout ToolButton,[^{}]+\{\s*padding = \{ 6, 6, 6, 6 \}', css)
    group = bar.split('react.RegisterRecipe("ConstructionToolButtonGroup"', 1)[1].split('local record MapEditor', 1)[0]
    assert 'return builtin.BoxLayout{' in group and 'orientation = builtin.type.Orientation.Horizontal' in group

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
-- Parse each expected selector with TF3's own combinator semantics.
-- This models logical widths only. C++ sizing and clipping need a game check.
local visibility={}
local widths={}
for _,rule in ipairs(rules)do
 if rule.styleSheet.visibility then
  visibility[#visibility+1]=rule
 else
  widths[#widths+1]=rule
 end
end
assert(#visibility==2 and #widths==16)
local function take(selector)
 local parsed={}
 native.makeAdder(parsed)(selector,{})
 for i,rule in ipairs(widths) do
  if equal(rule.levels,parsed[1].levels) then return table.remove(widths,i).styleSheet end
 end
 error('missing width rule '..selector)
end
for n=3,10 do
 local group='R::ULRAdditiveConstructionButtonGroup!ulr-routes-'..n
 local outer=take(group)
 local inner=take(group..' > BoxLayout > R::ConstructionToolButtonGroup > BoxLayout')
 local margin,gap=outer.margin,inner.innerSpacing[1]
 assert(equal(inner,{innerSpacing={gap,0}}) and equal(outer,{margin={0,margin[2],0,margin[4]}}))
 assert(gap>=5 and gap<10 and gap%1==0)
 assert(math.abs(margin[2]-margin[4])<=1)
 for _,side in ipairs({margin[2],margin[4]})do assert(side<0 and 25+side>=4 and side%1==0)end
 local button=30+2*6
 local original=(n-1)*button+(n-2)*10+2*25
 local modified=n*button+(n-1)*gap+2*25+margin[2]+margin[4]
 assert(original==modified,'changed width for '..n..' buttons')
 -- The native 1.1x hover/checked animation must leave both edges
 -- inside the adjacent separators, even with neighbouring buttons enlarged.
 local growth=button*.1/2
 assert(25+margin[4]>growth and 25+margin[2]>growth and gap>2*growth)
 if n==5 then assert(original==248 and gap==5 and margin[2]==-16 and margin[4]==-16) end
end
assert(not next(widths))
local pending={['tool-construction-menu-modules']=true,['tool-construction-menu-module-bulldozer']=true}
for _,rule in ipairs(visibility)do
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
print('PASS: two native edit states, scoped selectors and equal logical widths for 3-10 route buttons.')
