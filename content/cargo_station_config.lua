-- Resource and GUI contexts must not load station geometry.
local rows=require "mrnickert_ultimate_metro::/station_param_rows.lua"
local levels=require "mrnickert_ultimate_metro::/underground_levels.lua"
local M={}
local root="mrnickert_ultimate_metro::/"

function M.tracks(params)
 if tonumber(params.placement)==1 then return 2 end
 -- TF3 passes the selected numbers entry, not its one-based button index.
 local count=tonumber(params.ulrCombiTracks) or 2
 return count>=2 and count<=6 and count%1==0 and count or 2
end

local function check(fn,params)
 return {fileName=root.."cargo_station_menu.script@"..fn,params=params or {}}
end

local function combiRows(splitLabel,standard)
 local result={}
 for _,row in ipairs(standard)do
  result[#result+1]=row
  if row.key=="ulrTrackCount" then
   row.key="ulrCombiTracks"
   row.values={"2","3","4","5","6"}
   row.numbers={2,3,4,5,6}
   row.defaultIndex=1
   -- TF3 parameter values are static. Only the row for this size is visible.
   for n=2,6 do
    local values,numbers={},{}
    for i=1,n-1 do values[i]=tostring(i);numbers[i]=i end
    result[#result+1]={key="ulrCargoTracks"..n,name=splitLabel,
     group=row.group,values=values,numbers=numbers,defaultIndex=1,
     uiType="Button",displayMode="Horizontal",postConstructionModifiable=true,
     checkEnabledScript=check("checkSplitFn",{tracks=n})}
   end
  elseif row.key=="ulrConnectionFixed" then
   row.checkEnabledScript=check("checkFixedFn")
  elseif row.key=="ulrConnectionsFour" then
   row.checkEnabledScript=check("checkFourFn")
  elseif row.key=="ulrConnectionsSix" then
   row.checkEnabledScript=check("checkSixFn")
  elseif row.key=="turnback" then
   row.defaultIndex=2
   row.checkEnabledScript=check("checkTurnbackFn")
  end
 end
 return result
end

function M.describe(_,mixed)
 local depths={}
 local icon=root.."ui/"..(mixed and "combi" or "cargo").."_light_rail_station"
 for i=1,levels.count do depths[i]=levels.trackZ(-i).." m" end
 local params=rows.standard(_,depths)
 params[#params+1]=require("mrnickert_ultimate_metro::/station_power_row.lua")(_,"ulr_station")
 return {
  availability={yearFrom=1925,yearTo=0},
  description={
   name=mixed and _("LR_COMBI_NAME") or _("LR_CARGO_NAME"),
   description=mixed and _("LR_COMBI_DESC") or _("LR_CARGO_DESC"),
   icon=icon..".tga",previewIcon=icon.."_preview.tga",
   attributes={cost={120000,900000},maintenanceCost={20000,30000}},
   cargoTypeSet={cargoClassesIncluded=mixed and {"PASSENGERS","UNIVERSAL"} or {"UNIVERSAL"},
    cargoClassesExcluded={},cargoTypesIncluded={},cargoTypesExcluded={}},
  },
  menuCategory={categories={{category="ulr_stations",order=mixed and 1017 or 1016,
   filterCategories=mixed and {"passenger","cargo","station"} or {"cargo","station"}}}},
  params=mixed and combiRows(_("LR_COMBI_SPLIT"),params) or params,
  updateScript={fileName=root.."cargo_station.script@"..(mixed and "combiFn" or "cargoFn"),params={cargoPower=true}},
  configureLayerScript={fileName="::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",
   params={heightmapContours=true}},
  configureHudIconsScript={fileName="::/gui/construction/construction_desc_hud_icons.script@configureStationHudIconsFn",
   params={cargo=true}},
 }
end
return M
