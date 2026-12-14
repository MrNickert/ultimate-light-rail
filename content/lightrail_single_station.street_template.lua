-- Internal one-way station approach, compatible with native tram STREET connections.
function data()
 return {
  availability={yearFrom=1925,yearTo=0,notifyWhenAvailable=false},
  description={name=_("METRO_APPROACH_NAME"),description=_("METRO_APPROACH_DESC"),
   icon='::/infrastructure/street/tram/tram_new.tga',previewIcon='::/infrastructure/street/tram/tram_new_preview.tga'},
  borderGroundTex='::/infrastructure/street/shared/street_border.gtex',
  fillGroundTex='::/infrastructure/street/shared/street_fill.gtex',
  sidewalkFillGroundTex='::/infrastructure/street/shared/street_sidewalk_fill.gtex',
  laneConfigs={
   {forward=true,height=0,offset=0,speed=40/3.6,width=5.5,transportModes={'TRAM','ELECTRIC_TRAM'}},
  },
  roadType='STREET',streetStyle='::/infrastructure/street/tram/tram_new.street',
  transportModesStreet={'TRAM','ELECTRIC_TRAM'},country=true,priority=100,
  cost=60,maintenanceCost=10,
  emissions={noise=0,pollution=0,pollutionRadius=0,radius=0},
  modifiers={maxSpeedModifier=0,noiseModifier=0,pollutionModifier=0},
  menuCategory={categories={}},
  builderAudioRes='::/gui/construction/sound/buildoze_street.builder_audio',
 }
end
