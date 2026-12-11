local function main()
local nativeMatrix={}
local function identity() return setmetatable({1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1},nativeMatrix) end
local mat={}
function mat.transl(v) local m=identity();m[13]=v.x;m[14]=v.y;m[15]=v.z;return m end
function mat.rotZ(a) local m=identity();m[1]=math.cos(a);m[2]=math.sin(a);m[5]=-m[2];m[6]=m[1];return m end
function mat.mul(a,b)
 assert(getmetatable(a)==nativeMatrix or getmetatable(b)==nativeMatrix,"native mat4.mul requires a native matrix operand")
 local m=identity()
 for c=0,3 do for r=0,3 do local v=0;for k=0,3 do v=v+a[k*4+r+1]*b[c*4+k+1] end;m[c*4+r+1]=v end end
 return m
end
function mat.gemv(m,v)
 return {x=m[1]*v.x+m[5]*v.y+m[9]*v.z+m[13],y=m[2]*v.x+m[6]*v.y+m[10]*v.z+m[14],z=m[3]*v.x+m[7]*v.y+m[11]*v.z+m[15]}
end
local vec={new=function(x,y,z)return{x=x,y=y,z=z}end,fromArray=function(v)return{x=v[1],y=v[2],z=v[3]}end}
function vec.toArray(v)return{v.x,v.y,v.z}end
function orderedPairs(values)
 local keys={};for k in pairs(values) do keys[#keys+1]=k end
 table.sort(keys,function(a,b) if type(a)~=type(b) then return type(a)<type(b) end;return a<b end)
 local i=0
 return function() i=i+1;local k=keys[i];if k~=nil then return k,values[k] end end
end
local cache={}
function require(name)
 local own=name:match('^mrnickert_ultimate_metro::/(.+)$')
 if cache[name] then return cache[name] end
 local result
 if own then result=assert(loadfile('content/'..own))()
 elseif name:find('mat4.tl',1,true) then result=mat
 elseif name:find('vec3.tl',1,true) then result=vec
 elseif name:find('collider_util_serialized.tl',1,true) then
  result={createPointCloud=function(points)local p={};for _,v in ipairs(points)do p[#p+1]=vec.toArray(v)end;return{params={points=p}}end}
 elseif name:find('street_util_serialized.tl',1,true) or name:find('asset_util.tl',1,true) or name:find('mathutil.lua',1,true) then result={}
 else
  local file=name:match('/([^/]+)%.lua$');assert(file,'unexpected native import: '..name)
  result=assert(loadfile(arg[1]..'/'..file..'.lua'))()
 end
 cache[name]=result;return result
end
local function resource(path)
 local env=setmetatable({_ = function(k)return k end},{__index=_G})
 assert(loadfile('content/'..path,'t',env))();return env.data()
end

local script=resource("light_rail_station.script.lua")
local variable=require "mrnickert_ultimate_metro::/station_variable_config.lua"
local network=require "mrnickert_ultimate_metro::/station_variable_network.lua"
local menu=resource("station_variable_menu.script.lua")
local function equal(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~="table"then return a==b end
 for k,v in pairs(a)do if not equal(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function key(p)return string.format("%.6f:%.6f:%.6f",p[1]+0,p[2]+0,p[3]+0)end
local function graph(lanes,person)
 local g={}
 local function add(a,b)local k=key(a);g[k]=g[k]or {};g[k][key(b)]=true end
 for _,lane in ipairs(lanes)do if (lane.transportModes[1]=="PERSON")==person then
  for i=1,#lane.nodes,2 do
   local a,b=lane.nodes[i][1],lane.nodes[i+1][1]
   add(a,b);if not lane.forwardOnly then add(b,a)end
  end
 end end
 return g
end
local function visited(g,start)
 local seen,queue={},{key(start)}
 while #queue>0 do local p=table.remove(queue);if not seen[p]then seen[p]=true;for q in pairs(g[p]or {})do queue[#queue+1]=q end end end
 return seen
end

local infill=resource('surface_underpass_infill.mdl');local area=0
for _,child in ipairs(infill.lods[1].node.children)do local t=child.transf
 local x0,x1,y0,y1=t[13],t[13]+40*t[1],t[14]-2.5*t[6],t[14]+2.5*t[6]
 assert(x0>=10 and x1<=30 and y0>=-1.6-1e-8 and y1<=1.6+1e-8,'infill overlaps existing platform strips')
 for _,mouth in ipairs({{13.75,17},{23,26.25}})do assert(math.min(x1,mouth[2])-math.max(x0,mouth[1])<1e-8 or math.min(y1,1)-math.max(y0,-1)<1e-8,'infill closes a real stair mouth')end
 area=area+(x1-x0)*(y1-y0)
end
assert(math.abs(area-51)<1e-8,'complete centre floor and mouth surrounds')
local cases=0
for tracks=1,6 do for island=1,2 do for access=1,2 do for _,length in ipairs({1,3,5})do
 local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
 for connections=1,max do
  local p={placement=2,stationType=1,platformLength=length,ulrTrackCount=tracks,ulrIsland=island,ulrPlatformAccess=access,ulrConnectionsFour=connections,ulrConnectionsSix=connections}
  local L=({40,60,80,100,120})[length];local spec={placement='surface',stationType='through',platformLength=L}
  local opts=variable.read(p,spec)
  if opts then
   local r=script.updateFn({},p);local sub=r.subconstructions[1];local holes={};local stairs,inserts=0,0
   for _,f in ipairs(sub.groundFaces)do if f.modes[1].key=='::/infrastructure/shared/hole.gtex'then holes[#holes+1]=f.face end end
   for _,m in ipairs(sub.models)do local t=m.transf
    if m.id=='mrnickert_ultimate_metro::/surface_underpass.mdl'then stairs=stairs+1;assert(t[13]==L/2-20 and math.abs(t[15]+0.85)<1e-8,'same native placement as standard two-track underpass')
    elseif m.id=='mrnickert_ultimate_metro::/surface_underpass_infill.mdl'then inserts=inserts+1;assert(t[13]==L/2-20 and t[15]==0)
    elseif m.id=='mrnickert_ultimate_metro::/lightrail_fence.mdl'and t[13]>=0 and t[13]<=L then
     local x0,x1=t[13]-.8*t[1],t[13]+.8*t[1]
     assert(x1<=L/2-1.5+1e-6 or x0>=L/2+1.5-1e-6,'fence blocks the centre street access')
    end
   end
   if access==1 then
    assert(#holes>0 and stairs==#holes and inserts==0,'every cutout uses one complete native underpass, without floor insert overlays')
    for _,h in ipairs(holes)do for _,f in ipairs(sub.groundFaces)do
     if f.modes[1].key~='::/infrastructure/shared/hole.gtex'then local a=f.face
      assert(math.min(h[2][1],a[2][1])-math.max(h[1][1],a[1][1])<1e-7 or math.min(h[3][2],a[3][2])-math.max(h[1][2],a[1][2])<1e-7,'ordinary terrain paint covers an underpass cutout')
     end
    end end
   else assert(#holes==0 and stairs==0 and inserts==0)end
   local public=0
   for _,lane in ipairs(sub.laneLists)do if lane.transportModes[1]=='PERSON'and lane.linkable then
    public=public+1;assert(#lane.nodes==2,'street join should be one short perpendicular segment')
    for _,node in ipairs(lane.nodes)do assert(node[1][1]==L/2 and node[1][3]==0.25,'public join must align with centre snap frame at native walking height')end
    assert(lane.nodes[1][1][2]>lane.nodes[2][1][2],'public end faces the street')
   end end
   assert(public==1)
   local g=graph(sub.laneLists,true)
   local entry={L/2,(r.snapPoint.transf[14]+1)-2,0.25};local seen=visited(g,entry)
   for _,terminal in ipairs(sub.station.terminals)do for _,ref in ipairs(terminal.personNodes)do assert(seen[key(sub.laneLists[ref[1]+1].nodes[ref[2]+1][1])],'street access lost a platform')end end
   cases=cases+1
  end
 end
end end end end
print('PASS: '..cases..' Ground Through layouts: complete native underpasses with original stair mouths and native floors, no terrain fill over holes, open centre fence gates, short perpendicular street joins and all boarding nodes reachable for Underpass/Crossing.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end
