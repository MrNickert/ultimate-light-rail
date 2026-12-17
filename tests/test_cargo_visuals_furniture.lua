-- Loaded by test_cargo_config.lua. Check real model footprints rather than
-- anchor points. Small_new has an asymmetric origin in the native TF3 file.
local bounds={
 small_new={-3.60838,3.67032,-1.08571,1.30928},
 bench_c_metal={-.339867,.339867,-1.06707,1.06707},
 trashcan_c_01={-.287139,.287139,-.257741,.257741},
 tram_pole_crossbar={-.15,.15,-.15,.15},
 era_c_perron_pillar={-.166465,.166465,-.166464,.166464},
}
local function projected(v,m,n,b)
 local a,c=m*b[1],m*b[2]
 local d,e=n*b[3],n*b[4]
 return v+math.min(a,c)+math.min(d,e),v+math.max(a,c)+math.max(d,e)
end
local function disjoint(a,b)
 assert(a.x1<=b.x0 or a.x0>=b.x1 or a.y1<=b.y0 or a.y0>=b.y1,
  ("%s at %.2f intersects %s at %.2f"):format(a.id,a.x0,b.id,b.x0))
end
-- Creator-supplied kit assets keep their own established anchors.
local api=require "mrnickert_ultimate_metro::/station_api_v1.lua"
for level=1,2 do
 local kit={apiVersion=1,design={apiVersion=1,id="furniture",components={
  benches={model="fixture::/seat.mdl"},bins={model="fixture::/bin.mdl"},
  lights={model="fixture::/light.mdl"},shelter={model="fixture::/stop.mdl"}}}}
 local result=api.buildConfigurableStation(kit,{},{ulrPlacement=level,ulrTrackCount=4,
  stationType=2,platformLength=3,seed=12})
 local expected={seat=3,bin=77,light=74,stop=7}
 local seen={}
 for _,m in ipairs(result.subconstructions[1].models)do
  local role=m.id:match("^fixture::/(.+)%.mdl$")
  if role then
   assert(m.transf[13]==expected[role],"custom kit anchor changed: "..role)
   seen[role]=true
  end
 end
 for k in pairs(expected)do assert(seen[k],"missing custom "..k) end
end
local shown={}
return function(sub,faces,L,p,finished)
 local elevated=p.placement==3
 local crossing=not elevated and p.stationType==1 and p.ulrPlatformAccess==2
 local underpass=not elevated and p.stationType==1 and not crossing
 local decks={}
 for _,face in ipairs(faces)do
  if not finished or not face.cargo then decks[face.y]=decks[face.y] or {} end
 end
 for y,deck in pairs(decks)do
  local blocked={}
  local function reserve(x,h,id)
   blocked[#blocked+1]={id=id,x0=x-h,x1=x+h,y0=y-2.5,y1=y+2.5}
  end
  if crossing then
   reserve(1.5,1.25,"crossing");reserve(L-1.5,1.25,"crossing")
   if y==faces[1].y and faces[1].ny<0 then reserve(L/2,.5,"street entry") end
  elseif elevated or underpass then
   reserve(L/2,elevated and 9 or 10,"stairs")
   reserve(L/2+12,.5,"landing")
   if elevated then reserve(L/2+10.5,1.5,"stair exit") end
  end
  for _,m in ipairs(sub.models)do
   local id=m.id:match("/([^/]+)%.mdl$")
   local b,v=bounds[id],m.transf
   if b and math.abs(v[14]-y)<2.5 and math.abs(v[15]-faces[1].z)<.05 then
    local x0,x1=projected(v[13],v[1],v[5],b)
    local y0,y1=projected(v[14],v[2],v[6],b)
    local item={id=id,x0=x0,x1=x1,y0=y0,y1=y1,x=v[13]}
    if id=="tram_pole_crossbar" or id=="era_c_perron_pillar" then
     blocked[#blocked+1]=item
    else
     assert(x0>=0 and x1<=L and y0>=y-2.5 and y1<=y+2.5,id.." outside platform")
     deck[#deck+1]=item
    end
   end
  end
  local left,right,positions,found=false,false,{},{}
  for _,item in ipairs(deck)do
   found[item.id]=(found[item.id] or 0)+1
   if finished then
    for _,face in ipairs(faces)do
     if face.y==y and face.cargo then
      assert((face.ny<0 and item.y1<=y) or (face.ny>0 and item.y0>=y),"furniture on cargo half")
     end
    end
   end
   for _,obstacle in ipairs(blocked)do disjoint(item,obstacle) end
   blocked[#blocked+1]=item
   left=left or item.x<L/2
   right=right or item.x>L/2
   positions[#positions+1]=item.id.."="..item.x
  end
  local pairsExpected=elevated and 2 or 1
  assert(found.bench_c_metal==pairsExpected and found.trashcan_c_01==pairsExpected,"missing bench or bin")
  assert((found.small_new or 0)==((not elevated and (not underpass or L>=60)) and 1 or 0),"unexpected shelter coverage")
  assert(left and right,"items not distributed across platform")
  local key=elevated and "elevated" or crossing and "crossing" or underpass and "underpass" or "terminus"
  if (L==80 or (elevated and L==40)) and finished and not shown[key..L] then
   print(L.." m "..key.." "..table.concat(positions,", "))
   shown[key..L]=true
  end
 end
end
