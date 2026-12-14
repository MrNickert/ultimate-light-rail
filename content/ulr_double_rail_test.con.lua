-- Straight test section: one native construction preview/confirmation, two free TRACK edges.
function data()
 return {
  availability={yearFrom=1925,yearTo=0},
  description={name=_("ULR_DOUBLE_TEST_NAME"),description=_("ULR_DOUBLE_TEST_DESC"),
   icon="mrnickert_ultimate_metro::/ui/ulr_light_rail.tga",
   previewIcon="mrnickert_ultimate_metro::/ui/ulr_light_rail_preview.tga"},
  -- Load-only compatibility for placed test pieces; native builder supersedes this tool.
  menuCategory={categories={}},
  params={{key="ulrDoubleLength",name=_("ULR_DOUBLE_LENGTH"),
   values={"40 m","80 m","120 m","160 m","240 m"},numbers={40,80,120,160,240},
   defaultIndex=2,uiType="Button",displayMode="Horizontal"},
   {key="ulrDoubleConnection",name=_("ULR_DOUBLE_CONNECTION"),
    values={_("ULR_DOUBLE_RAIL_ENDS"),_("ULR_DOUBLE_TRAM_ENDS")},
    defaultIndex=1,uiType="Button",displayMode="Horizontal"}},
  updateScript={fileName="mrnickert_ultimate_metro::/ulr_double_rail_test.script@updateFn"},
  configureLayerScript={fileName="::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",params={heightmapContours=true}},
 }
end
