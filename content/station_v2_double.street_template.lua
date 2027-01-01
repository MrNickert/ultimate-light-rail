-- Hidden approach for fixed V2 stations. Keep the traffic and rendering
-- data of Urban Games street/tram/tram_new.street_template.lua intact.
function data()
 local function lane(forward,offset)
  return {forward=forward,height=0,offset=offset,speed=27.77777862548828125,
   transportModes={"TRAM","ELECTRIC_TRAM"},width=5.5}
 end
 return {
  availability={yearFrom=1940,yearTo=0,notifyWhenAvailable=false},
  borderGroundTex="::/infrastructure/street/shared/street_border.gtex",
  cost=120,country=true,
  description={
   description=_("METRO_APPROACH_DESC"),
   icon="::/infrastructure/street/tram/tram_new.tga",
   name=_("METRO_APPROACH_NAME"),
   previewIcon="::/infrastructure/street/tram/tram_new_preview.tga",
  },
  emissions={noise=0,pollution=0,pollutionRadius=0,radius=0},
  fillGroundTex="::/infrastructure/street/shared/street_fill.gtex",
  laneConfigs={lane(false,-.25),lane(true,.25)},
  maintenanceCost=20,menuCategory={categories={}},
  modifiers={maxSpeedModifier=0,noiseModifier=0,pollutionModifier=0},
  priority=100,roadType="STREET",
  sidewalkFillGroundTex="::/infrastructure/street/shared/street_sidewalk_fill.gtex",
  streetStyle="::/infrastructure/street/tram/tram_new.street",
  transportModesStreet={"TRAM","ELECTRIC_TRAM"},
  builderAudioRes="::/gui/construction/sound/buildoze_street.builder_audio",
 }
end
