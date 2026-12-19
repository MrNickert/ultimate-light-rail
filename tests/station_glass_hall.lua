-- Independent checks of the public construction callbacks using the layouts harness.
return function(resource,network,equal)
 local desc=resource("configurable_light_rail_station.con.lua")
 local function callback(ref)
  local script,fn=ref.fileName:match("::/(.-)@(.+)$")
  return assert(resource(script..".lua")[fn])
 end
 local run=callback(desc.updateScript)
 local function build(_,params)return run(desc.updateScript.params,params)end
 assert(desc.updateScript.params.passengerLighting==true)
 for _,name in ipairs({"light","cargo_light","combi_light"})do
  for _,row in ipairs(resource(name.."_rail_station.con.lua").params)do
   assert(row.key~="ulrHall" and row.key~="ulrCanopy","Options leaked outside passenger menu")
  end
 end
 for i,key in ipairs({"ulrHall","ulrCanopy"})do
  local row=desc.params[8+i]
  assert(row.key==key and row.defaultIndex==1 and #row.values==2 and row.postConstructionModifiable)
  local check=callback(row.checkEnabledScript)
  for placement=1,3 do for stationType=1,2 do
   local visible=placement==2 and (stationType==2 or i==2)
   assert(check({},{placement=placement,stationType=stationType})==(visible and "Enabled" or "Hidden"),key)
  end end
 end
 local function near(x,y)return math.abs(x-y)<1e-5 end
 for id,count in pairs({ulr90_hall=4,ulr90_canopy=1})do
  local lights=resource(id..".mdl").metadata.lightSourceList.lights
  assert(#lights==count)
  for _,lamp in ipairs(lights)do
   assert(lamp.mode=="LIGHT" and lamp.strength>0 and lamp.radius>0 and lamp.fromTime==20 and lamp.toTime==6)
  end
 end
 local function inspect(models,plan,L,hall,roof,underpass)
  local halls,roofs,posts=0,0,0
  local joins,street,supports,masts,spans={},false,{},{},{}
  local compact,lines,troughs,bar,front=0,{},{},false,false
  local expected={}
  local lamps={}
  for _,platform in ipairs(plan.platforms)do
   for x=5,L-5,10 do expected[x..":"..tostring(platform.y+0.0)]=true end
  end
  for _,m in ipairs(models)do
   local t=m.transf
   local x,y=t[13],t[14]
   local id=m.id:match("::/ulr90_(.+)%.mdl$")
   if m.id=="::/assets/stations/rail/b_lightpole.mdl" or m.id=="::/assets/stations/rail/era_b_rail_station_lamp_03.mdl" then
    local pendant=not not m.id:find("lamp_03")
    assert(pendant==roof and near(t[15],pendant and 4.01 or .25),"wrong lamp or mounting height")
    local py=pendant and y-1.125 or y
    lamps[py]=lamps[py] or {}
    lamps[py][#lamps[py]+1]=x
    if not pendant then
     assert(x>=3 and x<=L-3 and math.abs(x-L/2)>=(underpass and 10.75 or 1.5),"pole obstructs gate or stairs")
     for _,other in ipairs(models)do
      local a=other.transf
      if math.abs(y-a[14])<1.1 then
       local d=math.abs(x-a[13])
       if other.id:find("bench_c_metal")then assert(d>1.17,"pole through bench")end
       if other.id:find("trashcan_c_01")then assert(d>.39,"pole through bin")end
       if other.id:find("small_new.mdl")then assert(d>3.78,"pole through shelter")end
       if other.id:find("ulr90_trough")then assert(d>1,"pole through trough")end
       if other.id:find("tram_pole_crossbar")then assert(d>.25,"pole through mast")end
      end
     end
    end
   elseif m.id:find("entrance_compact.mdl")then
    compact=compact+1
    assert(near(x,L/2) and near(y,plan.minY-8.5),"Compact no longer meets street")
   elseif id=="trough" then
    assert(x>=3 and x<=L-3 and math.abs(x-L/2)>=(underpass and 14 or 2.5),"plant in gate or stairs")
    troughs[y]=(troughs[y] or 0)+1
    local shrubs=0
    for _,other in ipairs(models)do
     local a=other.transf
     if math.abs(y-a[14])<1 then
      local d=math.abs(x-a[13])
      if other.id:find("bench_c_metal")then assert(d>1.97,"plant through bench")end
      if other.id:find("trashcan_c_01")then assert(d>1.19,"plant through bin")end
      if other.id:find("small_new.mdl")then assert(d>4.58,"plant through shelter")end
      if other.id:find("ulr90_post")then assert(d>1,"plant through support")end
      if other.id:find("azalea_01") and d<.9 and near(a[15],.71)then shrubs=shrubs+1 end
     end
    end
    assert(shrubs==3,"unfilled planter")
   elseif id=="tactile"then
    assert(near(t[15],.25),"guide height")
    if near(t[1],0)then
     assert(hall and near(x,L+1.5) and t[2]>0 and near(t[5],-1))
     bar={y-t[2]/2,y+t[2]/2}
    elseif x>L then
     assert(hall and near(y,0) and near(x-t[1]/2,L+1.725) and near(x+t[1]/2,L+5))
     front=true
    else
     assert(near(x-t[1]/2,1.5) and near(x+t[1]/2,hall and L+1.275 or (plan.config.terminus and L or L-1.5)))
     assert(not lines[y],"duplicate guide")
     lines[y]=true
     for _,p in ipairs(plan.platforms)do
      assert(math.abs(y-p.y)>(underpass and 1.6+.225 or .4+.225),"guide crosses stairs or planters")
     end
    end
   elseif id=="hall" then
    halls=halls+1
    assert(near(x,L+2.5) and near(t[1],1) and near(t[15],.25),"head not flush with platform end")
    assert(near(y-5*t[6],plan.minY) and near(y+5*t[6],plan.maxY),"incorrect dynamic width")
   elseif id=="lintel" then
    if near(x,L+.06) then
     assert(near(t[6],1) and near(t[15],.25),"incorrect platform lintel")
     joins[y]=true
    else
     assert(near(x,L+4.94) and math.abs(y)+.8<2.4*t[6],"street doorway blocked")
     street=true
    end
   elseif id=="screen" then
    if near(x,L+4.94)then assert(math.abs(y)-t[6]>.8,"screen blocks street")end
    if near(x,L+.06)then for _,track in ipairs(plan.tracks)do
     assert(math.abs(y-track.waitY)-t[6]>.25,"screen blocks track access")
    end end
   elseif id=="canopy" then
    roofs=roofs+1
    local key=string.format("%.0f",x)..":"..tostring(y+0.0)
    assert(expected[key] and near(t[1],1) and near(x%10,5),"missing/overlapping roof module "..key)
    expected[key]=nil
   elseif id=="post" then
    posts=posts+1
    assert(x>=3 and x<=L-3 and math.abs(x-L/2)>=(underpass and 13 or 2),"post in gate or stairs")
    supports[y]=true
    for _,other in ipairs(models)do
     local a=other.transf
     if math.abs(y-a[14])<1 then
      if other.id:find("bench_c_metal") then assert(math.abs(x-a[13])>1.17,"post through bench")end
      if other.id:find("trashcan_c_01") then assert(math.abs(x-a[13])>.38,"post through bin")end
     end
    end
   elseif id=="tickets" or id=="vending" or id=="bench" or id=="planter" then
    if x>L then
     local half=({tickets=1.325,vending=.75,bench=1.225,planter=1})[id]
     assert(hall and x>L+2.5 and math.abs(y)>half+.35,"blocked head walkway "..id)
    end
   end
   if hall and x>L then
    assert(not m.id:find("tree_bed_new") and (not m.id:find("apple_01") or near(t[15],.77)),
     "legacy tree inside hall")
   end
   if roof and x>0 and x<L then
    assert(not m.id:find("tram_pole_crossbar") and not m.id:find("small_new.mdl"),"legacy fixture inside canopy")
    if m.id:find("/tram_pole.mdl")then
     assert(y<plan.minY or y>plan.maxY,"mast through canopy")
     masts[x]=(masts[x] or 0)+1
    elseif m.id:find("/tram_wire.mdl") and near(t[1],0) and near(t[15],5.17)then
     spans[x]=true
    end
   end
  end
  assert(halls==(hall and 1 or 0),"wrong hall count")
  assert(compact==(underpass and plan.config.island and 1 or 0),"Compact selection")
  assert(front==hall and (not not bar)==hall,"hall guides")
  for _,track in ipairs(plan.tracks)do
   local y=plan.platforms[track.platform].y
   local guideY=y+(track.y<y and -1 or 1)*(underpass and 1.95 or 1.5)
   assert((not not lines[guideY])==(hall or roof),"missing or unwanted guide")
   if hall then assert(bar[1]<=guideY and bar[2]>=guideY and bar[1]<=0 and bar[2]>=0)end
  end
  assert(street==hall,"missing street doorway")
  for _,platform in ipairs(plan.platforms)do
   local row=assert(lamps[platform.y],"unlit platform")
   if underpass then
    for _,side in ipairs({-1,1})do
     local nearest=math.huge
     for _,lx in ipairs(row)do nearest=math.min(nearest,math.abs(lx-(L/2+side*10)))end
     assert(nearest<=10,("unlit stairs L=%d n=%d y=%.1f side=%d d=%f"):format(L,#plan.tracks,platform.y,side,nearest))
    end
   end
   if hall or roof then
    assert((troughs[platform.y] or 0)>=(L>=100 and 2 or 1),
     ("insufficient planting L=%d n=%d y=%.1f underpass=%s"):format(L,#plan.tracks,platform.y,tostring(underpass)))
   else assert(not troughs[platform.y])end
   assert(not hall or joins[platform.y],"missing platform lintel")
   assert(not roof or supports[platform.y],"unsupported canopy")
  end
  if roof then
   assert(next(masts),"missing suspension")
   for x,n in pairs(masts)do assert(n==2 and spans[x],"missing mast or wire")end
  end
  assert(roofs==(roof and L/10*#plan.platforms or 0) and (posts>0)==roof,"wrong canopy count")
 end
 local count=0
 for n=1,6 do for island=1,(n==1 and 1 or 2)do for i=1,5 do for kind=1,2 do for access=1,(kind==1 and 2 or 1)do
  local p={placement=2,stationType=kind,platformLength=i,ulrTrackCount=n,ulrIsland=island,
   ulrConnectionsFour=i%2+1,ulrConnectionsSix=(i-1)%3+1,turnback=i%2+1,fence=i%2+1,ulrPlatformAccess=access}
  local L=20+20*i
  local plan=network.plan{tracks=n,length=L,terminus=kind==2,island=island==2,platformSide=-1,connections=1}
  for _,track in ipairs(plan.tracks)do
   local py=plan.platforms[track.platform].y
   track.waitY=py+(track.y<py and -1.5 or 1.5)
  end
  local base=build({},p)
  for h=1,2 do for c=1,2 do
   p.ulrHall=h;p.ulrCanopy=c
   local result=build({},p)
   if c==1 and (h==1 or kind==1)then assert(equal(result,base),"default result changed")end
   assert(equal(base.snapPoint,result.snapPoint) and equal(base.edgeLists,result.edgeLists),"changed snap or ports")
   local sub,old=result.subconstructions[1],base.subconstructions[1]
   assert(equal(sub.laneLists,old.laneLists) and equal(sub.station,old.station),"changed routes or terminals")
   inspect(sub.models,plan,L,h==2 and kind==2,c==2,kind==1 and p.ulrPlatformAccess==1)
   count=count+1
  end end
 end end end end end
 for _,placement in ipairs({1,3})do
  local p={placement=placement,stationType=2,platformLength=3,ulrTrackCount=4}
  local before=build({},p)
  p.ulrHall=2;p.ulrCanopy=2
  assert(equal(before,build({},p)),"hidden settings changed other level")
 end
 print("PASS: "..count.." passenger hall/canopy layouts, routes, ports, lengths and menu isolation")
end
