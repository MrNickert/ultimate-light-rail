rawequal=nil
rawget=nil
rawset=nil
collectgarbage=nil
local core="mrnickert_ultimate_metro::/"
local loaded={}
local ordinary=require
function require(n)
 if n:sub(1,#core)~=core then return ordinary(n) end
 if not loaded[n] then loaded[n]=assert(loadfile("content/"..n:sub(#core+1)))() end
 return loaded[n]
end
_=function(x)return x end
local function res(n) local f=assert(loadfile("content/"..n));f();return data()end
local function equal(a,b)
 assert(type(a)==type(b))
 if type(a)~="table" then assert(a==b) return end
 for k,v in pairs(a) do equal(v,b[k])end
 for k in pairs(b)do assert(a[k]~=nil)end
end
local native=res("ulr_light_rail.street_template.lua")
local probe=res("ulr_n01.street_template.lua")
assert(native.streetStyle==core.."ulr_light_rail.street" and probe.streetStyle==core.."ulr_n01.street")
assert(#probe.menuCategory.categories==0 and #probe.defaultEdgeDecorations==0)
assert(probe.laneConfigs[1].width==4 and probe.trackDistance==5)
for i=1,3 do
 local over=res("ulr_light_rail.street_template.lua")
 local third=res("ulr_n01.street_template.lua")
 local preview=res("ulr_double_rail_test.street_template.lua")
 assert(#over.laneConfigs==1 and #third.laneConfigs==1)
 assert(over.laneConfigs[1].speed==100/3.6 and preview.laneConfigs[1].speed==100/3.6)
 assert(third.laneConfigs[1].speed==110/3.6)
 assert(native.laneConfigs[1].speed==100/3.6 and probe.laneConfigs[1].speed==110/3.6)
end
print('PASS native 100, preview 100, third 110 km/h, independent resource instances')
probe.laneConfigs[1].speed=native.laneConfigs[1].speed
for k,v in pairs(native) do if k~="streetStyle" and k~="menuCategory" and k~='description' then equal(v,probe[k]) end end
local sty=res("ulr_n01.street.lua")
local orig=res("ulr_light_rail.street.lua")
for _,k in ipairs({"catenaryPoleModel","catenaryMultiPoleModel","catenaryMultiInnerPoleModel","catenaryMultiGirderModel"})do assert(sty.catenary[k]==core.."ulr_rail_empty.mdl");sty.catenary[k]=orig.catenary[k] end
assert(sty.materials.catenaryMaterial==core.."ulr_third_rail_wire.mtl")
sty.materials.catenaryMaterial=orig.materials.catenaryMaterial
equal(sty,orig)
local dec=res("ulr_n01.edge.lua")
local fence=res("ulr_rail_fence.edge.lua")
assert(dec.desc.name=="ULR_THIRD_RAIL_NAME" and dec.desc.description=="ULR_THIRD_RAIL_DESC")
assert(dec.repModel==core.."ulr_n01.mdl" and dec.stretch and dec.snapMode=="Side" and not dec.skipSameInParallelStrip and dec.verticalAlignment=="Shear")
assert(math.abs(dec.length-3)<1e-8 and math.abs(dec.offset+0.88)<1e-8)
local tags={track=true,decorated=true}
for _,tag in ipairs(sty.categoryList.categories) do tags[tag]=true end
for _,r in ipairs({dec,fence})do for _,tag in ipairs(r.categoryList.categories)do tags[tag]=true end end
for _,r in ipairs({dec,fence})do
 for _,tag in ipairs(r.requiredTags)do assert(tags[tag])end
 for _,tag in ipairs(r.incompatibleTags)do assert(not tags[tag])end
end
for _,s in ipairs({orig,sty}) do
 for _,fr in ipairs({false,true}) do
  local t={track=true,decorated=fr}
  for _,key in ipairs(s.categoryList.categories)do t[key]=true end
  if fr then for _,key in ipairs(fence.categoryList.categories)do t[key]=true end end
  for _,r in ipairs({dec,fence})do
   for _,k in ipairs(r.requiredTags)do assert(t[k])end
   for _,k in ipairs(r.incompatibleTags)do assert(not t[k])end
  end
 end
end
local mdl=res("ulr_n01.mdl")

assert(#mdl.lods==2)
assert(mdl.collider.type=='BOX')
equal(mdl.collider.params.halfExtents,{0,0,0})
equal(mdl.boundingInfo.bbMin,{-1.5,-.09001,.498-.01})
equal(mdl.boundingInfo.bbMax,{1.5,.42251,.498+.38801})
for i,lod in ipairs(mdl.lods)do
 assert(lod.visibleFrom==(i==1 and 0 or 100) and lod.visibleTo==(i==1 and 100 or 2000))
 local root=lod.node
 assert(#root.children==3-i)
 equal(root.transf,{1,0,0,0,0,1,0,0,0,0,1,0,0,0,.498,1})
 local span=root.children[1]
 assert(span.mesh==core.."ulr_third_rail_span.msh" and span.materials[1]==core.."ulr_third_rail_cover.mtl")
 equal(span.transf,{dec.length,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1})
 if i==1 then
  local pole=root.children[2]
  assert(pole.mesh==core.."ulr_third_rail_pole.msh" and pole.materials[1]==core.."entrance_solid.mtl")
  equal(pole.transf,{0,-1,0,0,1,0,0,0,0,0,1,0,0,0,-.498,1})
 end
end
print('PASS model, LODs, collider, profile, tags')
