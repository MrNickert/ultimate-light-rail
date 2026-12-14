-- Native track shaper, using ULR's existing embedded tram finish and poles.
-- Electrification comes from ELECTRIC_TRAIN/ELECTRIC_TRAM_TRACK in the template.
return function(previewPair)
 local result={
  roadType="TRACK",categoryList={categories={"ulr_light_rail","ulr_native_rail"}},
  ballastCutOff=0.001,ballastHeight=.498,
  borderGroundTex="::/infrastructure/street/shared/street_border.gtex",
  railBase=.499,railCutOff=0.001,railHeight=0.025,
  railModel="::/infrastructure/track/shared/single_rail.mdl",
  railTrackWidth=1.435,railWidth=0.07,
  shapeSleeperStep=8/13,shapeStep=2,
  sleeperBase=.498,sleeperCutOff=0.001,sleeperHeight=0.001,sleeperLength=0.2,sleeperWidth=2.27,
  sleeperModel="mrnickert_ultimate_metro::/ulr_rail_empty.mdl",
  bumperModel="::/infrastructure/track/standard/bumper_standard.mdl",
  switchSignalModel="::/infrastructure/track/standard/switch_box_standard.mdl",
  trackDistance=previewPair and 6 or 5,
  trackStraightModel={"mrnickert_ultimate_metro::/ulr_rail_2m.mdl","mrnickert_ultimate_metro::/ulr_rail_4m.mdl",
   "mrnickert_ultimate_metro::/ulr_rail_8m.mdl","mrnickert_ultimate_metro::/ulr_rail_16m.mdl"},
  -- Overhead models retain the native Tram 5.20m datum, independently of the bed.
  catenary={catenaryBase=5.2,catenaryHeight=0,catenaryMaxPoleDistance=3.33,
   catenaryMinPoleDistance=0.9,catenaryPoleDistance=24,
   catenaryPoleModel="mrnickert_ultimate_metro::/ulr_rail_tram_pole.mdl",
   catenaryMultiPoleModel="mrnickert_ultimate_metro::/ulr_rail_tram_multi_pole.mdl",
   catenaryMultiInnerPoleModel="mrnickert_ultimate_metro::/ulr_rail_empty.mdl",
   catenaryMultiGirderModel="mrnickert_ultimate_metro::/ulr_rail_tram_span.mdl"},
  materials={
   ballast={name="mrnickert_ultimate_metro::/ulr_rail_tram_underlay.mtl",size={36,36}},
   catenaryMaterial="::/infrastructure/street/shared/mat/tram_cable.mtl",
   railMaterial="::/infrastructure/track/shared/mat/rail_tileable.mtl",
   sleeperMaterial="mrnickert_ultimate_metro::/ulr_rail_invisible_sleeper.mtl",
  },
 }
 if previewPair then
  for _,key in ipairs({"catenaryPoleModel","catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do
   result.catenary[key]="mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
  end
 end
 return result

end
