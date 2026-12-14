local stationApi=require "mrnickert_ultimate_metro::/station_menu.lua"
local levels=require "mrnickert_ultimate_metro::/underground_levels.lua"
-- One new resource ID; legacy construction IDs remain available to saved games.
function data()
 local depths={}
 for i=1,levels.count do depths[i]=levels.trackZ(-i).." m" end
 return {
  availability={yearFrom=1925,yearTo=0},
  description={name=_("LR_STATION_NAME"),description=_("LR_STATION_DESC"),
   icon="mrnickert_ultimate_metro::/ui/light_rail_station.tga",
   previewIcon="mrnickert_ultimate_metro::/ui/light_rail_station_preview.tga",
   attributes={cost={120000,900000},maintenanceCost={20000,30000}},
   cargoTypeSet={cargoClassesIncluded={"PASSENGERS"},cargoClassesExcluded={},cargoTypesIncluded={},cargoTypesExcluded={}}},
  menuCategory=stationApi.getMenuCategory(1015),
  params=require("mrnickert_ultimate_metro::/station_param_rows.lua").standard(_,depths),
  updateScript={fileName="mrnickert_ultimate_metro::/light_rail_station.script@updateFn"},
  configureLayerScript={fileName="::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",params={heightmapContours=true}},
  configureHudIconsScript={fileName="::/gui/construction/construction_desc_hud_icons.script@configureStationHudIconsFn",params={cargo=false}},
 }
end
