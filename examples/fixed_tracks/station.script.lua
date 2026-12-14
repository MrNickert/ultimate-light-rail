local station=require "mrnickert_ultimate_metro::/station_api_v2.lua"

function data()
 local layers={{level=0,center={0,0},yaw=0,operation="terminus",platformLength=80,
  layout={tracks=4,platforms="island",connections=2}}}
 local geometry=station.describeLayout(layers)[1]
 -- At yaw 0 the first and third corners bound an axis-aligned ground pad.
 local low,high=geometry.footprint[1],geometry.footprint[3]
 local paving="::/infrastructure/street/shared/street_fill.gtex"
 local models={}
 local function tile(x,y,yaw)
  models[#models+1]={id="mrnickert_ultimate_metro::/platform20.mdl",position={x,y,0},yaw=yaw}
 end
 -- Two 80 m islands and a 20 m cross-platform beyond the closed track ends.
 for _,platform in ipairs(geometry.platforms) do
  for x=-40,20,20 do tile(x,platform.y,0) end
 end
 tile(42.5,-10,90)
 local nodes={entry={46,0,0},edge={45,0,0.25},hall={41.5,0,0.25}}
 local landings={}
 local paths={{kind="walk",via={"entry","edge","hall"}},
  {kind="walk",via={"head1","head2","hall","head3","head4"}}}
 for i,rail in ipairs(geometry.tracks) do
  nodes["head"..i]={41.5,rail.walkY,0.25}
  landings["stop"..i]={level=0,track=i,along=40}
  paths[#paths+1]={kind="walk",via={"head"..i,"stop"..i}}
 end
 return {updateFn=function(capture,params)
  return station.buildFixedStation({
   apiVersion=2,layers=layers,models=models,
   access={nodes=nodes,landings=landings,paths=paths,
    entrances={{node="entry",streetYaw=90,snap=true}}},
   site={pads={
    {min={low[1],low[2]},max={high[1],high[2]},material=paving},
    {min={40,-10},max={46,10},material=paving},
   }},
  },capture,params)
 end}
end
