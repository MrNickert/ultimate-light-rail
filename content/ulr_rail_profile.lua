-- Native TRACK network; STREET resources and station profiles are untouched.
-- TF3 StreetShapeFactory requires exactly ONE lane per native TRACK segment.
-- Parallel railway tracks must be separate segments, not extra lane configs.
return function(previewPair)
 local modes={"TRAIN","ELECTRIC_TRAIN","TRAM_TRACK","ELECTRIC_TRAM_TRACK"}
 local result={
  availability={yearFrom=1925,yearTo=0,notifyWhenAvailable=false},
  description={name=_("ULR_RAIL_TRACK_NAME"),description=_("ULR_RAIL_TRACK_DESC"),
   icon="mrnickert_ultimate_metro::/ui/ulr_light_rail.tga",
   previewIcon="mrnickert_ultimate_metro::/ui/ulr_light_rail_preview.tga"},
  roadType="TRACK",streetStyle="mrnickert_ultimate_metro::/ulr_light_rail.street",
  laneConfigs={
   {forward=true,height=0.014,width=6,offset=0,speed=100/3.6,transportModes=modes},
  },
  trackDistance=previewPair and 6 or 5,
  borderGroundTex="::/infrastructure/street/shared/street_border.gtex",
  fillGroundTex="::/infrastructure/street/shared/street_fill.gtex",
  sidewalkFillGroundTex="::/infrastructure/street/shared/street_sidewalk_fill.gtex",
  defaultEdgeDecorations={
   {"mrnickert_ultimate_metro::/lightrail_fence.edge",false},
   {"mrnickert_ultimate_metro::/lightrail_fence.edge",true},
  },
  cost=120,maintenanceCost=20,
  emissions={noise=0,pollution=0,pollutionRadius=0,radius=0},
  modifiers={maxSpeedModifier=0,noiseModifier=0,pollutionModifier=0},
  maxSlope=0.1299999952316284,maxSlopeBuild=0.08500000089406967,maxSlopeShape=0.1599999964237213,
  minCurveRadius=40,minCurveRadiusBuild=55,
  speedCoeffs={0.8500000238418579,30,0.6000000238418579},
  menuCategory={categories={{category="tracks",filterCategories={},order=9003}}},
  builderAudioRes="::/gui/construction/sound/buildoze_track.builder_audio",
 }
 if previewPair then
  result.streetStyle="mrnickert_ultimate_metro::/ulr_double_rail_test.street"
  result.menuCategory={categories={}}
  result.defaultEdgeDecorations={}
 end
 return result

end
