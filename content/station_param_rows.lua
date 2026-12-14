-- Shared TF3 UI definitions. A fresh set is returned for each description.
local M={}
function M.standard(_,depths)
 return {
   {postConstructionModifiable=true,key="placement",group="ulr_location",name=_("LR_STATION_PLACEMENT"),values={_("LR_STATION_UNDERGROUND"),_("LR_STATION_SURFACE"),_("LR_STATION_ELEVATED")},
    tooltips={_("LR_STATION_UNDERGROUND_TOOLTIP"),_("LR_STATION_SURFACE_TOOLTIP"),_("LR_STATION_ELEVATED_TOOLTIP")},
    defaultIndex=2,uiType="Button",displayMode="Vertical"},
   {postConstructionModifiable=true,key="stationType",group="ulr_station",name=_("LR_STATION_TYPE"),values={_("LR_STATION_THROUGH"),_("LR_STATION_TERMINUS")},
    defaultIndex=2,uiType="Button",displayMode="Horizontal"},
   {postConstructionModifiable=true,key="ulrTrackCount",group="ulr_station",name=_("LR_VARIABLE_TRACKS"),values={"1","2","3","4","5","6"},numbers={1,2,3,4,5,6},defaultIndex=2,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@checkLayoutFn",params={}}},
   {postConstructionModifiable=true,key="ulrConnectionFixed",group="ulr_station",name=_("LR_VARIABLE_CONNECTIONS"),values={"1"},numbers={1},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@checkFixedFn",params={}}},
   {postConstructionModifiable=true,key="ulrConnectionsFour",group="ulr_station",name=_("LR_VARIABLE_CONNECTIONS"),values={"1","2"},numbers={1,2},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@checkFourFn",params={}}},
   {postConstructionModifiable=true,key="ulrConnectionsSix",group="ulr_station",name=_("LR_VARIABLE_CONNECTIONS"),values={"1","2","3"},numbers={1,2,3},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@checkSixFn",params={}}},
   {postConstructionModifiable=true,key="ulrIsland",group="ulr_station",name=_("LR_VARIABLE_ISLAND"),values={_("LR_STATION_NO"),_("LR_STATION_YES")},numbers={1,2},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@checkIslandFn",params={}}},
   {postConstructionModifiable=true,key="platformLength",group="ulr_station",name=_("LR_STATION_LENGTH"),tooltip=_("LR_STATION_LENGTH_TOOLTIP"),values={"40 m","60 m","80 m","100 m","120 m"},
    defaultIndex=3,uiType="Button",displayMode="Horizontal"},
   {postConstructionModifiable=true,key="fence",group="ulr_fences",name=_("LR_STATION_FENCE"),tooltip=_("LR_STATION_FENCE_TOOLTIP"),
    values={_("LR_STATION_NO"),_("LR_STATION_YES")},defaultIndex=2,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkFenceFn",params={}}},
   {postConstructionModifiable=true,key="turnback",group="ulr_station",name=_("LR_STATION_TURNBACK"),tooltip=_("LR_STATION_TURNBACK_TOOLTIP"),
    values={_("LR_STATION_NO"),_("LR_STATION_YES")},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkTurnbackFn",params={}}},
   {postConstructionModifiable=true,key="depth",group="ulr_location",name=_("LR_STATION_DEPTH"),values=depths,
    defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkDepthFn",params={}}},
   {postConstructionModifiable=true,key="ulrPlatformAccess",group="ulr_station",name=_("LR_STATION_PLATFORM_ACCESS"),
    values={_("LR_STATION_UNDERPASS"),_("LR_STATION_CROSSING")},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkPlatformAccessFn",params={}}},
   {postConstructionModifiable=true,key="ulrUndergroundAngle",group="ulr_location",name=_("LR_STATION_STREET_ALIGNMENT"),
    values={"0°","45°","90°","135°"},defaultIndex=3,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkDepthFn",params={}}},
   {postConstructionModifiable=true,key="ulrStreetAlignment",group="ulr_location",name=_("LR_STATION_STREET_ALIGNMENT"),
    values={_("LR_STATION_STREET_PARALLEL"),_("LR_STATION_STREET_PERPENDICULAR")},defaultIndex=1,uiType="Button",displayMode="Horizontal",
    checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_menu.script@checkStreetAlignmentFn",params={}}},
  }
end

-- Some construction description hosts resolve strings in the external mod.
-- Keep unregistered ULR keys readable there too.
local fallback={
 LR_STATION_PLACEMENT="Location",
 LR_STATION_SURFACE="Surface",
 LR_STATION_ELEVATED="Elevated",
 LR_STATION_SURFACE_TOOLTIP="Platforms at ground level. Connect electric tram tracks and nearby streets.",
 LR_STATION_ELEVATED_TOOLTIP="Covered platforms 12 m above ground, with one central entrance and stairs from street level. Connect tram tracks on bridges.",
 LR_STATION_TYPE="Station type",
 LR_STATION_THROUGH="Through",
 LR_STATION_TERMINUS="Terminus",
 LR_VARIABLE_TRACKS="Tracks",
 LR_VARIABLE_CONNECTIONS="Connections",
 LR_VARIABLE_ISLAND="Island platforms",
 LR_STATION_NO="No",
 LR_STATION_YES="Yes",
 LR_STATION_LENGTH="Platform length",
 LR_STATION_LENGTH_TOOLTIP="Choose a platform at least as long as your vehicle. A terminus also needs space for its crossover beyond the platform.",
 LR_STATION_FENCE="Fences",
 LR_STATION_FENCE_TOOLTIP="Fences along the connecting tracks. Elevated platforms always have safety railings. Not available underground.",
 LR_STATION_TURNBACK="Turnback",
 LR_STATION_TURNBACK_TOOLTIP="Adds a scissors crossover at each end so vehicles can reverse at this through station.",
 LR_STATION_PLATFORM_ACCESS="Platform access",
 LR_STATION_UNDERPASS="Underpass",
 LR_STATION_CROSSING="Crossing",
 LR_STATION_STREET_ALIGNMENT="Street alignment",
 LR_STATION_STREET_PARALLEL="Parallel",
 LR_STATION_STREET_PERPENDICULAR="Perpendicular",
}
local function translate(key)
 local value=_ and _(key)
 if value and value~=key and value~="" then return value end
 return fallback[key] or key
end
function M.capabilities(c)
 if c==nil then c={} end
 local function check(ok,msg)
  if not ok then error("Ultimate Light Rail API v1: "..msg,3) end
 end
 check(type(c)=="table","capabilities must be a table")
 for key,v in pairs(c)do
  if key=="maxTracks" then
   check(type(v)=="number" and v%1==0 and v>=1 and v<=6,"maxTracks must be an integer from 1 to 6")
  else
   check(key=="islandPlatforms" or key=="multipleConnections","unknown capability "..tostring(key))
   check(type(v)=="boolean",key.." must be a boolean")
  end
 end
 return {maxTracks=c.maxTracks or 6,islandPlatforms=c.islandPlatforms~=false,multipleConnections=c.multipleConnections~=false}
end

function M.configurable(capabilities)
 local c=M.capabilities(capabilities)
 local result={}
 local hidden={depth=true,ulrUndergroundAngle=true,ulrIsland=not c.islandPlatforms or c.maxTracks==1,
  ulrConnectionsFour=not c.multipleConnections or c.maxTracks<4,
  ulrConnectionsSix=not c.multipleConnections or c.maxTracks<5}
 for _,row in ipairs(M.standard(translate,{})) do
  local key=row.key
  if not hidden[key] then
   if key=="placement" then
    row.key="ulrPlacement"
    row.values={row.values[2],row.values[3]}
    row.tooltips={row.tooltips[2],row.tooltips[3]}
    row.defaultIndex=1
   elseif key=="ulrTrackCount" then
    for i=c.maxTracks+1,6 do row.values[i]=nil;row.numbers[i]=nil end
    row.defaultIndex=math.min(2,c.maxTracks)
   elseif key=="fence" then
    row.checkEnabledScript=nil
   elseif key=="ulrPlatformAccess" or key=="ulrStreetAlignment" or (key=="ulrConnectionFixed" and not c.multipleConnections) then
    local fn=key=="ulrPlatformAccess" and "checkAccessFn" or key=="ulrStreetAlignment" and "checkAlignmentFn" or "checkSingleGroupFn"
    row.checkEnabledScript={fileName="mrnickert_ultimate_metro::/station_variable_menu.script@"..fn,params={}}
   end
   result[#result+1]=row
  end
 end
 return result
end
return M
