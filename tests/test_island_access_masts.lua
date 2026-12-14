return function(resource,baseline)
 local variable=require 'mrnickert_ultimate_metro::/station_variable_config.lua'
 local network=require 'mrnickert_ultimate_metro::/station_variable_network.lua'
 local builder=require 'mrnickert_ultimate_metro::/station_variable_builder.lua'
 local old
 if baseline then
  local access=assert(loadfile(baseline..'/content/station_variable_access.lua'))()
  local structure=assert(loadfile(baseline..'/content/station_variable_structure.lua'))()
  local env=setmetatable({require=function(name)
   if name=='mrnickert_ultimate_metro::/station_variable_access.lua'then return access end
   if name=='mrnickert_ultimate_metro::/station_variable_structure.lua'then return structure end
   return require(name)
  end},{__index=_G})
  old=assert(loadfile('content/station_variable_builder.lua','t',env))()
 end
 local function equal(a,b)
  assert(type(a)==type(b))
  if type(a)~='table'then assert(a==b);return end
  for k,v in pairs(a)do equal(v,b[k])end
  for k in pairs(b)do assert(a[k]~=nil)end
 end
 local function key(p)return ('%.6f:%.6f:%.6f'):format(p[1]+0,p[2]+0,p[3]+0)end
 local function reachable(sub)
  local g,queue,seen={},{},{}
  local function add(a,b)local k=key(a);g[k]=g[k]or{};g[k][key(b)]=true end
  for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=='PERSON'then
   if lane.linkable then queue[#queue+1]=key(lane.nodes[1][1])end
   for i=1,#lane.nodes,2 do local a,b=lane.nodes[i][1],lane.nodes[i+1][1];add(a,b);add(b,a)end
  end end
  while #queue>0 do local p=table.remove(queue);if not seen[p]then seen[p]=true;for q in pairs(g[p]or{})do queue[#queue+1]=q end end end
  for _,terminal in ipairs(sub.station.terminals)do for _,ref in ipairs(terminal.personNodes)do
   assert(seen[key(sub.laneLists[ref[1]+1].nodes[ref[2]+1][1])],'Public entry cannot reach terminal')
  end end
 end
 local cases=0
 for n=1,6 do for _,length in ipairs({1,3,5})do for placement=2,3 do for kind=1,2 do
  local p={placement=placement,stationType=kind,platformLength=length,ulrTrackCount=n,ulrIsland=2,seed=42}
  local spec={placement=placement==2 and 'surface'or'elevated',stationType=kind==1 and 'through'or'terminus',platformLength=({40,60,80,100,120})[length],fence=true}
  local opts=variable.read(p,spec)
  if opts then
   local result=builder.build(spec,p,opts);local sub=result.subconstructions[1];local plan=network.plan(variable.read(p,spec));local L=spec.platformLength
   reachable(sub)
   local needsMetro=placement==2 and kind==1 and plan.platforms[1].y>plan.tracks[1].y
   if old then
    local before=old.build(spec,p,variable.read(p,spec))
    equal(result.edgeLists,before.edgeLists)
    if not needsMetro then equal(result.snapPoint,before.snapPoint);equal(sub.station,before.subconstructions[1].station)
    else for i,t in ipairs(sub.station.terminals)do
     local prior=before.subconstructions[1].station.terminals[i]
     for _,field in ipairs({'tag','vehicleNode','transportModes','passengers','cargo','capacity'})do equal(t[field],prior[field])end
    end end
    local count=#network.build(variable.read(p,spec)).laneLists
    for i=1,count do equal(sub.laneLists[i],before.subconstructions[1].laneLists[i])end
    if placement==3 then equal(result,before)end -- accepted Elevated fix remains entirely unchanged
   end
   if placement==2 and kind==1 then
    local entry=0
    for _,m in ipairs(sub.models)do if m.id=='mrnickert_ultimate_metro::/surface_underpass.mdl'then
     assert(m.transf[14]>=plan.minY and m.transf[1]==1 and m.transf[13]==L/2-20,'Only unchanged island stair modules may remain')
    end end
    local entrance=require('mrnickert_ultimate_metro::/underground_entrance_util.lua')(p,{entranceOnly=true,streetAligned=true})
    local rootY=plan.minY-24.5
    for _,m in ipairs(sub.models)do if m.id=='::/stations/street/underground_station/models/underground_station_surface.mdl'then
     entry=entry+1;assert(m.transf[1]==1 and m.transf[6]==1 and m.transf[11]==1)
     assert(m.transf[13]==L/2 and m.transf[14]==rootY and m.transf[15]==0)
    end end
    assert(entry==(plan.platforms[1].y>plan.tracks[1].y and 1 or 0))
    if needsMetro then
     for _,native in ipairs(entrance.models)do
      local found=false
      for _,actual in ipairs(sub.models)do if actual.id==native.id then
       local same=true
       for k=1,16 do
        local expected=native.transf[k]+(k==13 and L/2 or(k==14 and rootY or 0))
        if actual.transf[k]~=expected then same=false end
       end
       if same then found=true;break end
      end end
      assert(found,'Authored entrance/decor geometry was scaled or changed')
     end
     for _,native in ipairs(entrance.laneLists)do
      local found=false
      for _,actual in ipairs(sub.laneLists)do if actual.linkable==native.linkable and #actual.nodes==#native.nodes then
       local same=true
       for i,node in ipairs(native.nodes)do for axis=1,3 do
        local expected=node[1][axis]+(axis==1 and L/2 or(axis==2 and rootY or 0))
        if actual.nodes[i][1][axis]~=expected or actual.nodes[i][2][axis]~=node[2][axis]then same=false end
       end end
       if same then found=true;break end
      end end
      assert(found,'Native entrance stair route was scaled or changed')
     end
     assert(result.snapPoint.transf[13]==L/2 and result.snapPoint.transf[14]==rootY+8,'Snap must use native street frontage')
     assert(#sub.terrainAlignmentLists==1+#entrance.terrainAlignmentLists,'Native entrance terrain alignment lost')
     local floor=-7+.25-1.1
     local nativeEnds,newDepth=false,false
     for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=='PERSON'then for _,node in ipairs(lane.nodes)do
      if math.abs(node[1][3]+12)<1e-6 then nativeEnds=true end
      if math.abs(node[1][3]-floor)<1e-6 then newDepth=true end
     end end end
     assert(nativeEnds and newDepth,'Native bottom exits must connect to underpass depth')
     for _,edgeY in ipairs({plan.minY,plan.maxY})do
      local segments={}
      for _,m in ipairs(sub.models)do if m.id=='mrnickert_ultimate_metro::/lightrail_fence.mdl'then
       local t=m.transf;local half=.8*math.abs(t[1])
       local a,b=t[13]-half,t[13]+half
       if math.abs(t[14]-edgeY)<1e-6 and math.abs(t[2])<1e-8 and a>=-1e-6 and b<=L+1e-6 then
        segments[#segments+1]={a,b}
       end
      end end
      table.sort(segments,function(a,b)return a[1]<b[1]end)
      local finish=0
      for _,segment in ipairs(segments)do assert(math.abs(segment[1]-finish)<1e-6,'Gap or overlap in metro-side perimeter fence');finish=segment[2]end
      assert(math.abs(finish-L)<1e-6,'Metro fence must close both sides over the entire platform length')
     end
    end
   elseif placement==3 then
    local bands={}
    for _,m in ipairs(sub.models)do if m.id=='mrnickert_ultimate_metro::/elevated_concrete_visual.mdl'then
     local t=m.transf
     if math.abs(t[15]-12)<1e-6 and math.abs(2.4*t[11]-.8)<1e-6 then bands[#bands+1]={t[13],t[13]+6*t[1],t[14],t[14]+4*t[6]}end
    end end
    local poles=0
    for _,m in ipairs(sub.models)do if m.id=='::/assets/streets/tram_pole.mdl'then
     poles=poles+1;local x,y=m.transf[13],m.transf[14]
     for _,dx in ipairs({-.499,.499})do for _,dy in ipairs({-.499,.499})do
      local covered=false
      for _,b in ipairs(bands)do if x+dx>=b[1]-1e-6 and x+dx<=b[2]+1e-6 and y+dy>=b[3]-1e-6 and y+dy<=b[4]+1e-6 then covered=true end end
      assert(covered,'Mast pad corner lacks a continuous concrete shoulder')
     end end
    end end
    assert(poles>0)
   end
   cases=cases+1
  end
 end end end end
 print('PASS: '..cases..' island access/mast cases; unscaled native entrance, public reachability, street frame, retained terminals and identical Elevated output')
end
