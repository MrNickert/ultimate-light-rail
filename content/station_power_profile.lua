-- Hidden equivalents of the existing double STREET ports. Through uses
-- Urban Games' tram_new or lightrail_fenced. Terminus uses lightrail_double
-- or lightrail_station_approach, including their two additional tram modes.
local root="mrnickert_ultimate_metro::/"
local shared="::/infrastructure/street/shared/"
return function(translate,through,fenced)
 local function modes()
  if through then return {"TRAM","ELECTRIC_TRAM"}end
  return {"TRAM","ELECTRIC_TRAM","TRAM_TRACK","ELECTRIC_TRAM_TRACK"}
 end
 local function lane(forward)
  return {forward=forward,height=0,offset=forward and .25 or -.25,
   speed=through and 27.77777862548828125 or 80/3.6,transportModes=modes(),width=5.5}
 end
 local branded=through and fenced
 local icon=branded and root.."ui/lightrail_fenced" or "::/infrastructure/street/tram/tram_new"
 local profile={
  availability={yearFrom=through and not fenced and 1940 or 1925,yearTo=0,notifyWhenAvailable=false},
  description={name=translate(branded and "LR_TRACK_NAME" or "METRO_APPROACH_NAME"),
   description=translate(branded and "LR_TRACK_DESC" or "METRO_APPROACH_DESC"),
   icon=icon..".tga",previewIcon=icon.."_preview.tga"},
  borderGroundTex=shared.."street_border.gtex",fillGroundTex=shared.."street_fill.gtex",
  sidewalkFillGroundTex=shared.."street_sidewalk_fill.gtex",
  cost=120,maintenanceCost=20,country=true,priority=100,
  emissions={noise=0,pollution=0,pollutionRadius=0,radius=0},
  modifiers={maxSpeedModifier=0,noiseModifier=0,pollutionModifier=0},
  laneConfigs={lane(false),lane(true)},transportModesStreet=modes(),
  roadType="STREET",streetStyle=root.."station_power.street",menuCategory={categories={}},
  builderAudioRes="::/gui/construction/sound/buildoze_street.builder_audio",
 }
 if fenced then
  profile.defaultEdgeDecorations={{root.."lightrail_fence.edge",false},{root.."lightrail_fence.edge",true}}
 end
 return profile
end
