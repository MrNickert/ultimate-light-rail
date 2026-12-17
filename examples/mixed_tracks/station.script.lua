local station=require "mrnickert_ultimate_metro::/station_api_v2.lua"

function data()
 -- All three termini have a closed end at x=40 and a boarding length of 80 m.
 local layers={
  {level=-1,center={0,0},yaw=0,operation="terminus",platformLength=80,platformWalkY={-5,5}},
  {level=0,center={0,0},yaw=0,operation="terminus",platformLength=80,
   layout={tracks=4,platforms="island",connections=2}},
  {level=1,center={0,0},yaw=0,operation="terminus",platformLength=80,
   layout={tracks=4,platforms="island",connections=2}},
 }
 local models={{id="my_light_rail_mod::/structure.mdl",position={0,0,0},yaw=0}}
 local nodes={entry={79,0,0},ramp={46,0,0},edge={45,0,0.25},hall={41.5,0,0.25}}
 local paths,landings,openings={},{},{}
 local function path(kind,...)
  paths[#paths+1]={kind=kind,via={...}}
 end
 local function platform(x,y,z,yaw)
  models[#models+1]={id="mrnickert_ultimate_metro::/platform20.mdl",position={x,y,z},yaw=yaw}
 end
 local spine={"entry"}
 -- The builder returns Ground, Elevated, then Underground. Key by level instead
 -- of using array positions. Every boarding edge has its own landing.
 for _,level in ipairs(station.describeLayout(layers)) do
  local z=level.platformZ
  local key="L"..level.level
  local decks=level.platforms or {{y=-6.5},{y=6.5}}
  for _,deck in ipairs(decks) do
   for x=-40,20,20 do platform(x,deck.y,z-0.25,0) end
  end
  platform(42.5,-10,z-0.25,90)
  local hall="hall"
  if level.level~=0 then
   hall=key.."hall"
   local y=level.level==1 and -3 or 3
   local x=level.level==1 and 69 or 75
   nodes[hall]={41.5,y,z}
   nodes[key.."end"]={45,y,z}
   nodes[key.."street"]={x,y,0}
   nodes[key.."turn"]={x,0,0}
   table.insert(spine,2,key.."turn")
   path("walk",hall,key.."end")
   path("stairs",key.."end",key.."street")
   path("walk",key.."street",key.."turn")
   if level.level<0 then openings[1]={min={45,1.5},max={75,4.5}} end
  end
  -- Join the two sides at the end of the tracks, clear of the vehicle lanes.
  local cross={}
  for i,t in ipairs(level.tracks) do
   local stop,head=key.."stop"..i,key.."head"..i
   nodes[head]={41.5,t.platformEnd[2],z}
   landings[stop]={level=level.level,track=i,along=40}
   path("walk",stop,head)
   cross[#cross+1]=head
   if i==#level.tracks/2 then cross[#cross+1]=hall end
  end
  paths[#paths+1]={kind="walk",via=cross}
 end
 path("walk","ramp","edge","hall")
 spine[#spine+1]="ramp"
 paths[#paths+1]={kind="walk",via=spine}
 return {updateFn=function(capture,params)
  return station.buildFixedStation({
   apiVersion=2,layers=layers,models=models,
   access={nodes=nodes,landings=landings,paths=paths,
    entrances={{node="entry",streetYaw=90,snap=true}}},
   site={pads={{min={-80,-15},max={79,15},material="::/infrastructure/street/shared/street_fill.gtex"}},
    openings=openings},
  },capture,params)
 end}
end
