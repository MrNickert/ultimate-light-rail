-- These are real adapter calls, including the installed foreign wrapper when present.
function _(key)return key end
local bridge=assert(loadfile('content/gui/ui_bridge.lua'))()
local source={buttonData={{id='menu.construction.road',gameCtx={}},{id='foreign.button'},{id='menu.construction.rail',gameCtx={}}},foreignOption={}}
local changed,added=bridge.addButton(source)
assert(added and #changed.buttonData==4 and #source.buttonData==3)
assert(changed.buttonData[3].id=='menu.construction.light_rail' and changed.buttonData[3].tab==nil)
assert(changed.foreignOption==source.foreignOption and changed.buttonData[2]==source.buttonData[2])
local unchanged,again=bridge.addButton(changed);assert(unchanged==changed and not again)
assert(bridge.findCategory({{id='foreign'},{id='light_rail'}},'light_rail')==2)
assert(bridge.findCategory({{id='light_rail'},{id='light_rail'}},'light_rail')==nil)
local function node(kind,...)
 local args=table.pack(...);local p=args[args.n] or {};p.kind=kind;return p
end
local function treeCount(tree,id)
 if type(tree)~='table'then return 0 end
 local count=tree.meta and tree.meta.id==id and 1 or 0
 for _,v in ipairs(tree.children or {})do count=count+treeCount(v,id)end
 if tree.content then count=count+treeCount(tree.content,id)end
 if tree.layout then count=count+treeCount(tree.layout,id)end
 return count
end
local undoPath='C:/Users/Public/mod.io/10640/mods/6432516/content/undo/undo_ui.script.lua'
local function runBarTest(order)
 local base={MainRadialMenu=function()end,GameBar=function()end}
 local registry={originalRecipeFn={},recipeReplace={}}
 local ids={[base.MainRadialMenu]=100,[base.GameBar]=115}
 local events,actions={},{}
 local groupMeta
 local react={GetRecipeId=function(fn)return ids[fn]end,GetRecipeName=function()return 'previous wrapper'end,
 RegisterRecipe=function(name,fn)return function(...)
  local args=table.pack(...)
  local start=1
  while start<args.n and type(args[start])=='table' do
   local param=args[start]
   if not (param.reference or param.is_react_ref_info or param.is_react_style_info) then break end
   start=start+1
  end
  -- TF3 applies meta to the recipe node and strips it before the callback.
  if name=='ULRAdditiveConstructionButtonGroup' then
   groupMeta=args[start].meta
   if groupMeta then
    local copy={}
    for k,v in pairs(args[start]) do if k~='meta' then copy[k]=v end end
    args[start]=copy
   end
  end
  return fn(table.unpack(args,start,args.n))
 end end,RegisterPluginRecipe=function(_,_,fn)return fn end,
 useNodeRef=function()return {get=function()end}end,ref=function(value)return {reference=value}end,
 useInputAction=function(action,fn)
  actions[action]=actions[action] or {}
  table.insert(actions[action],fn)
 end,iaForward=function(ref)return function()return ref end end,
 useState=function(value)return {old=function()return value end,set=function()end}end,
 onEvent=function(name,fn)events[name]=fn end,onStep=function()end,
 fireEvent=function()end}
 local builtin={type={Orientation={Horizontal=1},ImageViewScaling={AutoFit=1}}}
 for _,k in ipairs({'BoxLayout','ToolButton','Button','ImageView','Component','TextView'})do builtin[k]=function(...)return node(k,...)end end
 registry.originalRecipeFn[108]=function(...)
  local args=table.pack(...);local param=args[args.n]
  return {meta={id=param.id},reference=args[1]}
 end
 registry.originalRecipeFn[109]=function(...)
  local args=table.pack(...);local param=args[args.n];local children={}
  for _,b in ipairs(param.buttonData)do
   local ref={reference='original-button-reference'}
   local child=(registry.recipeReplace[108]or registry.originalRecipeFn[108])(ref,b)
   if b.id~='menu.construction.light_rail'then assert(child.reference==ref,'Native references must pass through unchanged')end
   children[#children+1]=child
  end
  return {children=children}
 end
 local imports={['::/gui/main/react.lua']=react,['::/gui/main/builtin.lua']=builtin,
 ['::/gui/game_bar/game_bar.tl']=base,
 ['mrnickert_ultimate_metro::/gui/native_bar.lua']=assert(loadfile('content/gui/native_bar.lua'))(),
 ['mrnickert_ultimate_metro::/gui/ui_bridge.lua']=bridge,
 ['::/gui/main/styleutil.tl']={makeStyle=function()return {}end},
 ['undo_tf3_test::/undo/locale.script.lua']={text=function(v)return v end},
 ['undo_tf3_test::/undo/bridge_ui_fix.script.lua']={install=function()end},
 ['::/gui/main/main_mod_button_area.tl']={MainModButtonAreaExtension={}}}
 local env=setmetatable({_react=registry,ug_require=function(path)assert(imports[path],path);return imports[path]end,
 api={gui={byId={setVisible=function()end},fireReactEvent=function()end},type={Vec4f={new=function()return {}end},Vec2i={new=function()return {}end}}}}, {__index=_G})
 local additive=assert(loadfile('content/gui/additive_bar.lua','t',env))()
 local function installForeign()
  if order=='native' then return end
  if order=='button' then
   local previous=registry.originalRecipeFn[108]
   registry.recipeReplace[108]=function(...)return previous(...)end
  elseif order=='generic' then
   local previous=registry.recipeReplace[109]or registry.originalRecipeFn[109]
   registry.recipeReplace[109]=function(...)return {children={previous(...),{meta={id='foreign-preserved'}}}}end
  else
   local foreign=assert(loadfile(undoPath,'t',env))();foreign.doReplace({})
  end
 end
 if order=='before'then assert(additive.install());installForeign()else installForeign();assert(additive.install())end
 local hook=registry.recipeReplace[109];assert(additive.install() and registry.recipeReplace[109]==hook,'Repeated setup must be idempotent')
 local routes=registry.recipeReplace[109]({buttonData={{id='menu.construction.road',gameCtx={}},{id='menu.construction.rail',gameCtx={}}}})
 assert(treeCount(routes,'menu.construction.light_rail')==1)
 assert(treeCount(routes,'menu.construction.road')==1 and treeCount(routes,'menu.construction.rail')==1)
 if order=='native' then
  assert(groupMeta.class=='ulr-routes-3' and routes.meta==nil)
  for n=3,11 do
   local buttons={}
   local names={'road','rail','water','air'}
   for i=1,n-1 do
    buttons[i]={id='menu.construction.'..(names[i] or 'custom'..i),gameCtx={},iaForward='select'..i}
   end
   actions={}
   local params={buttonData=buttons}
   local result=hook({is_react_ref_info=true,data='routes'},params)
   assert(params.meta==nil and result.meta==nil,'do not style the nested layout or mutate caller data')
   assert(result.kind=='BoxLayout' and result.orientation==1 and #result.children==1)
   if n<=10 then
    assert(groupMeta.class=='ulr-routes-'..n)
    for k in pairs(groupMeta)do assert(k=='class')end
   else assert(groupMeta==nil,'unsupported size must preserve prior styling') end
   assert(#buttons==n-1 and treeCount(result,'menu.construction.light_rail')==1)
   local children=result.children[1].children
   assert(#children==n and children[2].children[1].meta.id=='menu.construction.light_rail')
   assert(children[2].children[1].content.path=='mrnickert_ultimate_metro::/gui/light_rail.tga')
   assert(#actions.ACTION_CLICK==1)
   for i,button in ipairs(buttons)do
    assert(children[i==1 and 1 or i+1].meta.id==button.id)
    local inputs=actions[button.iaForward]
    assert(#inputs==1 and inputs[1]()==actions.select1[1](),'forward native inputs to the same group')
    assert(inputs[1]()~=actions.ACTION_CLICK[1](),'click must target the ULR button')
   end
  end
  local meta={class='foreign',disableFocusableRecursive=true}
  local params={buttonData=source.buttonData,meta=meta}
  hook(params)
  assert(groupMeta.class=='foreign, ulr-routes-4' and groupMeta.disableFocusableRecursive)
  assert(params.meta==meta and meta.class=='foreign')
  local style={is_react_style_info=true,data={class='custom'}}
  local ref={is_react_ref_info=true,data='routes'}
  for _,args in ipairs({{style,ref,source},{ref,style,source}}) do
   assert(treeCount(hook(table.unpack(args)),'menu.construction.light_rail')==1)
   assert(groupMeta==nil,'explicit style must be preserved')
  end
  local bulldozer={class='bulldozer-group',disableFocusableRecursive=true}
  hook({buttonData={{id='menu.bulldozer'}},meta=bulldozer})
  assert(groupMeta.class=='bulldozer-group' and groupMeta.disableFocusableRecursive)
  for _,buttons in ipairs({{},{{id='menu.bulldozer'}},{{id='menu.construction.road'}},
    {{id='menu.construction.rail'}},changed.buttonData})do
   local result=hook({buttonData=buttons})
   assert(groupMeta==nil and #result.children[1].children==#buttons,'only style newly extended groups')
  end
 elseif order=='generic' or order=='button' then
  assert(groupMeta==nil,'cannot assume native geometry behind a foreign wrapper')
  if order=='generic' then assert(treeCount(routes,'foreign-preserved')==1) end
 else
  local bulldozer=registry.recipeReplace[109]({buttonData={{id='menu.bulldozer'}}})
  for _,id in ipairs({'undo','redo','clear'})do assert(treeCount(bulldozer,'undo-tf3-button-'..id)==1,'Foreign Undo controls must remain visible')end
 end
 assert(registry.recipeReplace[115]==nil,'GameBar itself must remain untouched')
end
runBarTest('native')
runBarTest('button')
runBarTest('generic')
print('PASS: route class scope and size, native button order, click and forwarded inputs, foreign wrappers')
local f=io.open(undoPath,'r')
if f then f:close();runBarTest('before');runBarTest('after');print('PASS: installed Undo wrapper + additive Light Rail, both setup orders, including Undo/Redo/Clear and native reference forwarding')
else print('SKIP: optional installed Undo integration fixture unavailable')end
-- The shared catalogue adapter works with native and replacement windows.
local events={};local fired
local originalMenus={ROAD={{{category='native'},{{resName='native-road'}}}},ROADS={{{category='tracks'},{{resName='mrnickert_ultimate_metro::/lightrail_fenced.street_template'}}}},LIGHT_RAIL={{{category='ulr_stations'},{{resName='mrnickert_ultimate_metro::/light_rail_station.con'}}}}}
local nativeTool={resName='mrnickert_ultimate_metro::/ulr_rail_fence.edge',action='ACTION_TRACK_EDGE_DECORATION_TOOL',resIndex=51,
 availability={yearFrom=0,yearTo=0},params={native=true},modifier={native=true},builderAudioRes={native=true}}
originalMenus.RAIL_TOOLS={{{category='rail_tools'},{nativeTool}}}
local nativeSignal={resName='::/native/path_signal.street_terminal',action='ACTION_STREET_TERMINAL_BUILDER',
 availability={yearFrom=0,yearTo=1950},params={{key='oneWay',defaultIndex=2}},builderAudioRes={'native-signal'}}
originalMenus.TRACKS={{{category='rail_signals'},{nativeSignal}}}
local getMenus=function()return originalMenus end
local util={getMenuCategories=getMenus}
local slots,index
local nativeState=function(generate)
 index=index+1
 if not slots[index] then
  local value=generate()
  slots[index]={old=function()return value end}
 end
 return slots[index]
end
local react={useStateLazy=nativeState,
 onEvent=function(name,fn)events[name]=fn end,fireEvent=function(_,name,p)fired={name=name,params=p}end}
local category=function(id)return {id=id,getSublists=function()return {}end}end
local function render(ctx,window)
 slots,index,events=ctx.slots,0,{}
 return window(ctx)
end
local function window(ctx)
 react.useStateLazy(function()return false end)
 ctx.categories=react.useStateLazy(function()
  local menus=util.getMenuCategories({})
  if ctx.fail then error('intentional catalogue initialization failure') end
  assert(#menus.ROADS[1][2]==0,'ULR track must be moved out of the regular catalogue')
  return {category('road'),category('rail'),{id='module-bulldozer',definition={}},category('foreign-category')}
 end):old()
 return 'native-result',nil,23
end
local env=setmetatable({ug_require=function(path)
 if path=='::/gui/main/react.lua'then return react end
 if path=='::/gui/construction/construction_react_util.tl'then return util end
 if path=='mrnickert_ultimate_metro::/gui/ui_bridge.lua'then return bridge end
 if path=='mrnickert_ultimate_metro::/gui/catalog.lua'then return assert(loadfile('content/gui/catalog.lua'))()end
 error(path)
end},{__index=_G})
local adapter=assert(loadfile('content/gui/additive_construction.lua','t',env))()
assert(adapter.install())
local hook=react.useStateLazy
assert(adapter.install() and react.useStateLazy==hook)

-- The replacement has its own callback and lazy-state order. No native recipe
-- is mounted, and the adapter never looks up either callback in a registry.
local function replacement(ctx)
 react.useStateLazy(function()return 'replacement state' end)
 local a,b,c=window(ctx)
 ctx.foreignDecoration='preserved'
 return a,b,c
end
for _,activeWindow in ipairs({window,replacement}) do
 local ctx={slots={}}
 local a,b,c=render(ctx,activeWindow)
 assert(a=='native-result' and b==nil and c==23)
 assert(#ctx.categories==5 and ctx.categories[4].id=='foreign-category')
 local tabs=ctx.categories[5].getSublists()
 assert(#tabs==3 and tabs[1].isSearchTab and tabs[2].tabId=='menu.construction.light_rail.ulr_all'
  and tabs[3].tabId=='menu.construction.light_rail.ulr_tools','search/all/tools stable native tabs')
 local tool=tabs[3].getDefinitions()[1]
 local signal=tabs[3].getDefinitions()[2]
 assert(#tabs[3].getDefinitions()==2 and signal.resName==nativeSignal.resName and signal.params==nativeSignal.params
  and signal.action==nativeSignal.action and signal.builderAudioRes==nativeSignal.builderAudioRes
  and signal.availability.yearFrom==1925 and signal.availability.yearTo==1950)
 assert(tool.resIndex==51 and tool.action==nativeTool.action and tool.params==nativeTool.params
  and tool.modifier==nativeTool.modifier and tool.builderAudioRes==nativeTool.builderAudioRes)
 assert(tool.availability.yearFrom==1925 and nativeTool.availability.yearFrom==0)
 local found,foundSignal=false,false
 for _,definition in ipairs(tabs[1].getDefinitions())do
  if definition==tool then found=true end
  if definition==signal then foundSignal=true end
 end
 assert(found and foundSignal,'native search must include fence and signal definitions from Tools tab')
 if activeWindow==replacement then assert(ctx.foreignDecoration=='preserved') end
 events.ulrConstructionOpenCategory(nil,{categoryId='light_rail'})
 assert(fired.name=='constructionMenuSetTab' and fired.params.tabIndex==5)
 events.constructionMenuCategoryEmpty(nil,{index=5,empty=true})
 assert(fired.name=='ulrConstructionCategoryAvailability' and fired.params.empty)
 table.insert(ctx.categories,1,category('another-foreign-category'))
 local previous=ctx.categories
 render(ctx,activeWindow)
 assert(ctx.categories==previous and #ctx.categories==6,'Cached renders must not insert a second tab')
 events.ulrConstructionOpenCategory(nil,{categoryId='light_rail'})
 assert(fired.params.tabIndex==6,'Named routing must follow category insertion by other mods')
end

assert(originalMenus.ROADS[1][2][1].resName=='mrnickert_ultimate_metro::/lightrail_fenced.street_template')
assert(originalMenus.RAIL_TOOLS[1][2][1]==nativeTool,'original native Rail Tools entry remains intact')
assert(originalMenus.TRACKS[1][2][1]==nativeSignal and nativeSignal.availability.yearFrom==0,'native Rail signal remains intact')
assert(util.getMenuCategories==getMenus,'Catalogue helper restored after success')
assert(not pcall(render,{slots={},fail=true},replacement))
assert(util.getMenuCategories==getMenus,'Catalogue helper restored after errors')

local unrelated={category('road'),category('rail')}
render({slots={}},function()
 assert(react.useStateLazy(function()return unrelated end):old()==unrelated)
 assert(react.useStateLazy(function()return 42 end):old()==42)
end)
assert(#unrelated==2 and next(events)==nil,'Unrelated state is ignored even if it resembles categories')
print('PASS: native and replacement windows, cached renders, foreign category preservation, named routing and scoped catalogue restoration')
