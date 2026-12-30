_ = function(key)return key end
local catalog=assert(loadfile("content/gui/catalog.lua"))()
local function def(name,year)
 return {resName=name,name=name,action="NATIVE_ACTION",availability={yearFrom=year or 0,yearTo=0},params={{key="unchanged"}}}
end
local depot1=def("::/depots/road/tram_depot/tram_depot.con",1900)
local depot2=def("::/depots/road/tram_depot/tram_depot.con",1940)
local depot3=def("::/depots/road/tram_depot/tram_depot.con",1980)
local station=def("mrnickert_ultimate_metro::/light_rail_station.con")
local example=def("ulr_contract_example::/kit_example.con")
local marked=def("future_author::/station.con")
local track=def("mrnickert_ultimate_metro::/lightrail_fenced.street_template")
local road=def("::/infrastructure/street/town/town_new_small.street_template")
local menus={ROAD={{{category="road_buildings"},{depot1,depot2,depot3}}},
 ROADS={{{category="roads_small"},{road,track}}},
 LIGHT_RAIL={{{category="ulr_stations"},{station,example,marked}}}}
local result=catalog.inject(menus)
assert(#result.LIGHT_RAIL==1,"single combined category: no depot/track/station tabs")
local all=result.LIGHT_RAIL[1][2]
assert(#all==7,"all depot eras, track, standard/example/future stations retained")
assert(all[1].availability.yearFrom==1900 and all[2].availability.yearFrom==1940 and all[3].availability.yearFrom==1980)
assert(all[4].resName==track.resName)
assert(#result.ROAD[1][2]==3,"native depots still in normal menu")
assert(#result.ROADS[1][2]==1 and result.ROADS[1][2][1]==road,"our track leaves normal road menu")
assert(all[4]~=track,"catalogue uses definition copies")
assert(all[4].params==track.params and track.action=="NATIVE_ACTION","native builder data preserved")
catalog.inject(result)
assert(#result.LIGHT_RAIL==1 and #result.LIGHT_RAIL[1][2]==7,"no duplication or loss on repeat, including third-party stations")
-- A dedicated Light Rail depot replaces only the catalogue copy.
local own=def('mrnickert_ultimate_metro::/depot.con',1940)
local neighbor=def('another_mod::/depot.con')
local rail={own,neighbor}
for _,stem in ipairs({'depot_rail','depot_third'})do
 for _,prefix in ipairs({'mrnickert_ultimate_metro::/','::/trainstation_mrnickert_ultimate_metro__/'})do
  rail[#rail+1]=def(prefix..stem..'.street_template')
 end
end
local integrated={ROAD={{{category='road_buildings'},{depot2,depot3}}},
 RAIL={{{category='rail_buildings'},rail}}}
for i=1,2 do
 catalog.inject(integrated)
 local list=integrated.LIGHT_RAIL[1][2]
 assert(#list==1 and list[1].resName==own.resName and list[1].params==own.params)
 assert(#integrated.RAIL[1][2]==1 and integrated.RAIL[1][2][1]==neighbor)
 local native=integrated.ROAD[1][2]
 assert(#native==2 and native[1]==depot2 and native[2]==depot3)
end
-- Tools are a UI clone of the native action, not another placement backend.
local tool=def('mrnickert_ultimate_metro::/ulr_rail_fence.edge')
tool.action='ACTION_TRACK_EDGE_DECORATION_TOOL';tool.resIndex=37
tool.modifier={native=true};tool.builderAudioRes={native=true}
tool.availability.extra='native';tool.availability.yearTo=2050
local foreign={{category='foreign-tools'},{{resName='foreign::/tool.edge'}}}
local ordinaryTool=def('::/native_other.edge')
local toolMenus={RAIL_TOOLS={{{category='rail_tools'},{tool,ordinaryTool}}},LIGHT_RAIL={foreign}}
catalog.inject(toolMenus)
local tools=toolMenus.LIGHT_RAIL[2]
assert(tools[1].category=='ulr_tools' and tools[1].name=='ULR_UI_TOOLS')
assert(tools[1].icon=='::/gui/construction/menu/menu_categories/category_upgrade.tga')
local clone=tools[2][1]
assert(clone~=tool and clone.availability~=tool.availability)
assert(clone.availability.yearFrom==1925 and tool.availability.yearFrom==0)
assert(clone.availability.yearTo==2050 and clone.availability.extra=='native')
for key,value in pairs(tool)do if key~='availability' then assert(clone[key]==value,'native tool field lost: '..key)end end
assert(#toolMenus.RAIL_TOOLS[1][2]==1 and toolMenus.RAIL_TOOLS[1][2][1]==ordinaryTool and toolMenus.LIGHT_RAIL[3]==foreign)
catalog.inject(toolMenus)
assert(#toolMenus.LIGHT_RAIL==3 and #toolMenus.LIGHT_RAIL[2][2]==1,'tool injection must be idempotent')
assert(toolMenus.RAIL_TOOLS[1][2][1]==ordinaryTool and tool.availability.yearFrom==0,'other tools and source definition remain intact')
tool.availability.yearFrom=1940
local later={RAIL_TOOLS={{{category='rail_tools'},{tool}}}}
catalog.inject(later);assert(later.LIGHT_RAIL[2][2][1].availability.yearFrom==1940)
for _,bad in ipairs({'action','resIndex','builderAudioRes'})do
 local invalid={};for key,value in pairs(tool)do invalid[key]=value end
 invalid[bad]=nil
 local m={RAIL_TOOLS={{{category='rail_tools'},{invalid}}}}
 catalog.inject(m)
 assert(#m.LIGHT_RAIL==1 and m.RAIL_TOOLS[1][2][1]==invalid,'invalid tool must stay native-only: '..bad)
end
-- Native edge-object definitions use an array of script parameters. Signals
-- from native/third-party Rail catalogues are aliases of those same actions.
local function signal(name,from,to,key)
 local item=def(name,from)
 item.action='ACTION_STREET_TERMINAL_BUILDER'
 item.availability.yearTo=to or 0
 item.params={{key=key or 'oneWay',values={'Yes','No'},defaultIndex=2},{key='undergroundMode',defaultIndex=1}}
 item.builderAudioRes={'native-audio'};item.icon={icon='native-icon'};item.hudIcons={native=true}
 return item
end
local early=signal('::/rail/path_signal.street_terminal',0,1950)
local modern=signal(early.resName,1950,0)
local french=signal('french_signals::/rail/path_signal.street_terminal',1900,0)
local bostrab=signal('german_bostrab::/fsig.street_terminal',1960,0,'bostrab_oneway')
local waypoint=signal('::/rail/waypoint.street_terminal',0,0,'undergroundMode')
local wrongAction=signal('foreign::/wrong.street_terminal',0,0);wrongAction.action='ACTION_OTHER'
local wrongCategory=signal('foreign::/road_terminal.street_terminal',0,0)
local empty=signal('',0,0)
tool.availability.yearFrom=0
local signalMenus={TRACKS={
 {{category='rail_tools'},{early,modern,french,tool,wrongAction,empty}},
 {{category='rail_signals'},{bostrab,waypoint}},
 {{category='unrelated_tools'},{wrongCategory}},
 {{category='rail_tools'},{early}}, -- repeated native source, same definition
}}
catalog.inject(signalMenus)
local definitions=signalMenus.LIGHT_RAIL[2][2]
assert(#definitions==5 and definitions[1].resName==tool.resName,'fence first, then four signal era/mod choices')
for _,source in ipairs({early,modern,french,bostrab})do
 local count=0
 for _,item in ipairs(definitions)do
  if item.resName==source.resName and item.availability.yearTo==source.availability.yearTo then
   count=count+1
   assert(item~=source and item.availability~=source.availability)
   assert(item.availability.yearFrom==math.max(1925,source.availability.yearFrom))
   for key,value in pairs(source)do if key~='availability'then assert(item[key]==value,'signal native field changed: '..key)end end
  end
 end
 assert(count==1,'signal must preserve era and deduplicate exact source')
end
assert(signalMenus.TRACKS[1][2][1]==early and signalMenus.TRACKS[1][2][2]==modern
 and signalMenus.TRACKS[2][2][1]==bostrab and signalMenus.TRACKS[2][2][2]==waypoint,'native Rail signals/waypoints remain')
assert(early.availability.yearFrom==0 and early.availability.yearTo==1950)
catalog.inject(signalMenus)
assert(#signalMenus.LIGHT_RAIL[2][2]==5,'reinjection must not lose signals or duplicate aliases')
local menu=assert(loadfile("content/station_menu.lua"))()
local first=menu.getMenuCategory(123)
local second=menu.getMenuCategory()
assert(first.categories[1].category=="ulr_stations" and first.categories[1].order==123)
assert(second.categories[1].order==1000 and first~=second and first.categories~=second.categories)
for _,bad in ipairs({-1,0.5,"100",math.huge}) do assert(not pcall(menu.getMenuCategory,bad)) end
local trackEnv={_=function(key)return key end}
assert(loadfile("content/lightrail_fenced.street_template.lua","t",trackEnv))()
local trackAvailability=trackEnv.data().availability
assert(trackAvailability.yearFrom==1925 and trackAvailability.yearTo==0)
for _,path in ipairs({"content/light_rail_station.con.lua",
 "examples/contract_station/content/example.con.lua",
 "examples/contract_station/content/kit_example.con.lua",
 "examples/multi_level/station.con.lua"}) do
 local descriptionEnv={_=function(key)return key end,require=function(name)
  if path=="content/light_rail_station.con.lua" and name=="mrnickert_ultimate_metro::/underground_levels.lua" then
   local levels=assert(loadfile("content/station_levels.lua"))()
   return assert(loadfile("content/underground_levels.lua","t",{require=function(module)
    assert(module=="mrnickert_ultimate_metro::/station_levels.lua");return levels
   end}))()
  end
  assert(name=="mrnickert_ultimate_metro::/station_menu.lua","construction must use lightweight menu helper")
  return menu
 end}
 assert(loadfile(path,"t",descriptionEnv))()
 local description=descriptionEnv.data()
 assert(description.menuCategory.categories[1].category=="ulr_stations",path)
 assert(description.availability.yearFrom==trackAvailability.yearFrom and description.availability.yearTo==trackAvailability.yearTo,"station availability must match modern tram track: "..path)
end
local files={"catalog.lua","ui_bridge.lua","additive_bar.lua","additive_construction.lua","additive_line_filter.lua","replacement.res.lua","replacement.script.lua","stations_category.res.lua","native_bar.lua","native_construction.lua","native_bar.css.lua","native_construction.css.lua"}
for _,file in ipairs(files)do assert(loadfile('content/gui/'..file),file)end
local calls={}
local env={pcall=pcall,tostring=tostring,log={message=function()end,warning=function()end},ug_require=function(path)
 assert(path=='mrnickert_ultimate_metro::/gui/additive_bar.lua' or path=='mrnickert_ultimate_metro::/gui/additive_construction.lua'
  or path=='mrnickert_ultimate_metro::/gui/additive_line_filter.lua')
 return {install=function()calls[#calls+1]=path;return true end}
end}
assert(loadfile('content/gui/replacement.script.lua','t',env))()
assert(#calls==0,'UI setup must be deferred until the engine setup callback')
env.data().doReplaceFn({ReplaceRecipe=function()error('Whole native recipes must not be replaced')end})
assert(#calls==3 and calls[3]=='mrnickert_ultimate_metro::/gui/additive_line_filter.lua')
dofile('tests/test_additive_ui.lua')
print('PASS: catalogue, availability, generated syntax and additive UI integration. Engine rendering still requires in-game testing.')
