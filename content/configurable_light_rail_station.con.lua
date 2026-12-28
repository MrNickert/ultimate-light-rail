local stationApi=require "mrnickert_ultimate_metro::/station_menu.lua"
local levels=require "mrnickert_ultimate_metro::/underground_levels.lua"
-- One new resource ID; legacy construction IDs remain available to saved games.
function data()
 local depths={}
 for i=1,levels.count do depths[i]=levels.trackZ(-i).." m" end
 -- Keep these visual options private to the bundled passenger station.
 local rows=require("mrnickert_ultimate_metro::/station_param_rows.lua").standard(_,depths)
 local insertAt
 for i,row in ipairs(rows)do if row.key=="platformLength" then insertAt=i+1;break end end
 local function option(key,label,callback)
  table.insert(rows,insertAt,{postConstructionModifiable=true,key=key,group="ulr_station",name=label,
   values={_("LR_STATION_NO"),_("LR_STATION_YES")},defaultIndex=1,uiType="Button",displayMode="Horizontal",
   checkEnabledScript={fileName=callback,params={}}})
  insertAt=insertAt+1
 end
 option("ulrHall",_("LR_STATION_HALL"),"mrnickert_ultimate_metro::/station_variable_menu.script@checkHallFn")
 option("ulrCanopy",_("LR_STATION_CANOPY"),"mrnickert_ultimate_metro::/station_variable_menu.script@checkCanopyFn")
 rows[#rows+1]=require("mrnickert_ultimate_metro::/station_power_row.lua")(_,"ulr_station")
 return {
  availability={yearFrom=1925,yearTo=0},
  description={name=_("LR_STATION_NAME"),description=_("LR_STATION_DESC"),
   icon="mrnickert_ultimate_metro::/ui/light_rail_station.tga",
   previewIcon="mrnickert_ultimate_metro::/ui/light_rail_station_preview.tga",
   attributes={cost={120000,900000},maintenanceCost={20000,30000}},
   cargoTypeSet={cargoClassesIncluded={"PASSENGERS"},cargoClassesExcluded={},cargoTypesIncluded={},cargoTypesExcluded={}}},
  menuCategory=stationApi.getMenuCategory(1015),
  params=rows,
  updateScript={fileName="mrnickert_ultimate_metro::/light_rail_station.script@updateFn",params={passengerLighting=true,passengerPower=true}},
  configureLayerScript={fileName="::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",params={heightmapContours=true}},
  configureHudIconsScript={fileName="::/gui/construction/construction_desc_hud_icons.script@configureStationHudIconsFn",params={cargo=false}},
 }
end
