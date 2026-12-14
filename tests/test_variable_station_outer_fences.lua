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

local function fenceKey(v)
 local p={};for i=1,3 do p[i]=string.format("%.0f",math.floor(v[i]*100000+0.500001))end
 return table.concat(p,':')
end
local cases=0
for _,placement in ipairs({2,3})do for station=1,2 do for tracks=1,6 do for island=1,2 do for _,access in ipairs({1,2})do
 local max=tracks<=3 and 1 or(tracks==4 and 2 or 3)
 for connections=1,max do for fence=1,2 do
  local p={placement=placement,stationType=station,platformLength=3,ulrTrackCount=tracks,ulrIsland=island,ulrConnectionsFour=connections,ulrConnectionsSix=connections,fence=fence,ulrPlatformAccess=access}
  local spec={placement=placement==2 and 'surface'or 'elevated',stationType=station==1 and 'through'or 'terminus',platformLength=80,fence=fence==2}
  local opts=variable.read(p,spec)
  if opts then
   local plan=network.plan(opts);local r=script.updateFn({},p);local sub=r.subconstructions[1]
   local expected=placement==3 or fence==2
   local portHalf=opts.oneWay and 2.9 or 5.65
   local minY,maxY=plan.groups[1].y-portHalf,plan.groups[#plan.groups].y+portHalf
   local left,right=0,0;local portLeft,portRight=0,0
   local ends={}
   for _,m in ipairs(sub.models)do if m.id=='mrnickert_ultimate_metro::/lightrail_fence.mdl'then
    local t=m.transf;local x,y=t[13],t[14]
    if x<0 or x>80 then
     assert(expected,'optional Ground fences still visible when disabled')
     assert(not(opts.terminus and x>80),'no tram approach at Terminus head')
     if x<0 then left=left+1 else right=right+1 end
     -- Native connector is straight: only its TWO outside boundaries are fenced.
     if x < -plan.approach or x>80+plan.approach then
      assert(math.abs(y-minY)<1e-6 or math.abs(y-maxY)<1e-6,'fence between independent connector ports')
      if x<0 then portLeft=portLeft+1 else portRight=portRight+1 end
     end
     local a={t[13]-.8*t[1],t[14]-.8*t[2],t[15]-.8*t[3]}
     local b={t[13]+.8*t[1],t[14]+.8*t[2],t[15]+.8*t[3]}
     for _,v in ipairs({a,b})do local k=fenceKey(v);ends[k]=(ends[k]or 0)+1 end
    end
   end end
   if expected then
    assert(left>0 and portLeft>0,'left approach has no outside fence')
    if not opts.terminus then assert(right>0 and portRight>0,'right approach has no outside fence')end
    -- Exactly two open ends per outline (body and external connection).
    -- All intermediate panel ends must meet another panel.
    local singles=0
    for _,count in pairs(ends)do assert(count<=2,'fences overlap or branch between ports');if count==1 then singles=singles+1 end end
    assert(singles==(opts.terminus and 4 or 8),'discontinuous outside fence: '..placement..'/'..station..'/'..tracks..'/'..island..'/'..connections..' singles='..singles)
   else assert(left==0 and right==0)end
   for _,edge in ipairs(r.edgeLists)do
    assert(edge.params.type~='mrnickert_ultimate_metro::/lightrail_fenced.street_template'and edge.params.type~='mrnickert_ultimate_metro::/lightrail_station_approach.street_template','per-port native fences must not create inner runs')
    assert(#edge.snapNodes==1 and #edge.freeNodes==1 and edge.maxNodeSnapAngle==0)
   end
   cases=cases+1
  end
 end end
end end end end end
-- Identical outer deck/track strips apart from Y translation. The normal
-- rendered geometry/materials do not contain a special dark upper track.
for island=1,2 do
 local p={placement=3,stationType=1,platformLength=3,ulrTrackCount=6,ulrConnectionsSix=2,ulrIsland=island}
 local spec={placement='elevated',stationType='through',platformLength=80};local plan=network.plan(variable.read(p,spec))
 local r=script.updateFn({},p);local strips={}
 for _,m in ipairs(r.subconstructions[1].models)do local t=m.transf
  if m.id=='mrnickert_ultimate_metro::/elevated_concrete.mdl'and math.abs(t[15]-11.96)<1e-8 and t[13]==0 then strips[#strips+1]=t end
 end
 table.sort(strips,function(a,b)return a[14]<b[14]end)
 local a,b=strips[1],strips[#strips];assert(a and b)
 for k=1,16 do if k~=14 then assert(math.abs(a[k]-b[k])<1e-8,'outer concrete surfaces differ in scale/orientation/height')end end
 local material=resource('elevated_concrete.mdl').lods[1].node.children[1].materials[1]
 assert(material=='::/infrastructure/bridge/concrete/mat/c_concrete_unskinned.mtl')
end

if arg[2]then
 local alternate=assert(loadfile(arg[2]))()
 local diagnostic=assert(loadfile('content/station_variable_builder.lua','t',setmetatable({require=function(name)
  if name=='mrnickert_ultimate_metro::/station_variable_structure.lua'then return alternate end
  return require(name)
 end},{__index=_G})))()
 local count=0
 for _,n in ipairs({1,3,6})do for island=1,2 do for station=1,2 do
  local p={placement=3,stationType=station,platformLength=3,ulrTrackCount=n,ulrConnectionsSix=2,ulrIsland=island}
  local spec={placement='elevated',stationType=station==1 and 'through'or 'terminus',platformLength=80,fence=true}
  local opts=variable.read(p,spec)
  if opts then
   local expected=script.updateFn({},p);local models={};local removed=0
   for _,m in ipairs(expected.subconstructions[1].models)do
    if m.id~='mrnickert_ultimate_metro::/platform_roof20.mdl'then models[#models+1]=m else removed=removed+1 end
   end
   expected.subconstructions[1].models=models
   assert(removed>0 and equal(expected,diagnostic.build(spec,p,opts)),'diagnostic must only remove roof models')
   count=count+1
  end
 end end end
 print('PASS: '..count..' no-roof diagnostics differ only in roof model presence; track bed, rail textures, routes, access, fences and colliders preserved.')
end
print('PASS: '..cases..' variable layouts: continuous outside fences through both throats and native connectors, no inner connector fences, Ground on/off and mandatory Elevated safety, access and tram snap ends retained. Upper/lower outer concrete strips have identical material/scale/orientation/height.')
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end
