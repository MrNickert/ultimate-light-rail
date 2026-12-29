-- S02 power choice. Derive platform sides from actual waiting and vehicle
-- lanes, not from the generator's platform placement or drawing direction.
return function(resource,equal,variants,overhead)
 local clearance=assert(loadfile("tests/station_switch_clearance.lua"))()
 local underground=assert(loadfile("tests/station_power_underground.lua"))()
 local root="mrnickert_ultimate_metro::/"
 local function near(x,y)return math.abs(x-y)<1e-5 end
 local function sign(x)return x<0 and -1 or 1 end
 local portRail=root.."station_power_strip.mdl"
 local function isRail(id)return id==root.."ulr_n01.mdl" or id==portRail end
 -- Single and paired ports share the same grade. Their centre and right
 -- shoulder meshes use different UVs to preserve the texture scale.
 local singleBed=resource("station_power_single_ramp.mdl")
 local paired=resource("station_power_ramp.mdl")
 local spans=paired.lods[1].node.children
 spans[1].mesh=root.."station_power_bed_3.msh"
 spans[3].mesh=root.."station_power_right_3.msh"
 spans[1].transf[6]=3/4
 spans[1].transf[14]=-1.5
 spans[2].transf[14]=-2.3
 spans[3].transf[14]=1.5
 paired.boundingInfo.bbMin[2]=-2.3
 paired.boundingInfo.bbMax[2]=2.3
 assert(equal(singleBed,paired),"Incorrect single-port bed geometry or collider")
 local function project(origin,dx,dy,x,y)
  x,y=x-origin[1],y-origin[2]
  return dx*x+dy*y,dx*y-dy*x
 end
 local function station(name)
  local desc=resource(name..".con.lua")
  local row=desc.params[#desc.params]
  assert(row.key=="ulrPowerSupply" and row.defaultIndex==1 and not row.checkEnabledScript)
  assert(row.postConstructionModifiable and equal(row.values,{"LR_STATION_OVERHEAD_WIRES","LR_STATION_THIRD_RAIL"}))
  local ref=desc.updateScript
  local script,fn=ref.fileName:match("::/(.-)@(.+)$")
  local run=assert(resource(script..".lua")[fn])
  return function(p)return run(ref.params,p)end
 end
 local function platform(sub,terminal,rails,bare,L,crossing,below)
  local vehicle=terminal.vehicleNode
  local track=sub.laneLists[vehicle[1]+1].nodes
  local origin=track[vehicle[2]+1][1]
  local dx=track[#track][1][1]-track[1][1][1]
  local dy=track[#track][1][2]-track[1][1][2]
  local norm=math.sqrt(dx*dx+dy*dy)
  dx,dy=dx/norm,dy/norm
  local ref=terminal.personEdges[1]
  local pax=sub.laneLists[ref[1]+1].nodes[2*ref[2]+1][1]
  local _,y=project(origin,dx,dy,pax[1],pax[2])
  -- The outer fence sits only 1.5 m from the track centre. The support
  -- faces inwards there so its entire base clears the boundary.
  local target=-sign(y)*((bare or below) and 1.36 or 1.62)
  local segments={}
  for _,t in ipairs(rails)do
   local along,offset=project(origin,dx,dy,t[13],t[14])
   if near(t[15],origin[3]-.49) and math.abs(along)<L/2-1e-5 and math.abs(offset)<2 then
    assert(near(offset,target),"Rail is missing, on the passenger side, or conflicts with the outer fence")
    local half=1.5*math.abs(dx*t[1]+dy*t[2])
    assert(near(dx*t[2]-dy*t[1],0) and near(t[3],0) and half>=1 and half<=2)
    assert(near(dx*t[6]-dy*t[5],sign(target)*((bare or below) and -1 or 1)),"Support on wrong side of rail")
    segments[#segments+1]={along-half,along+half}
   end
  end
  table.sort(segments,function(a,b)return a[1]<b[1]end)
  local extent=L/2-(crossing and 3 or 0)
  local cursor=-extent
  for _,s in ipairs(segments)do
   assert(near(s[1],cursor),"Platform rail gap, overlap or blocked pedestrian crossing")
   cursor=s[2]
  end
  assert(near(cursor,extent),"Incomplete rail at platform end")
 end
 local function ports(base,third,rails,ramps,p,n,levels)
  assert(#ramps==#third.edgeLists)
  local through=p.stationType==1 or levels
  local groups=#third.edgeLists/(through and 2 or 1)
  local continuous=through and not levels and not p.ulrCombiTracks and p.turnback==1
  local pairs=continuous and (n>=2*groups and math.max(0,3*groups-n) or math.max(0,n-groups)) or 0
  local outsidePorts,expectedStrips=0,0
  for i,edge in ipairs(third.edgeLists)do
   local original=base.edgeLists[i].params
   assert(edge.type=="STREET" and edge.params.tramTrackType=="ELECTRIC")
   assert(edge.params.type==assert(variants[original.type]),"Non-equivalent port profile")
   original.type=edge.params.type
   local single=original.type==root.."station_power_single.street_template"
   expectedStrips=expectedStrips+(single and 3 or 6)
   local outside=edge.snapNodes[1]+1
   local a,b=edge.edges[3-outside][1],edge.edges[outside][1]
   local dx,dy=(b[1]-a[1])/10,(b[2]-a[2])/10
   assert(near(dx*dx+dy*dy,1) and near(a[3],b[3]))
   local matches=0
   for _,m in ipairs(ramps)do
    local t=m.transf
    if near(t[13],a[1]) and near(t[14],a[2]) and near(t[15],a[3])then
     assert(near(t[1],dx) and near(t[2],dy) and near(t[5],-dy) and near(t[6],dx))
     assert((m.id==root.."station_power_single_ramp.mdl")==single)
     matches=matches+1
    end
   end
   assert(matches==1,"Missing or duplicate ramp")
   -- Project onto the real STREET edge, including rotated underground
   -- levels. All three contiguous thirds on each lane must be present.
   local rows={}
   for _,t in ipairs(rails)do
    local along,y=project(a,dx,dy,t[13],t[14])
    if along>0 and along<10 and math.abs(y)<5 and math.abs(t[15]-a[3])<1 then
     local half=1.5*math.abs(t[1]*dx+t[2]*dy)
     assert(near(half,10/6) and near(t[15]-a[3],-.49+.049*along))
     assert(near(t[3],.049*(t[1]*dx+t[2]*dy)),"Reversed slope at port")
     local line=sign(y)
     local slot=math.floor(along*3/10)+1
     assert(near(along-half,(slot-1)*10/3) and near(along+half,slot*10/3),"Gap or overrun at port")
     rows[line]=rows[line] or {}
     assert(not rows[line][slot],"Overlapping third rail at port")
     rows[line][slot]=true
     if single then assert(near(math.abs(y),1.36+.026*along),"Bad taper at single port")
     elseif continuous and p.placement==1 then assert(near(math.abs(y),1.14-.026*along),"Bad taper at straight underground port")
     else assert(near(math.abs(y),.88) or near(math.abs(y),4.12),"Bad lateral offset at double port")end
     if not single and math.abs(y)>3 then outsidePorts=outsidePorts+1 end
     local bracket=dx*t[6]-dy*t[5]
     local towardTrack=continuous and p.placement==1
     assert(sign(bracket)==(towardTrack and line or -line),"Wrong direction of port support")
    end
   end
   local count=0
   for _,line in ipairs({-1,1})do
    local slots=rows[line]
    if slots then
     assert(slots[1] and slots[2] and slots[3],"Incomplete 10 m port rail")
     count=count+1
    end
   end
   assert(count==(single and 1 or 2),"Incorrect number of port rails")
  end
  local strips=0
  for _,t in ipairs(rails)do if not near(t[3],0)then strips=strips+1 end end
  assert(strips==expectedStrips,"Unexpected strip outside station ports")
  assert(outsidePorts==(p.ulrIsland==2 and p.placement~=1 and 12*pairs or 0),"Expected outer rails only on continuous island pairs")
  if (p.placement==2 or p.placement==3) and not (n==1 and continuous) and pairs<groups then
   clearance(third,rails,p,n)
  elseif pairs==0 and not levels and p.placement~=1 then
   local flat=0
   for _,t in ipairs(rails)do if near(t[3],0)then flat=flat+1 end end
   local expected=0
   for i=1,n do
    local index=levels and p["levelLength"..math.ceil(i/2)] or p.platformLength
    local cut=through and p.placement==2 and p.ulrPlatformAccess==2 and 6 or 0
    expected=expected+math.floor((20+20*index-cut)/3+.5)
   end
   assert(flat==expected,"Unexpected third rail inside a switch throat")
  end
 end
 -- Inspect actual concrete, including feet straddling several abutting
 -- deck slices. The underlying collision slabs have no overlapping area.
 local function supported(t,deck)
  local area=0
  assert(near(t[1]*6,.24) and near(t[6]*4,.32) and near(t[2],0) and near(t[5],0))
  for _,s in ipairs(deck)do
   local dx=math.min(t[13]+.24,s[13]+s[1]*6)-math.max(t[13],s[13])
   local dy=math.min(t[14]+.32,s[14]+s[6]*4)-math.max(t[14],s[14])
   if dx>0 and dy>0 then area=area+dx*dy end
  end
  assert(near(area,.24*.32),string.format("Incomplete deck below footing at %.3f %.3f area %.6f",t[13],t[14],area))
 end
 local function check(build,p,n,levels)
  local original=build(p)
  p.ulrPowerSupply=2
  local third=build(p)
  assert(p.ulrPowerSupply==2)
  p.ulrPowerSupply=1
  assert(equal(original,build(p)),"Overhead restoration must reproduce the whole station")
  local sub=third.subconstructions[1]
  local deck={}
  if p.placement==3 then
   local ground={}
   for k,v in pairs(p)do ground[k]=v end
   ground.placement,ground.ulrPlatformAccess,ground.ulrPowerSupply=2,1,2
   local surface={}
   for _,m in ipairs(build(ground).subconstructions[1].models)do
    if isRail(m.id) then surface[#surface+1]=m.transf end
   end
   local count=0
   for _,m in ipairs(sub.models)do
    local t=m.transf
    if isRail(m.id) then
     count=count+1
     local s=assert(surface[count],"Unexpected elevated span")
     for k=1,16 do assert(near(s[k]+(k==15 and 12 or 0),t[k]),"Elevated rail diverges from equivalent Surface")end
    elseif m.id==root.."elevated_concrete.mdl" and near(t[15],11.96) then
     assert(near(t[2],0) and near(t[5],0) and t[1]>0 and t[6]>0)
     deck[#deck+1]=t
    end
   end
   assert(count==#surface,"Missing elevated spans")
  end
  local plain=original.subconstructions[1]
  local below=levels or p.placement==1
  if below then underground(original,third,p,levels,clearance)end
  local keep,rest,rails,ramps={},{},{},{}
  for _,m in ipairs(plain.models)do
   local t=m.transf
   local pad=m.id==root.."elevated_concrete.mdl" and near(2.4*t[11],.35)
      and ((near(6*t[1],.5) and near(4*t[6],.5)) or (near(6*t[1],1) and (near(4*t[6],1) or near(4*t[6],1.2))))
   if not overhead[m.id] and not pad then keep[#keep+1]=m end
  end
  local feet=0
  for _,m in ipairs(sub.models)do
   assert(not overhead[m.id],"Visible overhead model in third rail mode")
   if isRail(m.id) then
    assert((m.id==portRail)==(not near(m.transf[3],0)),"Port model on wrong strip")
    rails[#rails+1]=m.transf
   elseif m.id==root.."station_power_ramp.mdl" or m.id==root.."station_power_single_ramp.mdl" then
    ramps[#ramps+1]=m
   elseif m.id==root.."station_power_footing.mdl" then
    assert(p.placement==3 or below,"Unexpected footing on Surface")
    local t=m.transf
    local r=rails[#rails]
    assert(near(r[3],0) and near(t[15],r[15]+.49) and near(t[11]*2.4,below and .12 or .05))
    assert(near(t[13]+3*t[1]+2*t[5],r[13]+.288*r[5]) and near(t[14]+3*t[2]+2*t[6],r[14]+.288*r[6]))
    if not below then supported(t,deck)end
    feet=feet+1
   else rest[#rest+1]=m end
  end
  plain.models=keep
  sub.models=rest
  local seated=0
  for _,t in ipairs(rails)do if near(t[15],11.51) or (below and near(t[3],0))then seated=seated+1 end end
  assert(feet==seated,"Missing support seat")
  ports(original,third,rails,ramps,p,n,levels)
  assert(equal(original,third),"Unexpected change to routes, models, stations or native connections")
  assert(#sub.station.terminals==n)
  local island=p.placement~=1 and n>1 and p.ulrIsland==2
  local crossing=p.placement==2 and p.stationType==1 and p.ulrPlatformAccess==2
  for i,terminal in ipairs(sub.station.terminals)do
   local bare=not levels and ((i==1 and island) or (i==n and (n%2==1)~=island))
   local index=levels and p["levelLength"..math.ceil(i/2)] or p.platformLength
   local extra=n==2 and not island and not crossing and p.stationType==1 and p.turnback==1 and not p.ulrCombiTracks and 20 or 0
   platform(sub,terminal,rails,bare,20+20*index+extra,crossing,below)
  end
 end
 local cases=0
 local function run(name,build,p,n,levels)
  local ok,err=xpcall(function()check(build,p,n,levels)end,debug.traceback)
  if not ok then
   local details={}
   for k,v in orderedPairs(p)do details[#details+1]=k.."="..v end
   error(name.." "..table.concat(details," ").."\n"..err)
  end
  cases=cases+1
 end
 for _,name in ipairs({"configurable_light_rail_station","cargo_light_rail_station","combi_light_rail_station"})do
  local build=station(name)
  local mixed=name=="combi_light_rail_station"
  for placement=2,3 do for n=mixed and 2 or 1,6 do
   for island=1,(n==1 and 1 or 2)do for op=1,3 do
    for connections=1,(n<4 and 1 or n==4 and 2 or 3)do
     local p={placement=placement,stationType=op==1 and 2 or 1,turnback=op==3 and 2 or 1,
      ulrTrackCount=n,ulrCombiTracks=mixed and n or nil,ulrIsland=island,ulrConnectionsFour=connections,ulrConnectionsSix=connections,
      platformLength=1+cases%5,ulrHall=2,ulrCanopy=1+cases%2,ulrPlatformAccess=1+cases%2,ulrStreetAlignment=1+cases%2,
      seed=42,fence=1+(cases//2)%2}
     if mixed then p["ulrCargoTracks"..n]=1+cases%(n-1)end
     run(name,build,p,n)
    end
   end end
  end end
  for depth=1,4 do for angle=1,4 do for op=1,3 do
   run(name,build,{placement=1,depth=depth,ulrUndergroundAngle=angle,ulrTrackCount=6,ulrCombiTracks=mixed and 6 or nil,ulrIsland=2,
      stationType=op==1 and 2 or 1,turnback=op==3 and 2 or 1,platformLength=1+cases%5,seed=42},2)
  end end end
 end
 -- Exercise both mirrored switch throats next to the pedestrian gap.
 local passenger=station("configurable_light_rail_station")
 for connections=2,3 do for access=1,2 do
  run("five-track island",passenger,{placement=2,stationType=1,turnback=2,ulrTrackCount=5,
   ulrIsland=2,ulrConnectionsSix=connections,platformLength=1,ulrPlatformAccess=access,
   seed=42,fence=2},5)
 end end
 local interchange=station("underground_interchange")
 for n=1,4 do for kind=1,3 do
  local p={levelCount=n,entranceType=kind,seed=42}
  for i=1,n do
   p["levelAngle"..i]=1+(kind+i)%4
   p["levelLength"..i]=1+(kind+n+i)%5
  end
  run("interchange",interchange,p,2*n,true)
 end end
 print("PASS: "..cases.." power layouts including Passenger, Cargo, Combined, rotated levels, all port counts and entrances.")
end
