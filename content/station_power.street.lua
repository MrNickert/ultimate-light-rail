-- Private electric STREET finish. Keep the native tram_new surfaces and
-- use the STREET catenary slots from town_new for invisible equipment.
local empty="mrnickert_ultimate_metro::/ulr_rail_empty.mdl"
local function tram(material)
 -- Trial: match tram_ribbon's full width on both axes because the native
 -- STREET material's transverse axis is unverified. Keep paving at 2 m.
 local size=material=="track" and 1.880756855 or 2
 return {name="::/infrastructure/street/tram/mat/new_medium_tram_"..material..".mtl",size={size,size}}
end
function data()
 return {
  roadType="STREET",categoryList={categories={"tram","new"}},assets={},
  materials={
   streetTram=tram("paving"),streetTramTrack=tram("track"),
   crossingTram=tram("paving"),crossingTramTrack=tram("track"),
   catenary={name="mrnickert_ultimate_metro::/ulr_third_rail_wire.mtl"},
  },
  catenary={
   pole={name=empty},poleCrossbar={name=empty},poleDoubleCrossbar={name=empty},
   isolatorStraight=empty,isolatorCurve=empty,junction=empty,
  },
 }
end
