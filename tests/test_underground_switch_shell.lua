return function(resource,shellBoxes)
 for _,name in ipairs({'underground_switch_section','underground_platform_end_fill'})do
  local model=resource(name..'.mdl');local mesh=resource(name..'.msh')
  assert(model.version==2 and #model.lods==1 and model.collider.params.halfExtents[1]==0)
  local child=model.lods[1].node.children[1]
  assert(child.mesh=='mrnickert_ultimate_metro::/'..name..'.msh' and #child.materials==#mesh.subMeshes)
 end
 local build=require 'mrnickert_ultimate_metro::/underground_entrance_util.lua'
 local function equal(a,b,path)
  path=path or 'result';assert(type(a)==type(b),path)
  if type(a)~='table'then assert(a==b,path);return end
  for k,v in pairs(a)do equal(v,b[k],path..'.'..tostring(k))end
  for k in pairs(b)do assert(a[k]~=nil,path..'.'..tostring(k))end
 end
 local count=0
 for _,L in ipairs({40,60,80,100,120})do for _,centred in ipairs({false,true})do
  for _,internal in ipairs({false,true})do
   local old=build({seed=42},{through=true,length=L,turnback=true,centred=centred,internal=internal})
   local new=build({seed=42},{through=true,length=L,turnback=true,centred=centred,internal=internal,switchShell=true})
   for k,v in pairs(old)do if k~='models'then equal(v,new[k],k)end end
   local boxes,ends,fills={},{},0
   for _,model in ipairs(new.models)do
    local m=model.transf
    if model.id=='::/stations/street/underground_station/models/underground_station_extension.mdl'then
     local a,b=math.min(m[13],m[13]+10*m[1]),math.max(m[13],m[13]+10*m[1])
     assert(a>=-1e-6 and b<=L+1e-6,'No pillar-bearing native section in crossover space')
    elseif model.id=='mrnickert_ultimate_metro::/underground_switch_section.mdl'then
     for _,bounds in ipairs(shellBoxes)do
     local low,high={math.huge,math.huge,math.huge},{-math.huge,-math.huge,-math.huge}
     for _,x in ipairs({bounds[1][1],bounds[2][1]})do for _,y in ipairs({bounds[1][2],bounds[2][2]})do for _,z in ipairs({bounds[1][3],bounds[2][3]})do
      local p={m[1]*x+m[5]*y+m[13],m[2]*x+m[6]*y+m[14],m[11]*z+m[15]}
      for i=1,3 do low[i]=math.min(low[i],p[i]);high[i]=math.max(high[i],p[i])end
     end end end
     boxes[#boxes+1]={low,high}
     end
    elseif model.id=='mrnickert_ultimate_metro::/underground_platform_end_fill.mdl'then fills=fills+1
    elseif model.id=='::/stations/street/underground_station/models/underground_station_end.mdl'then ends[#ends+1]=m[13]end
   end
   assert(#boxes==48,'Eight native-material surfaces for each of six switch sections')
   assert(fills==2,'Both platform ends receive side panels without closing tram ports')
   assert(math.abs(ends[1]-(L+29.97))<1e-6 and math.abs(ends[2]+29.97)<1e-6,'3cm inset from tunnel seam, toward station')
   -- Sweep the two crossover S-curves, plus the straight lanes, with a
   -- 2.7m-wide tram envelope between rail height and 4.4m above it.
   for _,start in ipairs({-30,L})do for step=0,60 do
    local t=step/60
    for _,y in ipairs({2.5,-2.5,2.5-5*(3*t*t-2*t*t*t),-2.5+5*(3*t*t-2*t*t*t)})do
     local x=start+30*t
     for _,box in ipairs(boxes)do
      local lo,hi=box[1],box[2]
      local intersects=hi[1]>x-1 and lo[1]<x+1 and hi[2]>y-1.35 and lo[2]<y+1.35 and hi[3]>-18 and lo[3]<-13.6
      assert(not intersects,'Shell intrudes into crossover tram envelope')
     end
    end
   end end
   count=count+1
  end
 end end
 print('PASS: '..count..' underground switch-shell configurations; no centre obstacles; native furniture ledges, non-model fields and inset end faces verified')
end
