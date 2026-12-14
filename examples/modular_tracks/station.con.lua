local menu=require "mrnickert_ultimate_metro::/station_menu.lua"

function data()
 return {
  availability={yearFrom=1925,yearTo=0},
  description={name="Example Modular Light Rail Station",description="Build a surface or elevated station with up to six tracks.",
   icon="mrnickert_ultimate_metro::/ui/light_rail_station.tga",previewIcon="",
   attributes={cost={60000,648000},maintenanceCost={10000,72000}},
   cargoTypeSet={cargoClassesIncluded={"PASSENGERS"},cargoClassesExcluded={},cargoTypesIncluded={},cargoTypesExcluded={}}},
  menuCategory=menu.getMenuCategory(1101),
  params=menu.getConfigurableStationParams(),
  updateScript={fileName="my_light_rail_mod::/station.script@updateFn"},
  configureLayerScript={fileName="::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",params={heightmapContours=true}},
  configureHudIconsScript={fileName="::/gui/construction/construction_desc_hud_icons.script@configureStationHudIconsFn",params={cargo=false}},
 }
end
