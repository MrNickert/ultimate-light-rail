-- Inspect the generated station in each tunnel's own frame. Native LOD0/1
-- stairs and extension meshes have a central plinth with details reaching
-- 0.92952 m, a bed at -18.11270 m, and running rails at -18 m.
local abs=math.abs
local function near(a,b)return abs(a-b)<1e-5 end
local function snap(a)return abs(a-math.floor(a+.5))<1e-6 and math.floor(a+.5) or a end
local root="mrnickert_ultimate_metro::/"
local native="::/stations/street/underground_station/models/underground_station_extension.mdl"
local shell=root.."underground_switch_section.mdl"
return function(original,third,p,levels,clearance)
 local sub=third.subconstructions[1]
 local through=levels or p.stationType==1
 local switched=levels or not through or p.turnback==2 or p.ulrCombiTracks~=nil
 local A=switched and 30 or 10
 for level=1,levels and p.levelCount or 1 do
  local length=levels and p["levelLength"..level] or p.platformLength
  local L=20+20*length
  local edge=third.edgeLists[2*level-1].edges
  local a,b=edge[1][1],edge[2][1]
  local z=b[3]
  assert(near(z,-18*(levels and level or p.depth)))
  local c,s=(b[1]-a[1])/10,(b[2]-a[2])/10
  local function project(x,y)
   x,y=x-b[1],y-b[2]
   return snap(x*c+y*s-A),snap(y*c-x*s)
  end
  local function pose(m)
   local t={table.unpack(m)}
   t[13],t[14]=project(m[13],m[14])
   for i=1,5,4 do t[i],t[i+1]=c*m[i]+s*m[i+1],c*m[i+1]-s*m[i]end
   t[15]=m[15]-z
   return t
  end
  local localSub={models={},laneLists={},station={terminals={}}}
  local rails,straight,sections={},{},{}
  for _,m in ipairs(sub.models)do
   local t=pose(m.transf)
   local x,y=t[13],t[14]
   if (m.id==root.."ulr_n01.mdl" or m.id==root.."station_power_strip.mdl") and abs(t[15])<1 then
    rails[#rails+1]=t
    if near(t[3],0) and (not switched or x>0 and x<L) then
     assert(near(abs(y),1.14) and abs(y)-.09>.92952 and t[6]*y>0,"Cover/support intersects native plinth")
    end
    if not through then assert(x+1.5*abs(t[1])<=L+.00001,"Third rail beyond dead end")end
   elseif m.id==root.."station_power_footing.mdl" and near(t[15],0) then
    assert(near(t[1]*6,.24) and near(t[6]*4,.32) and near(t[2],0) and near(t[5],0))
    assert(t[15]-2.4*t[11]<-.1127,"Footing above tunnel floor")
    if not switched or x>0 and x<L then
     assert(abs(y+.16)-.16>.92952 and abs(y+.16)+.16<1.6,"Footing intrudes into central support")
    end
   elseif m.id==shell and near(t[15],18)then
    local x0=math.min(x,x+10*t[1])
    assert(near(abs(t[1]),1) and near(y,0) and not sections[x0],"Invalid tunnel section")
    sections[x0]=true
   elseif m.id:find("single_rail.mdl",1,true) and abs(t[15])<1 and near(t[2],0) then
    for _,axis in ipairs({-2.5,2.5})do for _,side in ipairs({-1,1})do
     local key=axis+side*.7175
     if near(y,key) then
      local tag=(x<0 and -1 or 1)*10+key
      straight[tag]=(straight[tag] or 0)+4*abs(t[1])
     end
    end end
   end
  end
  if switched then
   for dir=-1,through and 1 or -1,2 do
    for i=0,2 do assert(sections[(dir==-1 and -30 or L)+10*i],"Missing pillar-free shell")end
    for _,axis in ipairs({-2.5,2.5})do for _,side in ipairs({-1,1})do
     assert(near(straight[dir*10+(axis+side*.7175)] or 0,30),"Missing running rail in replaced shell")
    end end
    for _,side in ipairs({-1,1})do
     local function at(distance,y)
      local target=(dir==-1 and 0 or L)+dir*distance
      for _,t in ipairs(rails)do
       local u=(target-t[13])/t[1]
       if abs(u)<=1.50001 and near(t[14]+u*t[2],side*y) and near(t[3],0)
        and (dir==-1 and t[13]<0 or dir==1 and t[13]>L) then return true end
      end
     end
     assert(at(0,1.14) and at(2,1.01) and at(4,.88) and at(30,.88),"Disconnected switch rail at tunnel seam")
    end
   end
   for _,lane in ipairs(sub.laneLists)do
    if lane.transportModes[1]=="TRAM" and near(lane.nodes[1][1][3],z) then
     local nodes={}
     for _,node in ipairs(lane.nodes)do
      local u,v=node[1],node[2]
      nodes[#nodes+1]={{project(u[1],u[2])},{c*v[1]+s*v[2],c*v[2]-s*v[1]}}
     end
     table.insert(localSub.laneLists,{nodes=nodes,transportModes=lane.transportModes})
    end
   end
   assert(#localSub.laneLists==(through and 6 or 4),"Missing crossover lanes")
   for i=1,2 do localSub.station.terminals[i]={vehicleNode={i-1,0}}end
   local stub={edges={{},{{-30,0,0}}}}
   clearance({subconstructions={localSub},edgeLists=through and {stub,stub} or {stub}},rails,
    {stationType=through and 1 or 2,turnback=2,platformLength=length,placement=1},2)
  else assert(not next(sections),"Straight extension lost its centre pillars")end
  if not through then
   local count=0
   for _,m in ipairs(original.subconstructions[1].models)do
    if m.id==native then
     local t=pose(m.transf)
     if math.max(t[13],t[13]+10*t[1])<.0001 then m.id=shell;count=count+1 end
    end
   end
   assert(count==3,"Unexpected native shell replacement")
  end
 end
end
