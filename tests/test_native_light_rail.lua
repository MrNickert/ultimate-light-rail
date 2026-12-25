-- Configuration and adapter checks; does not emulate C++ track shaping/reservation.
_=function(key)return key end
local core="mrnickert_ultimate_metro::/"
local modules={}
local nativeRequire=require
require=function(name)
 if name:sub(1,#core)~=core then return nativeRequire(name)end
 if not modules[name]then modules[name]=assert(loadfile("content/"..name:sub(#core+1)))()end
 return modules[name]
end
local function resource(path)
 assert(loadfile("content/"..path))()
 return data()
end
local function equal(a,b)
 assert(type(a)==type(b))
 if type(a)~="table"then assert(a==b)return end
 for k,v in pairs(a)do equal(v,b[k])end
 for k in pairs(b)do assert(a[k]~=nil)end
end
local tram=resource("lightrail_fenced.street_template.lua")
local rail=resource("ulr_light_rail.street_template.lua")
assert(tram.roadType=="STREET" and rail.roadType=="TRACK")
assert(rail.streetStyle==core.."ulr_light_rail.street")
-- Reproduced engine assertion: CreateConnectionCtx requires size()==1 for TRACK.
assert(#rail.laneConfigs==1,"native TRACK segments must have exactly one lane")
assert(#tram.laneConfigs==2)
for i,lane in ipairs(rail.laneConfigs)do
 assert(lane.width==4 and lane.offset==0 and lane.forward==true)
 equal(lane.transportModes,{"TRAIN","ELECTRIC_TRAIN","TRAM_TRACK","ELECTRIC_TRAM_TRACK"})
 assert(math.abs(lane.height-.52999997)<1e-8 and math.abs(lane.speed*3.6-100)<1e-8)
end
assert(rail.trackDistance==5 and rail.cost==120 and rail.maintenanceCost==20)
assert(#rail.defaultEdgeDecorations==0,"native railway must never install sticky fence defaults")
local profile=require(core.."ulr_rail_profile.lua")
local preview=resource("ulr_double_rail_test.street_template.lua")
assert(preview.laneConfigs[1].width==6 and preview.trackDistance==6,"hidden combined preview retains its original profile")
assert(#profile(false).defaultEdgeDecorations==0 and #profile(true).defaultEdgeDecorations==0)
assert(tram.defaultEdgeDecorations[1][1]==core.."lightrail_fence.edge")
local oldFence=resource("lightrail_fence.edge.lua")
local railFence=resource("ulr_rail_fence.edge.lua")
assert(oldFence.offset==.15 and railFence.offset==.65)
assert(railFence.skipSameInParallelStrip and railFence.repModel==core.."ulr_rail_fence.mdl")
assert(railFence.repModel~=oldFence.repModel,"rail height wrapper must not change the Tram fence")
equal(railFence.requiredTags,{"track","ulr_native_rail"})
equal(railFence.incompatibleTags,{"street","tunnel","bridge"})
assert(#railFence.categoryList.categories==0,"the addon must not supply its own required network tag")
assert(railFence.menuCategory.categories[1].category=="rail_tools")
local fenceX=rail.trackDistance/2+railFence.offset
assert(math.abs(fenceX-3.15)<1e-8)
-- Mixed STREET/TRACK transitions are an engine acceptance case, not this config assertion.
local style=resource("ulr_light_rail.street.lua")
assert(style.roadType=="TRACK" and style.railTrackWidth==1.435)
assert(style.trackDistance==5 and style.catenary.catenaryHeight==0)
assert(style.catenary.catenaryMultiPoleModel==core.."ulr_rail_tram_multi_pole.mdl")
local multi=resource("ulr_rail_tram_multi_pole.mdl")
local mast=multi.lods[1].node.children[1]
assert(mast.mesh=="::/assets/streets/msh/lod_0_pole.msh")
assert(mast.transf[1]==.8 and mast.transf[6]==.8 and mast.transf[11]==.75 and mast.transf[13]==3)
assert(math.abs(multi.boundingInfo.bbMax[3]-6.375)<1e-8)
assert(multi.lods[1].node.transf[15]==0)
assert(style.catenary.catenaryMultiInnerPoleModel==core.."ulr_rail_empty.mdl")
assert(style.catenary.catenaryMultiGirderModel==core.."ulr_rail_tram_span.mdl")
local span=resource("ulr_rail_tram_span.mdl")
assert(span.boundingInfo.bbMin[1]==-2.5 and span.boundingInfo.bbMax[1]==2.5)
assert(span.boundingInfo.bbMin[3]<5.2 and span.boundingInfo.bbMax[3]>5.2)
assert(span.lods[1].node.transf[15]==0)
-- Height derived by the runner from the installed native tram crossbar mesh.
local nativeArmHeight=assert(tonumber(arg[1]),"native tram arm height required")
assert(math.abs(style.catenary.catenaryBase-nativeArmHeight)<1e-5,
 "contact wire must meet the unscaled native tram arm")
assert(style.materials.ballast.name==core.."ulr_rail_tram_underlay.mtl")
equal(style.materials.ballast.size,{36,36})
assert(style.materials.sleeperMaterial==core.."ulr_rail_invisible_sleeper.mtl")
assert(style.materials.railMaterial=="::/infrastructure/track/shared/mat/rail_tileable.mtl")
assert(style.ballastHeight==.498 and style.sleeperBase==.498)
assert(math.abs(style.railBase+style.railHeight-.524)<1e-8)
local ownTag=false;for _,tag in ipairs(style.categoryList.categories)do if tag=="ulr_native_rail"then ownTag=true end end;assert(ownTag)
assert(style.materials.catenaryMaterial=="::/infrastructure/street/shared/mat/tram_cable.mtl")
for _,length in ipairs({2,4,8,16})do
 local model=resource("ulr_rail_"..length.."m.mdl")
 assert(math.abs(model.lods[1].node.transf[15]-.498)<1e-8)
 assert(next(model.metadata)==nil and #model.lods[1].node.children==length*2)
 local last=-length/2
 for _,child in ipairs(model.lods[1].node.children)do
  assert(child.mesh==core.."tram_ribbon.msh" and child.transf[13]==last)
  assert(child.transf[1]==1 and child.transf[6]==1 and child.transf[11]==1)
  last=last+0.5
 end
 assert(last==length/2)
end
for _,name in ipairs({"tram_pole","tram_inner_pole"})do
 local model=resource("ulr_rail_"..name..".mdl")
 assert(model.lods[1].node.transf[15]==0,"overhead models use native Tram datum, independently from the raised bed")
 local pole=model.lods[1].node.children[1]
 assert(pole.mesh:find("::/assets/streets/msh/lod_0_pole",1,true)==1)
 assert(#pole.transf==16 and pole.transf[11]==1 and next(model.metadata)==nil)
 if name=="tram_pole"then
  -- The grid and shoulder are independent of lane width. The mast axis is
  -- 1m outside the lane. TF3 determines actual deck support and fence placement.
  local t=pole.transf
  local footX=t[13]
  assert(footX-0.15>style.railTrackWidth/2+0.07)
  assert(footX==3 and footX==mast.transf[13] and t[14]==0)
  assert(math.abs(fenceX-footX-.15)<1e-8,"retain nominal fence offset from mast axis")
  -- Authored arm extends along +Y: point it back to the contact wire at X=0.
  local tipX=t[5]*3.13368+t[13]
  assert(tipX<0 and tipX>-.2 and t[5]==-1 and t[6]==0 and t[7]==0 and t[15]==0)
 end
end
local catalog=assert(loadfile("content/gui/catalog.lua"))()
local other={resName="other_mod::/track.street_template"}
local depot={resName="::/depots/road/tram_depot/tram_depot.con"}
local a={resName=core.."lightrail_fenced.street_template",action="ACTION_STREET_BUILDER_UPGRADER"}
local b={resName=core.."ulr_light_rail.street_template",action="ACTION_TRACK_BUILDER_UPGRADER"}
local menus={ROAD={{{category="roads_small"},{a,depot}}},TRACK={{{category="tracks"},{other,b}}}}
catalog.inject(menus)
local items=menus.LIGHT_RAIL[1][2]
assert(items[1].resName==depot.resName and items[2].resName==b.resName and items[3].resName==a.resName)
assert(items[2].action=="ACTION_TRACK_BUILDER_UPGRADER")
assert(menus.TRACK[1][2][1]==other and #menus.TRACK[1][2]==1)
catalog.inject(menus)
assert(#menus.LIGHT_RAIL[1][2]==3)
print("PASS: native TRACK one-lane/5m contract, empty defaults/manual-only rail fence, accepted rail datum/materials, adjacent catalogue entries and idempotence; native placement/rendering remains engine validation")
