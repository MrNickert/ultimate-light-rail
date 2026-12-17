return function(resource)
 local poleClearance=assert(loadfile(arg[1].."/tram_pole_clearance.lua"))()
 local api=require "mrnickert_ultimate_metro::/station_api_v1.lua"
 local function copy(v)
  if type(v)~="table" then return v end
  local r={};for k,x in pairs(v) do r[k]=copy(x) end;return r
 end
 local function equal(a,b,path)
  path=path or "result";assert(type(a)==type(b),path..": type")
  if type(a)~="table" then assert(a==b,path..": value");return end
  for k,v in pairs(a) do equal(v,b[k],path.."."..tostring(k)) end
  for k in pairs(b) do assert(a[k]~=nil,path..": extra key") end
 end
 local function functional(result)
  local r=copy(result);for _,sub in ipairs(r.subconstructions) do sub.models=nil end;return r
 end
 local contract=api.getContract()
 assert(contract.moduleLength==20 and contract.platformWidth==5 and contract.platformFloorHeight==0.25)
 assert(contract.fixedStairs and contract.fixedEntrances and contract.fixedRoutes)
 contract.moduleLength=99;assert(api.getContract().moduleLength==20)
 local kit=api.getDefaultKit();kit.components.shelter=false;assert(api.getDefaultKit().components.shelter=="default")
 for _,placement in ipairs({"surface","elevated","underground"}) do
  local bundled=api.getDefaultKit(placement)
  if placement=="underground" then assert(next(bundled.components)==nil,"native underground hall is a fixed core assembly")
  else
   assert(bundled.components.platform.model=="mrnickert_ultimate_metro::/platform20.mdl")
   assert(bundled.components.platform.moduleLength==20)
   for _,value in pairs(bundled.components) do assert(value~="default","bundled kits must declare models/absence explicitly") end
   if placement=="elevated" then
    assert(bundled.components.canopy.model=="mrnickert_ultimate_metro::/platform_roof20.mdl")
    assert(bundled.components.benches.entranceModel=="mrnickert_ultimate_metro::/elevated_entrance.mdl")
   else assert(bundled.components.canopy==false) end
  end
  local spec={apiVersion=1,placement=placement,stationType="through",platformLength=80,design=bundled}
  local explicit=api.buildStation(spec,{}, {seed=42})
  spec.design=api.getDefaultKit()
  equal(explicit,api.buildStation(spec,{}, {seed=42}),"default selectors resolve to the real bundled kit")
 end
 local platform=resource("platform20.mdl")
 assert(platform.boundingInfo.bbMax[1]==20)
 for _,lod in ipairs(platform.lods) do
  assert(lod.node.transf[1]==0.5 and math.abs(lod.node.transf[11]*1.1-0.25)<1e-8)
 end
 local roof=resource("platform_roof20.mdl")
 assert(roof.boundingInfo.bbMax[1]<20.1 and roof.boundingInfo.bbMax[3]==4.385)
 for _,lod in ipairs(roof.lods) do assert(lod.node.transf[1]==0.5 and lod.node.transf[15]==-1.1) end
 local light=roof.metadata.lightSourceList.lights[1]
 assert(light.transf[13]==10 and light.transf[15]==3.9)
 local removable={
  ["::/stations/street/small_stops/small_new.mdl"]=true,
  ["::/assets/vegetation/trees/apple_01/apple_01.mdl"]=true,
  ["::/assets/streets/tree_bed_new.mdl"]=true,
  ["::/assets/buildings/res/flower_pots/raised_bed_c.mdl"]=true,
  ["::/assets/vegetation/trees/azalea_01/azalea_01.mdl"]=true,
  ["::/assets/buildings/res/grd_frn/bench_c_metal.mdl"]=true,
  ["mrnickert_ultimate_metro::/elevated_entrance.mdl"]=true,
  ["::/assets/buildings/com/misc/trashcan_c_01.mdl"]=true,
  ["::/assets/buildings/res/garden_lamp/garden_lamp_c_stand.mdl"]=true,
  ["mrnickert_ultimate_metro::/elevated_platform_roof.mdl"]=true,
  ["::/assets/stations/rail/era_c_perron_pillar.mdl"]=true,
  ["::/assets/stations/rail/era_c_perron_holder.mdl"]=true,
 }
 for _,placement in ipairs({"surface","elevated"}) do for _,kind in ipairs({"through","terminus"}) do
  for _,L in ipairs({40,60,80,100,120}) do for _,fence in ipairs({false,true}) do
   local spec={apiVersion=1,placement=placement,stationType=kind,platformLength=L,fence=fence}
   local base=api.buildStation(spec,{}, {seed=42})
   spec.design={apiVersion=1,id="bare_station",components={shelter=false,canopy=false,trees=false,planters=false,benches=false,bins=false,lights=false}}
   local before=copy(spec)
   local bare=api.buildStation(spec,{}, {seed=42})
   equal(functional(base),functional(bare),"optional removals preserve all functional fields")
   equal(before,spec,"caller specification intact")
   for _,sub in ipairs(bare.subconstructions) do for _,m in ipairs(sub.models) do assert(not removable[m.id],"optional component really removed: "..m.id) end end
   spec.design={apiVersion=1,id="covered_station",components={
    platform={model="mrnickert_ultimate_metro::/platform20.mdl",moduleLength=20},
    canopy={model="mrnickert_ultimate_metro::/platform_roof20.mdl",moduleLength=20},
    shelter=false,trees=false,planters=false,
   }}
   before=copy(spec)
   local covered=api.buildStation(spec,{}, {seed=42})
   equal(before,spec,"custom components not mutated")
   equal(functional(base),functional(covered),"custom modules preserve all routes/stairs/terminals/terrain/costs")
   local roofs,platforms,posts=0,0,0
   for _,sub in ipairs(covered.subconstructions) do for _,m in ipairs(sub.models) do
    local t=m.transf
    if m.id=="mrnickert_ultimate_metro::/platform_roof20.mdl" then
     roofs=roofs+1;assert(t[1]==1 and t[6]==1 and t[11]==1,"never stretch authored 20m roof modules")
     assert(t[13]>=0 and t[13]+20<=L and math.abs(t[14])==6.5)
     assert(t[15]==(placement=="elevated" and 12.25 or 0.25))
    elseif m.id=="mrnickert_ultimate_metro::/platform20.mdl" then
     platforms=platforms+1;assert(t[1]==1 and t[6]==1 and t[11]==1,"never stretch authored 20m platform modules")
     local centre=L/2
     if placement=="elevated" then assert(t[13]+20<=centre-9+1e-6 or t[13]>=centre+9-1e-6,"plain platforms clear elevated stair shafts")
     elseif kind=="through" then assert(t[13]+20<=centre-20+1e-6 or t[13]>=centre+20-1e-6,"fixed underpass module stays intact") end
    elseif m.id=="mrnickert_ultimate_metro::/surface_platform.mdl" then
     assert(math.abs(t[11]*1.1-0.25)<1e-8,"core infills meet custom 20m floor height")
    elseif m.id=="::/assets/stations/rail/era_c_perron_pillar.mdl" then
     posts=posts+1
     if placement=="surface" and kind=="through" then assert(math.abs(t[13]-L/2)>=11,"roof post clears fixed underpass opening") end
    elseif m.id=="::/assets/streets/tram_pole_crossbar.mdl" and placement=="surface" then
     assert(math.abs(t[14])==9.8,"mast outside new surface canopy")
     local crossing=false
     for _,hanger in ipairs(sub.models)do if hanger.id=="mrnickert_ultimate_metro::/tram_wire_isolator.mdl" and math.abs(hanger.transf[13]-t[13])<1e-6 and math.abs(hanger.transf[14])<1e-6 then crossing=true end end
     local armY=t[14]+(crossing and 3.13368 or 2.9)*t[6]
     assert(math.abs(crossing and armY or math.abs(armY)-2.5)<1e-6,"main/crossover arm reaches its actual hanger column")
     assert(math.abs(t[15]+poleClearance.armUnderZ*t[11]-(4.82+.35))<1e-6,
      "actual native underside must touch isolator top without a rounded-datum gap")
     assert(t[15]+poleClearance.minArmZ*t[11]>0.25+roof.boundingInfo.bbMax[3]+0.5,
      "native crossbar clears the surface canopy by at least 0.5m, including approach masts")
    end
   end end
   assert(roofs==2*L/20 and posts>=4)
   local plainLength=placement=="elevated" and L/2-9 or (kind=="through" and L/2-20 or L)
   assert((platforms>0)==(plainLength>=20),"authored modules only when the fixed geometry leaves at least 20m")
  end end
 end end
 local function covers(segments,first,last)
  table.sort(segments,function(a,b)return a[1]<b[1]end)
  for _,segment in ipairs(segments) do
   assert(math.abs(segment[1]-first)<1e-8,"gap or overlap between geometry segments")
   first=segment[2]
  end
  assert(math.abs(first-last)<1e-8,"geometry must reach the end of its range")
 end
 -- Exercise the actual Arcspan model IDs with both the original and opt-in
 -- contracts. Infill models have the dedicated footprints from the kit guide.
 local arcspan="mrnickert_arcspan_light_rail::/arcspan/"
 local platformId=arcspan.."platform/platform20.mdl"
 local canopyId=arcspan.."canopy/glass20.mdl"
 local stripId=arcspan.."platform/stair_strip.mdl"
 local headId=arcspan.."platform/terminus_head.mdl"
 for _,fit in ipairs({false,true}) do
 for _,placement in ipairs({"surface","elevated"}) do
  local elevated=placement=="elevated"
  for _,variant in ipairs({{"through",false,1},{"through",true,1},{"through",true,2},{"terminus",false,1}}) do
   local kind,turnback,access=table.unpack(variant)
   for _,L in ipairs({40,60,80,100,120}) do
    local spec={apiVersion=1,placement=placement,stationType=kind,platformLength=L,turnback=turnback,
     design={apiVersion=1,id="external_geometry",components={
      platform={model=platformId,moduleLength=20,scaleLength=fit or nil,scaleWidth=fit and elevated or nil,
       stairStripModel=fit and elevated and stripId or nil,terminusHeadModel=fit and headId or nil},
      canopy={model=canopyId,moduleLength=20,scaleLength=fit or nil},
     }}}
    local params={seed=42,ulrPlatformAccess=access}
    local custom=api.buildStation(spec,{},params)
    spec.design=nil
    equal(functional(custom),functional(api.buildStation(spec,{},params)),"external geometry preserves functional fields")
    local sub=custom.subconstructions[1]
    local approach=turnback and 30 or 10
    local first=elevated and (kind=="terminus" and -30 or -approach) or 0
    local last=elevated and (kind=="terminus" and L+4 or L+approach) or L
    local stairFirst,stairLast=L/2-9,L/2+9
    local floor=elevated and 12.25 or 0.25
    local head=0
    for _,side in ipairs({-1,1}) do
     local canopy,inner,outer,centreBefore,centreAfter={},{},{},{},{}
     for _,model in ipairs(sub.models) do
      local t=model.transf
      local id=model.id
      local x,y=t[13],t[14]
      if y==side*6.5 and (id==canopyId or id=="mrnickert_ultimate_metro::/elevated_platform_roof.mdl") then
       local authored=id==canopyId
       local span=(authored and 20 or 40)*t[1]
       assert(t[15]+(authored and 0 or 1.1)==floor,"roof sections share the canopy origin")
       if fit then assert(authored and t[1]>0 and t[1]<=1 and t[6]==1 and t[11]==1)
       elseif authored then assert(t[1]==1 and t[6]==1 and t[11]==1 and x>=0 and x+span<=L)
       else assert(x+span<=0 or x>=L,"core roof infill is outside the boarding span") end
       canopy[#canopy+1]={x,x+span}
      end
      if id==headId then
       assert(kind=="terminus" and x==L and y==0 and t[1]==1 and t[6]==1 and t[11]==1)
       assert(t[15]+0.25==floor)
       if side==1 then head=head+1 end
      elseif id==stripId then
       assert(elevated and x==stairFirst and t[1]==1 and t[6]==1 and t[11]==1 and t[15]+0.25==floor)
       if y*side>0 then
        local band=math.abs(y)
        assert(math.abs(band-4.65)<1e-8 or math.abs(band-8.35)<1e-8)
        local segments=band<6.5 and inner or outer
        segments[#segments+1]={x,stairLast}
       end
      elseif id==platformId or id=="mrnickert_ultimate_metro::/surface_platform.mdl" then
       local authored=id==platformId
       if fit then assert(authored and t[1]>0 and t[1]<=1 and t[6]==1 and t[11]==1)
       elseif authored then assert(t[1]==1 and t[6]==1 and t[11]==1 and x>=0 and x+20<=L) end
       if side==1 and t[2]>0 then
        assert(kind=="terminus" and not elevated and x+t[5]*2.5==L and x-t[5]*2.5==L+5)
        assert(y==-9 and y+t[2]*40==9 and math.abs(t[11]*1.1-floor)<1e-8)
        head=head+1
       elseif side==1 and y==0 and t[1]>0 then
        assert(kind=="terminus" and elevated and x==L and x+t[1]*40==last and t[6]*5==8)
        assert(math.abs(t[15]+t[11]*1.1-floor)<1e-8)
        head=head+1
       elseif y*side>0 and t[2]==0 then
        local span=(authored and 20 or 40)*t[1]
        local minY,maxY=math.abs(y)-2.5*t[6],math.abs(y)+2.5*t[6]
        assert(math.abs(t[15]+(authored and 0.25 or 1.1*t[11])-floor)<1e-8)
        if elevated and x<stairLast-1e-8 and x+span>stairFirst+1e-8 then
         assert(maxY<=5.3+1e-8 or minY>=7.7-1e-8,"platform model cannot cover the stair opening")
        end
        local segment={x,x+span}
        if minY<=4.65 and maxY>=4.65 then inner[#inner+1]=segment end
        if minY<=8.35 and maxY>=8.35 then outer[#outer+1]=segment end
        if minY<=6.5 and maxY>=6.5 then
         local centre=x+span<=stairFirst+1e-8 and centreBefore or centreAfter
         centre[#centre+1]=segment
        end
       end
      elseif id=="mrnickert_ultimate_metro::/surface_underpass.mdl" and y*side>0 then
       assert(not elevated and kind=="through" and access==1 and x==L/2-20)
       inner[#inner+1]={x,x+40};outer[#outer+1]={x,x+40}
      end
     end
     covers(canopy,first,last)
     covers(inner,first,last)
     covers(outer,first,last)
     if elevated then
      covers(centreBefore,first,stairFirst)
      covers(centreAfter,stairLast,last)
     end
    end
    assert(head==(kind=="terminus" and 1 or 0),"one flush Terminus head joins the side platforms")
   end
  end
 end
 end
 -- Automatic fitting keeps the complete 40 m native underpass even when
 -- a kit allows width scaling. Elevated surrounds and heads still use the kit.
 local autoPlatform="test_kit::/repeatable_platform.mdl"
 local stairsId="mrnickert_ultimate_metro::/surface_underpass_stairs.mdl"
 local nativeUnderpassId="mrnickert_ultimate_metro::/surface_underpass.mdl"
 local stairModel=resource("surface_underpass_stairs.mdl")
 equal(stairModel.collider,resource("surface_underpass.mdl").collider,"same underpass placement envelope")
 local glass,treads=0,0
 for _,node in ipairs(stairModel.lods[1].node.children) do
  local t=node.transf
  if node.name:find("stair_glass",1,true) then glass=glass+1
  elseif node.name:find("_tread_",1,true) then
   treads=treads+1
   assert(t[13]>=13.75 and t[13]+6*t[1]<=26.25+1e-8)
   assert(t[15]<1.1 and t[15]>-2.9 and t[14]==-0.95 and t[6]*4==1.9)
  else assert(t[15]<1.1 or 4*t[6]<=0.05) end
 end
 assert(glass==3 and treads==38,"separate stairs include both flights and original guards")
 for _,placement in ipairs({"surface","elevated"}) do
  local elevated=placement=="elevated"
  for _,kind in ipairs({"through","terminus"}) do
   for _,L in ipairs({40,60,80,100,120}) do
    local platform={model=autoPlatform,moduleLength=20,scaleLength=true,scaleWidth=true}
    local spec={apiVersion=1,placement=placement,stationType=kind,platformLength=L,
     design={apiVersion=1,id="automatic_fit",components={platform=platform}}}
    local params={seed=42}
    local auto=api.buildStation(spec,{},params)
    platform.scaleWidth=false
    local lengthOnly=api.buildStation(spec,{},params)
    platform.scaleWidth=nil
    equal(lengthOnly,api.buildStation(spec,{},params),"omitted width keeps the length-only fallback")
    equal(functional(auto),functional(lengthOnly),"automatic infill is visual only")
    local count={head=0,strip=0,stairs=0,native=0}
    local legacyStairs={}
    for _,model in ipairs(lengthOnly.subconstructions[1].models) do
     if model.id==nativeUnderpassId then legacyStairs[model.transf[14]]=model.transf end
    end
    local x0=L/2-20
    local mouths=elevated and {{L/2-9,L/2+9,1.2}} or {{x0+13.75,x0+17,1},{x0+23,x0+26.25,1}}
    local width=mouths[1][3]
    local strips={{},{}}
    for _,model in ipairs(auto.subconstructions[1].models) do
     local t=model.transf
     assert(model.id~=stairsId and model.id~="mrnickert_ultimate_metro::/surface_underpass_infill.mdl",
      "do not split the native underpass or overlay its floor")
     if model.id==nativeUnderpassId then
      count.stairs=count.stairs+1
      equal(t,legacyStairs[t[14]],"native module retains its exact transform")
      assert(t[13]==x0 and math.abs(t[14])==6.5)
      legacyStairs[t[14]]=nil
      if t[14]>0 then
       for _,segments in ipairs(strips) do segments[#segments+1]={x0,x0+40} end
      end
     elseif model.id==autoPlatform then
      assert(t[11]==1 and t[15]==(elevated and 12 or 0))
      if t[2]>0 then
       count.head=count.head+1
       local depth,span=elevated and 4 or 5,elevated and 8 or 18
       assert(t[13]+2.5*t[5]==L and t[13]-2.5*t[5]==L+depth)
       assert(t[14]==-span/2 and t[14]+20*t[2]==span/2)
      elseif kind=="through" or elevated then
       local x,y,finish=t[13],math.abs(t[14]),t[13]+20*t[1]
       local half=2.5*t[6]
       assert(elevated or finish<=x0+1e-8 or x>=x0+40-1e-8,"kit floor overlaps the complete underpass")
       for _,mouth in ipairs(mouths) do
        if x<mouth[2]-1e-8 and finish>mouth[1]+1e-8 then
         assert(y+half<=6.5-width+1e-8 or y-half>=6.5+width-1e-8,"floor intersects a stair mouth")
         assert(math.abs(t[6]*5-(2.5-width))<1e-8)
         assert(math.abs(math.abs(y-6.5)-(2.5+width)/2)<1e-8)
         assert(x==mouth[1] and math.abs(finish-mouth[2])<1e-8)
         count.strip=count.strip+1
        end
       end
       if t[14]>0 then
        for i,probe in ipairs({4.4,8.6}) do
         if probe>y-half and probe<y+half then strips[i][#strips[i]+1]={x,finish} end
        end
       end
      end
     elseif model.id=="mrnickert_ultimate_metro::/surface_platform.mdl" then
      count.native=count.native+1
     end
    end
    assert(count.native==0)
    assert(count.head==(kind=="terminus" and 1 or 0))
    assert(count.stairs==((not elevated and kind=="through") and 2 or 0))
    assert(next(legacyStairs)==nil and count.strip==(elevated and 4 or 0))
    if elevated or kind=="through" then
     for _,segments in ipairs(strips) do
      covers(segments,elevated and (kind=="terminus" and -30 or -10) or 0,
       elevated and (kind=="terminus" and L+4 or L+10) or L)
     end
    end
    if not elevated and kind=="through" then
     platform.scaleWidth=true
     params.ulrPlatformAccess=2
     for _,model in ipairs(api.buildStation(spec,{},params).subconstructions[1].models) do
      assert(model.id~=stairsId and model.id~=nativeUnderpassId,"at-grade crossing needs no stair geometry")
     end
    end
   end
  end
 end
 -- Shelters must also fit when a short station retains its default shelter
 -- under a new roof. Reference shelter minY=-1.08571, maxY=1.30928;
 -- canopy column radius=0.166464m and outer elevated railing is y=9.25.
 for _,placement in ipairs({"surface","elevated"}) do
  local spec={apiVersion=1,placement=placement,stationType="through",platformLength=40,
   design={apiVersion=1,id="shelter_clearance",components={
    canopy={model="mrnickert_ultimate_metro::/platform_roof20.mdl",moduleLength=20}}}}
  if placement=="elevated" then spec.design.components.shelter={model="test_kit::/shelter.mdl"} end
  local count=0
  for _,sub in ipairs(api.buildStation(spec).subconstructions) do for _,m in ipairs(sub.models) do
   if m.id=="::/stations/street/small_stops/small_new.mdl" or m.id=="test_kit::/shelter.mdl" then
    count=count+1;local y=math.abs(m.transf[14])
    assert(y-1.08571>6.5+0.166464,"shelter clears native canopy columns")
    assert(y+1.30928<9.25,"shelter inside outer safety railing")
   end
  end end
  assert(count==2)
 end
 local valid={apiVersion=1,placement="surface",stationType="through",platformLength=80}
 for _,c in ipairs({{platform=false},{canopy=true},{platform={model="x::/p.mdl",moduleLength=40}},
  {canopy={model="x::/r.mdl",moduleLength=10}},{trees={model="tree.mdl"}},
  {trees={model="x::/t.mdl",x=1}},{stairs=false},{benches={model="x::/b.mdl",entranceModel="missing.mdl"}}}) do
  valid.design={apiVersion=1,id="invalid",components=c}
  local ok,err=pcall(api.buildStation,valid)
  assert(not ok and tostring(err):find("Ultimate Light Rail API v1:",1,true))
 end
 valid.design={apiVersion=1,id="invalid",components={},assets={}}
 assert(not pcall(api.buildStation,valid),"no ambiguous old/new design forms")
 valid.placement="underground";valid.design={apiVersion=1,id="invalid",components={trees=false}}
 assert(not pcall(api.buildStation,valid),"underground hall explicitly fixed in v1")
 local env=setmetatable({},{__index=_G})
 assert(loadfile("examples/contract_station/content/kit_example.script.lua","t",env))()
 for appearance=1,2 do
  local result=env.data().updateFn({}, {length=3,layout=1,appearance=appearance,seed=42})
  local roofs=0
  for _,sub in ipairs(result.subconstructions) do for _,m in ipairs(sub.models) do
   if m.id=="ulr_contract_example::/example_roof20.mdl" then roofs=roofs+1 end
  end end
  assert(roofs==(appearance==1 and 8 or 0),"independent example changes actual components")
 end
 for _,bad in ipairs({
  {canopy={model=canopyId,moduleLength=20,scaleLength="yes"}},
  {canopy={model=canopyId,moduleLength=20,scaleWidth=true}},
  {platform={model=platformId,moduleLength=20,scaleWidth="yes"}},
  {shelter={model=canopyId,scaleLength=true}},
  {platform={model=platformId,moduleLength=20,stairStripModel=stripId}},
  {platform={model=platformId,moduleLength=20,terminusHeadModel="unqualified.mdl"}},
 }) do
  local ok=pcall(api.buildStation,{apiVersion=1,placement="surface",stationType="terminus",platformLength=80,
   design={apiVersion=1,id="invalid_fit",components=bad}},{},{seed=42})
  assert(not ok,"reject invalid fitting options")
 end
 print("PASS: component contract, Arcspan fit, elevated surrounds and heads, intact native underpasses and identical functional output.")
end
