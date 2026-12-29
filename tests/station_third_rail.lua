-- Use the actual passenger menu and update callbacks. No engine state or
-- lateral effect on the legacy station is required to exercise rendering.
return function(resource,equal)
 local desc=resource("configurable_light_rail_station.con.lua")
 local function callback(ref)
  local script,fn=ref.fileName:match("::/(.-)@(.+)$")
  return assert(resource(script..".lua")[fn])
 end
 local run=callback(desc.updateScript)
 local function build(p)return run(desc.updateScript.params,p)end
 assert(#desc.params==17,"Unexpected passenger test controls")
 local row=desc.params[17]
 assert(row.key=="ulrPowerSupply" and row.defaultIndex==1 and row.postConstructionModifiable)
 assert(row.name=="LR_STATION_POWER_SUPPLY" and equal(row.values,{"LR_STATION_OVERHEAD_WIRES","LR_STATION_THIRD_RAIL"}))
 assert(not row.checkEnabledScript,"Power supply must be available on all bundled layouts")
 for _,name in ipairs({"light_rail_station","underground_interchange_four_test"})do
  for _,other in ipairs(resource(name..".con.lua").params or {})do
   assert(other.key~=row.key,"Power supply leaked into legacy construction "..name)
  end
 end
 for _,capture in ipairs({{}, {passengerLighting=true}})do
  assert(equal(run(capture,{}),run(capture,{ulrPowerSupply=2})),"Power setting escaped the private passenger callback")
 end
 local root="mrnickert_ultimate_metro::/"
 local rail=root.."ulr_n01.mdl"
 local function native(path)
  local env={_=function(k)return k end}
  assert(loadfile(arg[1].."/"..path..".lua","t",env))()
  return env.data()
 end
 -- Compare the current game resources. S01d changes only the two track
 -- texture sizes and the established invisible overhead equipment.
 local style=resource("station_power.street.lua")
 local tram=native("tram_new.street")
 local town=native("town_new.street")
 for _,mat in pairs(tram.materials)do
  mat.name="::/infrastructure/street/tram/"..mat.name
 end
 local width=assert(loadfile(arg[1].."/ribbon_width.lua"))()
 for _,key in ipairs({"streetTramTrack","crossingTramTrack"})do
  assert(equal(tram.materials[key].size,{2,2}),"Native tram baseline changed")
  tram.materials[key].size={width,width}
 end
 tram.catenary=town.catenary
 for key,part in pairs(tram.catenary)do
  if type(part)=="table"then part.name=root.."ulr_rail_empty.mdl"
  else tram.catenary[key]=root.."ulr_rail_empty.mdl" end
 end
 tram.materials.catenary=town.materials.catenary
 tram.materials.catenary.name=root.."ulr_third_rail_wire.mtl"
 assert(equal(style,tram),"Unexpected station style, track scale or paving change")
 assert(#resource("ulr_rail_empty.mdl").lods[1].node.children==0)
 local variants={}
 for kind,name in pairs({through="tram_new",through_fenced="lightrail_fenced",
  terminus="lightrail_double",terminus_fenced="lightrail_station_approach",single="lightrail_single_station"})do
  local old=name..".street_template"
  local from=kind=="through" and native(old) or resource(old..".lua")
  local id="station_power_"..kind..".street_template"
  local to=resource(id..".lua")
  assert(to.roadType=="STREET" and #to.menuCategory.categories==0)
  assert(to.streetStyle==root.."station_power.street")
  from.streetStyle=to.streetStyle
  from.menuCategory=to.menuCategory
  from.description.name=to.description.name
  from.description.description=to.description.description
  assert(equal(from,to),"Station altered native street data, vehicles or fences: "..kind)
  variants[(kind=="through" and "::/infrastructure/street/tram/" or root)..old]=root..id
 end
 local overhead={
  ["::/assets/streets/tram_pole.mdl"]=true,["::/assets/streets/tram_pole_crossbar.mdl"]=true,
  [root.."tram_wire.mdl"]=true,[root.."tram_wire_isolator.mdl"]=true,
 }
 local function near(x,y)return math.abs(x-y)<1e-5 end
 -- Only the station approach strips opt out of collisions. Their geometry,
 -- materials, bounds and support LOD must match the free-track decoration.
 local portRail=root.."station_power_strip.mdl"
 local none={type="NONE",transf={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}}
 local free=resource("ulr_n01.mdl")
 assert(free.collider.type=="BOX" and equal(free.collider.params.halfExtents,{0,0,0}))
 free.collider=none
 assert(equal(free,resource("station_power_strip.mdl")),"Station strip differs beyond its collider")
 local ramp=resource("station_power_ramp.mdl")
 assert(equal(ramp.collider,none) and #ramp.lods==1)
 local lod=ramp.lods[1]
 assert(lod.visibleFrom==0 and lod.visibleTo==resource("ulr_n01.mdl").lods[2].visibleTo)
 assert(equal(lod.node.transf,{1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}))
 assert(#lod.node.children==3,"Only a central bed and two sloped shoulders belong in this model")
 local bounds=ramp.boundingInfo
 assert(equal(bounds.bbMin,{0,-4.8,-1.012}) and equal(bounds.bbMax,{10,4.8,.498}))
 local spans={}
 for i,part in ipairs(lod.node.children)do
  local mesh=({"bed_8","left","right_8"})[i]
  assert(part.mesh==root.."station_power_"..mesh..".msh" and equal(part.materials,{root.."ulr_rail_tram_underlay.mtl"}))
  local t=part.transf
  assert(near(t[2],0) and near(t[5],0) and near(t[9],0) and near(t[10],0))
  assert(near(t[13],0) and near(t[1]*6,10) and near(t[11]*2.4,.52))
  assert(not spans[t[14]],"Duplicate ballast section")
  spans[t[14]]=t
 end
 local bed=assert(spans[-4])
 local function top(t,x,y)return t[15]+t[3]*x/t[1]+t[7]*(y-t[14])/t[6]end
 for y0,y1 in pairs({[-4.8]=-4,[-4]=4,[4]=4.8})do
  local t=assert(spans[y0])
  assert(near(y0+4*t[6],y1),"Gap or overlap between shoulders and bed")
  for x=0,10,.5 do
   for _,y in ipairs({y0,(y0+y1)/2,y1})do
    local z=top(t,x,y)
    local bottom=z-2.4*t[11]
    assert(near(z,.008+.049*x-math.max(0,math.abs(y)-4)/1.6) and bottom<=0,"Incorrect ballast gradient")
    assert(bounds.bbMin[3]<=bottom+1e-6 and bounds.bbMax[3]>=z-1e-6)
    if math.abs(y)==4 then assert(near(z,top(bed,x,y)),"Open shoulder seam")end
    if math.abs(y)==4.8 then assert(z<=0,"Exposed vertical outside face")end
   end
  end
 end
 local function mastPad(m)
  local t=m.transf
  return m.id==root.."elevated_concrete.mdl" and near(t[1]*6,.5) and near(t[6]*4,.5)
   and near(math.abs(t[14]+.25),9.5) and near(t[11]*2.4,.35)
 end
 local function check(p,L)
  local base=build(p)
  p.ulrPowerSupply=2
  local third=build(p)
  assert(p.ulrPowerSupply==2)
  p.ulrPowerSupply=1
  assert(equal(base,build(p)),"Switching back must reproduce the complete old station")
  local remaining,lines={},{{},{}}
  local poles,wires,pads=0,0,0
  for _,m in ipairs(base.subconstructions[1].models)do
   assert(m.id~=rail and m.id~=portRail and m.id~=root.."station_power_ramp.mdl")
   if mastPad(m)then pads=pads+1
   elseif overhead[m.id]then
    if m.id:find("tram_pole",1,true)then poles=poles+1 end
    if m.id==root.."tram_wire.mdl"then wires=wires+1 end
   else remaining[#remaining+1]=m end
  end
  assert(poles>0 and wires>0 and (pads>0)==(p.ulrCanopy==2),"Invalid overhead reference")
  base.subconstructions[1].models=remaining
  local through=p.stationType==1
  local switches=not through or p.turnback==2
  local left=third.edgeLists[1].edges[1][1][1]
  local right=through and third.edgeLists[2].edges[2][1][1] or L
  local function height(x)
   if x<left+10 then return -.49*(x-left)/10 end
   if through and x>right-10 then return -.49*(right-x)/10 end
   return -.49
  end
  local other,ramps,rises={},{},{}
  for _,m in ipairs(third.subconstructions[1].models)do
   if m.id==rail or m.id==portRail then
    local t=m.transf
    assert((m.id==portRail)==(not near(t[3],0)),"Wrong third rail model on station approach")
    local side=t[14]<0 and 1 or 2
    -- R108 support projects in local +Y. It must face the median. Pole
    -- bottom at 0.488 m must touch the paving or the ramp itself.
    local throat=switches and near(t[3],0) and (t[13]<0 or t[13]>L)
    if throat then
     assert(near(math.abs(t[14]),.88),"External rail at switched approach")
     local at=t[13]<0 and -t[13] or t[13]-L
     assert(math.min(at,30-at)+1.5*math.abs(t[1])<=5,"Median strip blocks classic scissors")
     assert(near(t[15],-.49) and near(t[2],0) and near(t[5],0) and t[1]*t[6]>0)
    else
     assert(near(math.abs(t[14]),.88) and near(t[6],side==1 and 1 or -1))
     assert(near(t[2],0) and near(t[5],0) and t[1]*t[6]>0 and near(t[11],1))
     for _,u in ipairs({-1.5,0,1.5})do
      assert(near(t[15]+u*t[3],height(t[13]+u*t[1])),"Gap in profile height or wrong shear direction")
     end
     if near(t[3],0)then
      assert(t[15]+.488<=.0081 and t[15]+.488>=-.02 and t[15]+.498+.232>.20)
     else
      rises[#rises+1]=t
     end
     local half=1.5*math.abs(t[1])
     assert(half>=1 and half<=2,"Stretched or collapsed support spacing")
     local line=lines[side]
     line[#line+1]={t[13]-half,t[13]+half}
    end
   elseif m.id==root.."station_power_ramp.mdl" then
    local t=m.transf
    local side=t[1]
    assert((side==-1 or (through and side==1)) and not ramps[side],"Duplicate or misplaced ramp")
    local x=side==-1 and left+10 or right-10
    assert(equal(t,{side,0,0,0,0,side,0,0,0,0,1,0,x,0,0,1}),"Ramp outside 10m STREET edge")
    ramps[side]=t
   else
    assert(not overhead[m.id] and not mastPad(m) and m.id~=root.."station_power_footing.mdl","Orphan equipment")
    other[#other+1]=m
   end
  end
  assert(ramps[-1] and (not through or ramps[1]) and #rises==6*#third.edgeLists)
  for _,t in ipairs(rises)do
   local transform=assert(ramps[t[13]<0 and -1 or 1])
   for _,u in ipairs({-.085,.085})do
    local x=(t[13]+u*t[1]-transform[13])/transform[1]
    local top=bed[15]+x*bed[3]/bed[1]
    assert(x>=0 and x<=10 and near(top-(t[15]+u*t[3]+.488),.01),"Support detached from bed")
   end
  end
  third.subconstructions[1].models=other
  for i,edge in ipairs(third.edgeLists)do
   assert(edge.type=="STREET" and edge.params.tramTrackType=="ELECTRIC")
   local original=base.edgeLists[i].params
   assert(edge.params.type==assert(variants[original.type]),"Wrong station approach variant")
   original.type=edge.params.type
  end
  assert(equal(base,third),"Non-power state changed, including models, routes, STREET edges or snap points")
  -- The original central strips still stop at the crossover. Separately
  -- test the new extensions against vehicle lanes and fences.
  local crossings=through and p.ulrPlatformAccess==2
  local barred={}
  if switches then barred[#barred+1]={-30,0}end
  if crossings then
   barred[#barred+1]={.25,2.75}
   barred[#barred+1]={L-2.75,L-.25}
  end
  if through and switches then barred[#barred+1]={L,L+30}end
  for _,line in ipairs(lines)do
   table.sort(line,function(a,b)return a[1]<b[1]end)
   local last=left
   for _,segment in ipairs(line)do
    local a,b=segment[1],segment[2]
    assert(a>=last-1e-5 and b<=right+1e-5,"Rail overlap or overrun")
    for _,gap in ipairs(barred)do assert(b<=gap[1]+1e-5 or a>=gap[2]-1e-5,"Rail through crossover or crossing")end
    last=b
   end
   assert(#line>0 and near(line[1][1],left) and near(last,right),"Missing STREET boundary rail")
   for x=left+.125,right,.25 do
    local clear=true
    for _,gap in ipairs(barred)do if x>gap[1]-.5 and x<gap[2]+.5 then clear=false end end
    if clear then
     local covered=false
     for _,segment in ipairs(line)do if x>=segment[1]-1e-5 and x<=segment[2]+1e-5 then covered=true;break end end
     assert(covered,"Missing rail at "..x)
    end
   end
  end
 end
 local cases=0
 for i,L in ipairs({40,60,80,100,120})do for kind=1,2 do
  for turn=1,(kind==1 and 2 or 1)do for access=1,(kind==1 and 2 or 1)do
   for hall=1,(kind==2 and 2 or 1)do for roof=1,2 do for fence=1,2 do
    check({placement=2,stationType=kind,platformLength=i,ulrTrackCount=2,ulrIsland=1,
     turnback=turn,ulrPlatformAccess=access,ulrHall=hall,ulrCanopy=roof,fence=fence,seed=42},L)
    cases=cases+1
   end end end
  end end
 end end
 print("PASS: "..cases.." surface power round trips, STREET boundaries, pedestrian and switch gaps, legacy isolation.")
 assert(loadfile("tests/station_power_layouts.lua"))()(resource,equal,variants,overhead)
end
