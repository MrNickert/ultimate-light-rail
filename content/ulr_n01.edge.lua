function data()
 return {
  availability={yearFrom=0,yearTo=0},
  cost={price=0,priceScale=1},maintenance={runningCosts=0},
  desc={name=_("ULR_THIRD_RAIL_NAME"),description=_("ULR_THIRD_RAIL_DESC"),
   icon="mrnickert_ultimate_metro::/ui/ulr_third_rail.tga",
   previewIcon="mrnickert_ultimate_metro::/ui/ulr_third_rail_preview.tga"},
  categoryList={categories={}},menuCategory={categories={}},order=9001,
  builderAudioRes="::/gui/construction/sound/tool_edge_noise_barrier.builder_audio",
  repModel="mrnickert_ultimate_metro::/ulr_n01.mdl",
  -- Same side datum as the native ULR fence. 2.5 - .88 = 1.62 m.
  length=3,stretch=true,verticalAlignment="Shear",offset=-.88,
  snapMode="Side",skipSameInParallelStrip=false,
  requiredTags={"track","ulr_native_rail"},incompatibleTags={"street"},
  modifiers={maxSpeedModifier=0,noiseModifier=0,pollutionModifier=0},preventParcels=false,
 }
end
