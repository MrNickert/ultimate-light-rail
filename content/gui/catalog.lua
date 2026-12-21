-- GUI definitions only. Never change engine resources, station data or routes.
local M={}
local core="mrnickert_ultimate_metro::/"
local thirdRail=core.."ulr_third_rail.street_template"
local single=core.."ulr_third_rail_single.street_template"
local mirror=core.."ulr_third_rail_mirror.street_template"
local gap=core.."ulr_third_rail_gap.street_template"
local hybrid=core.."ulr_third_rail_hybrid.street_template"
local overhead=core.."ulr_light_rail.street_template"
local thirdRailModule="::/trainstation_mrnickert_ultimate_metro__/ulr_third_rail.street_template"
local singleModule="::/trainstation_mrnickert_ultimate_metro__/ulr_third_rail_single.street_template"
local mirrorModule="::/trainstation_mrnickert_ultimate_metro__/ulr_third_rail_mirror.street_template"
local gapModule="::/trainstation_mrnickert_ultimate_metro__/ulr_third_rail_gap.street_template"
local hybridModule="::/trainstation_mrnickert_ultimate_metro__/ulr_third_rail_hybrid.street_template"
local function modifierTool(source,target,icon,name,description)
 local tool={}
 for key,value in pairs(source)do tool[key]=value end
 -- TF3 keys the selected item by resName. Each tool uses its own icon resource
 -- as the UI identity, then the adapter supplies the real template to TF3.
 tool.resName=core.."ui/"..icon..".tga"
 tool.ulrModifierTarget=target
 tool.icon={icon=tool.resName}
 tool.previewIcon={icon=core.."ui/"..icon.."_preview.tga"}
 tool.name=name
 tool.description=description.." Test only on ULR Light Rail Track. This tool can also replace vanilla tracks."
 tool.params={}
 for _,row in ipairs(source.params or {})do
  if row.key=="undergroundMode"then tool.params[#tool.params+1]=row end
 end
 if target==thirdRail then
  tool.params[#tool.params+1]={
   key="ulrThirdRailSide",group="ulrThirdRail",name="",values={"","","","",""},numbers={1,2,3,4,5},defaultIndex=1,
   uiType=api.type.enum.ScriptParamType.Button,location=api.type.enum.ScriptParamLocation.Toolbar,
   yearFrom=0,yearTo=0,resetOnDefinitionChange=true,resetOnCategoryChange=true,resetOnMenuClose=true,
   checkEnabledFn=function()return "Hidden"end,
  }
 end
 return tool
end
-- New placements use catalogue defaults. Configure derives missing save
-- values from the original construction descriptor, where both stay off.
local function passengerDefaults(params)
 local rows={}
 for i,row in ipairs(params)do
  if row.key=="ulrHall" or row.key=="ulrCanopy"then
   local copy={}
   for k,v in pairs(row)do copy[k]=v end
   copy.defaultIndex=2
   rows[i]=copy
  else rows[i]=row end
 end
 return rows
end
local function kind(def,category,menu)
 local name=def.resName or ""
 if name==thirdRail or (name==core.."ui/ulr_third_rail.tga" and def.ulrModifierTarget==thirdRail) then
  if def.ulrThirdRailModifier and def.action=="ACTION_TRACK_BUILDER_UPGRADER" then return "modifier" end
  return nil
 end
 if name==core.."ulr_rail_fence.edge" then
  if def.action=="ACTION_TRACK_EDGE_DECORATION_TOOL" and type(def.resIndex)=="number"
   and def.resIndex>=0 and def.resIndex%1==0 and type(def.builderAudioRes)=="table" then return "tool" end
  return nil
 end
 if (menu=="TRACKS"or menu=="RAIL")and(category=="rail_tools"or category=="rail_signals")
  and def.action=="ACTION_STREET_TERMINAL_BUILDER"and type(name)=="string"and name~=""then
  for _,param in ipairs(type(def.params)=="table"and def.params or{})do
   local key=type(param)=="table"and param.key
   if type(key)=="string"then
    key=key:lower()
    if key=="oneway"or key:match("_oneway$")then return "signal"end
   end
  end
 end
 if name:find("/depots/road/tram_depot/tram_depot.con",1,true) then return "depot" end
 if name==core.."lightrail_fenced.street_template" or name==core.."ulr_light_rail.street_template" then return "track" end
 if category=="ulr_stations" or category=="ulr_all" then return "station" end
end
function M.inject(menus)
 local buckets={depot={},track={},station={},tool={},modifier={},signal={}}
 local seen={depot={},track={},station={},tool={},modifier={},signal={}}
 for menu,categories in pairs(menus) do
  for _,entry in ipairs(categories) do
   local kept={}
   for _,def in ipairs(entry[2]) do
    local retired=def.resName==core.."ulr_double_rail_test.con" or def.resName==mirror or def.resName==mirrorModule
     or def.resName==single or def.resName==singleModule
     or def.resName==gap or def.resName==gapModule or def.resName==hybrid or def.resName==hybridModule
     or (entry[1].category=="modules_tracks" and def.resName==thirdRailModule)
    local k=not retired and kind(def,entry[1].category,menu)or nil
    if k then
     local a=def.availability or {}
     local id=(def.resName or "").."|"..tostring(def.templateIndex or "").."|"..tostring(a.yearFrom or "").."|"..tostring(a.yearTo or "")
     if k=="tool"then id=def.resName.."|"..tostring(def.resIndex).."|"..def.action end
     if not seen[k][id] then
      seen[k][id]=true
      local clone={};for field,value in pairs(def) do clone[field]=value end
      if def.resName==core.."configurable_light_rail_station.con" and type(def.params)=="table"then
       clone.params=passengerDefaults(def.params)
      end
      if k=="tool"or k=="signal"then
       -- UI-only availability: do not make Light Rail appear before 1925.
       -- Keep the native definition/resource untouched; change only this UI copy.
       clone.availability={};for field,value in pairs(a)do clone.availability[field]=value end
       clone.availability.yearFrom=math.max(tonumber(a.yearFrom)or 0,1925)
      end
      buckets[k][#buckets[k]+1]=clone
     end
    end
    -- Move only the validated own fence out of Rail Tools after cloning it.
    -- Native depots and unrelated or incompatible tools retain their entries.
    -- Never expose the test template as a build choice, even without the adapter.
    if not retired and def.resName~=thirdRail and (not k or k=="depot"or k=="signal"or(k=="tool"and entry[1].category~="rail_tools"))then kept[#kept+1]=def end
   end
   entry[2]=kept
  end
 end
 -- Preserve unrelated Light Rail categories contributed by other mods.
 local foreign={}
 for _,entry in ipairs(menus.LIGHT_RAIL or{})do
  local category=entry[1].category
  if category~="ulr_all"and category~="ulr_tools"and category~="ulr_stations"and #entry[2]>0 then foreign[#foreign+1]=entry end
 end
 local upgraded=false
 for _,def in ipairs(buckets.station)do if def.resName==core.."configurable_light_rail_station.con"then upgraded=true end end
 if upgraded then
  local visible={}
  for _,def in ipairs(buckets.station)do if def.resName~=core.."light_rail_station.con"then visible[#visible+1]=def end end
  buckets.station=visible
 end
 -- Keep the two ULR track choices adjacent, independent of native menu order.
 local trackOrder={[core.."ulr_light_rail.street_template"]=1,[core.."lightrail_fenced.street_template"]=2}
 table.sort(buckets.track,function(a,b)return trackOrder[a.resName]<trackOrder[b.resName]end)
 local all={}
 for _,k in ipairs({"depot","track","station"}) do
  for _,def in ipairs(buckets[k]) do all[#all+1]=def end
 end
 menus.LIGHT_RAIL={
  {{category="ulr_all",menu="LIGHT_RAIL",name=_("ULR_UI_MENU"),order=100,
    icon="mrnickert_ultimate_metro::/gui/light_rail.tga"},all},
 }
 local tools={}
 for _,def in ipairs(buckets.tool)do tools[#tools+1]=def end
 local third=buckets.modifier[1]
 if third then
  for _,track in ipairs(buckets.track)do
   if track.resName==overhead and track.action=="ACTION_TRACK_BUILDER_UPGRADER"then
    tools[#tools+1]=modifierTool(track,overhead,"ulr_overhead","Overhead Wires",
     "Restore overhead wires at the displayed price.")
    tools[#tools+1]=modifierTool(third,thirdRail,"ulr_third_rail","Third Rail",
     "R51 test at 110 km/h. One extra paid correction may follow. Undo separately.")
    break
   end
  end
 end
 for _,def in ipairs(buckets.signal)do tools[#tools+1]=def end
 if #tools>0 then
  menus.LIGHT_RAIL[#menus.LIGHT_RAIL+1]={
   {category="ulr_tools",menu="LIGHT_RAIL",name=_("ULR_UI_TOOLS"),order=200,
    icon="::/gui/construction/menu/menu_categories/category_upgrade.tga"},tools}
 end
 for _,entry in ipairs(foreign)do menus.LIGHT_RAIL[#menus.LIGHT_RAIL+1]=entry end
 return menus
end
return M
