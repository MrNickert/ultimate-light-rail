-- Private appearance pass for the bundled stations. The core and creator
-- APIs keep their original result. Each STREET retains its electric lanes.
local root="mrnickert_ultimate_metro::/"
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local height=require "mrnickert_ultimate_metro::/ulr_rail_visual_height.lua"
local G=require "mrnickert_ultimate_metro::/station_variable_geometry.lua"
local config=require "mrnickert_ultimate_metro::/station_variable_config.lua"
local network=require "mrnickert_ultimate_metro::/station_variable_network.lua"
local curves=require "mrnickert_ultimate_metro::/station_track_curves.lua"
local ports={
 ["::/infrastructure/street/tram/tram_new.street_template"]="through",
 [root.."lightrail_fenced.street_template"]="through_fenced",
 [root.."lightrail_double.street_template"]="terminus",
 [root.."lightrail_station_approach.street_template"]="terminus_fenced",
 [root.."lightrail_single_station.street_template"]="single",
}
local deck=.008-height.delta
local mast="::/assets/streets/tram_pole.mdl"
local arm="::/assets/streets/tram_pole_crossbar.mdl"
local overhead={[track.WIRE_MODEL]=true,[track.ISOLATOR_MODEL]=true,[mast]=true,[arm]=true}

-- Only remove dedicated 35 cm mast pads containing an actual pole base.
-- Deck, shoulders, lights, canopy supports and stair slabs remain in place.
local function clearOverhead(sub)
 local bases,keep={},{}
 for _,m in ipairs(sub.models)do
  if m.id==mast or m.id==arm then bases[#bases+1]=m.transf end
 end
 local function pad(m)
  local t=m.transf
  if m.id~=root.."elevated_concrete.mdl" or math.abs(t[11]*2.4-.35)>1e-6 then return false end
  for _,p in ipairs(bases)do
   if math.abs(p[15]-t[15])<1e-6 and math.abs(p[13]-t[13]-3*t[1])<1e-6
    and p[14]>=t[14] and p[14]<=t[14]+4*t[6]then return true end
  end
  return false
 end
 for _,m in ipairs(sub.models)do
  if not overhead[m.id] and not pad(m)then keep[#keep+1]=m end
 end
 sub.models=keep
 return keep
end

-- Construct a strip from consecutive rail centres in the station frame.
-- The support projects along local +Y. Rotate the model instead of reflecting
-- the mesh when the bracket needs to point the other way.
local function strip(ctx,side,count,point,port)
 local x,y,z=point(0)
 for i=1,count do
  local u,v,w=point(i/count)
  local dx,dy=u-x,v-y
  local length=math.sqrt(dx*dx+dy*dy)
  local nx,ny=-side*dy/length,side*dx/length
  local cx,cy=(x+u)/2,(y+v)/2
  local t={side*dx/3,side*dy/3,side*(w-z)/3,0,nx,ny,0,0,0,0,1,0,cx,cy,(z+w)/2,1}
  local models=ctx.models
  local model=port and "station_power_strip.mdl" or "ulr_n01.mdl"
  models[#models+1]={id=root..model,transf=t}
  if (ctx.elevated or ctx.underground) and not port then
   -- The elevated deck is up to 40 mm below datum. The underground
   -- hall and the pillar-free switch bed are 110 to 113 mm below it.
   local depth=ctx.underground and .12 or .05
   local foot=G.matrix(cx+.288*nx-.12,cy+.288*ny-.16,0,.24/6,.32/4,depth/2.4)
   models[#models+1]={id=root.."station_power_footing.mdl",transf=foot}
  end
  x,y,z=u,v,w
 end
end
local function pieces(length)return math.max(1,math.floor(length/3+.5))end

local function platform(ctx,t,first,last)
 strip(ctx,t.bracket,pieces(last-first),function(f)
  return first+(last-first)*f,t.y+t.offset,deck
 end)
end

-- One-to-one Through pairs retain their uninterrupted strips.
local function approach(ctx,t,axis,endX,direction)
 local a=ctx.plan.approach
 local curve={x0=0,x1=a,y0=t.y,y1=axis,m0=0,m1=0}
 strip(ctx,direction*t.bracket,pieces(a),function(f)
  local x=a*f
  local y,slope=curves.at(curve,x)
  local offset=t.offset+(t.side*1.62-t.offset)*f*f*(3-2*f)
  local normal=offset/math.sqrt(1+slope*slope)
  return endX+direction*(x-slope*normal),y+normal,deck
 end)
end

local function port(ctx,edge,group,direction)
 local single=ctx.plan.config.oneWay
 local endX=direction<0 and 0 or ctx.length
 local inner=endX+direction*ctx.plan.approach
 edge.params.type=root.."station_power_"..ports[edge.params.type]..".street_template"
 local ramp=single and "station_power_single_ramp.mdl" or "station_power_ramp.mdl"
 ctx.models[#ctx.models+1]={id=root..ramp,transf=G.matrix(inner,group.y,0,direction,direction)}
 local clear=ctx.through and not ctx.turnback and group.count==2
 for lane=1,single and 1 or 2 do
  local sign=lane==1 and -1 or 1
  local axis=group.y+(single and 0 or sign*2.5)
  local t=ctx.plan.tracks[group.first+lane-1]
  local side=(single or clear) and t.side or -sign
  -- Point feet inward on the ballast shoulders, including single ports.
  local narrow=single or (ctx.underground and clear)
  local bracket=narrow and -side or -sign
  local innerOffset=narrow and t.offset or side*1.62
  strip(ctx,direction*bracket,3,function(f)
   return inner+direction*10*f,axis+innerOffset+(side*1.62-innerOffset)*f,deck*(1-f)
  end,true)
  if clear and ctx.variable then approach(ctx,t,axis,endX,direction)end
 end
end

-- The first port's inner node anchors the local frame even after the
-- underground hall has rotated or moved down to a different depth.
local function frame(plan,edge)
 local a,b=edge.edges[1][1],edge.edges[2][1]
 local c,s=(b[1]-a[1])/10,(b[2]-a[2])/10
 local y=plan.groups[1].y
 local ox,oy=b[1]+c*plan.approach+s*y,b[2]+s*plan.approach-c*y
 return c,s,ox,oy,b[3]
end
local function place(models,first,plan,edge)
 local c,s,ox,oy,z=frame(plan,edge)
 for i=first,#models do
  local t=models[i].transf
  for j=1,13,4 do t[j],t[j+1]=c*t[j]-s*t[j+1],s*t[j]+c*t[j+1] end
  t[13],t[14],t[15]=t[13]+ox,t[14]+oy,t[15]+z
 end
end

-- Standalone underground halls may already be rotated. Recover the local
-- tram geometry for the switch scanner without editing the live lanes.
local function undergroundSwitch(ctx,sub,edge)
 local c,s,ox,oy=frame(ctx.plan,edge)
 local function localX(x,y)return c*(x-ox)+s*(y-oy)end
 if not ctx.through then
  -- Terminus already retains the authored straight and diagonal rail
  -- visuals. Use the same clear shell as Through only on its approach.
  for _,m in ipairs(sub.models)do
   if m.id=="::/stations/street/underground_station/models/underground_station_extension.mdl" then
    local t=m.transf
    local x=localX(t[13],t[14])
    if math.max(x,x+10*(c*t[1]+s*t[2]))<.001 then m.id=root.."underground_switch_section.mdl"end
   end
  end
 end
 local function snap(value)
  -- Recover exact shared half-metre nodes after the inverse rotation.
  local rounded=math.floor(value*2+.5)/2
  return math.abs(rounded-value)<1e-6 and rounded or value
 end
 local lanes={}
 for _,lane in ipairs(sub.laneLists)do
  if lane.transportModes[1]=="TRAM" then
   local nodes={}
   for i,node in ipairs(lane.nodes)do
    local p,v=node[1],node[2]
    nodes[i]={{snap(localX(p[1],p[2])),snap(c*(p[2]-oy)-s*(p[1]-ox))},
     {c*v[1]+s*v[2],c*v[2]-s*v[1]}}
   end
   lanes[#lanes+1]={nodes=nodes,transportModes=lane.transportModes}
  end
 end
 return {laneLists=lanes}
end

-- The first switch chord joins the narrow platform median. The remainder
-- of the clear switch shell uses normal offsets, including at the ports.
local function switchStrip(ctx,side,count,point)
 local function aligned(f)
  local x,y,z=point(f)
  if x==0 or x==ctx.length then y=y<0 and -1.14 or 1.14 end
  return x,y,z
 end
 local x,y,z=aligned(0)
 if count==1 and (x==0 or x==ctx.length)then
  local u,v,w=aligned(1)
  strip(ctx,side,2,function(f)return x+(u-x)*f,y+(v-y)*f,z+(w-z)*f end)
 else strip(ctx,side,count,aligned)end
end

return function(result,params,length)
 local L=length or ({40,60,80,100,120})[tonumber(params.platformLength)] or 80
 local through=tonumber(params.stationType)==1
 local turnback=through and tonumber(params.turnback)==2
 local location=tonumber(params.placement)or 2
 local spec={placement=location==1 and "underground" or location==3 and "elevated" or "surface",
  stationType=through and "through" or "terminus",turnback=turnback,platformLength=L}
 local variable=config.read(params,spec)
 local plan=network.plan(variable or {tracks=2,connections=1,length=L,terminus=not through,turnback=turnback})
 if not variable then plan.approach=through and not turnback and 10 or 30 end
 local models=clearOverhead(result.subconstructions[1])
 local start=#models+1
 local ctx={plan=plan,length=L,models=models,elevated=location==3,underground=location==1,through=through,turnback=turnback,variable=variable}
 for _,t in ipairs(plan.tracks)do
  t.side=plan.platforms[t.platform].y<t.y and 1 or -1
  -- The outer fence is 1.50 m from a bare track. Keep the 9 cm half-width
  -- inside it and turn the bracket inward. Interior gaps use the free offset.
  local outer=t.side<0 and t.y==plan.tracks[1].y or t.side>0 and t.y==plan.tracks[#plan.tracks].y
  local narrow=outer or ctx.underground
  t.offset=t.side*(narrow and 1.36 or 1.62)
  t.bracket=narrow and -t.side or t.side
 end
 local index=1
 for _,group in ipairs(plan.groups)do
  port(ctx,result.edgeLists[index],group,-1)
  index=index+1
  if through then
   port(ctx,result.edgeLists[index],group,1)
   index=index+1
  end
 end
 local crossing=location==2 and through and tonumber(params.ulrPlatformAccess)==2
 ctx.crossing=crossing
 local straight=not variable and through and not turnback
 for _,t in ipairs(plan.tracks)do
  if crossing then
   -- The 2.5 m walks are 1.5 m from the ends, plus 25 cm of clearance.
   if straight then platform(ctx,t,-10,0);platform(ctx,t,L,L+10)end
   platform(ctx,t,3,L-3)
  elseif straight then platform(ctx,t,-10,L+10)
  else platform(ctx,t,0,L)end
 end
 if (location==2 or location==3 or (ctx.underground and not straight)) and not plan.config.oneWay then
  local flanks=require "mrnickert_ultimate_metro::/station_power_flanks.lua"
  local sub=result.subconstructions[1]
  if ctx.underground then sub=undergroundSwitch(ctx,sub,result.edgeLists[1])end
  local render=ctx.underground and switchStrip or strip
  for _,group in ipairs(plan.groups)do
   local islandSplit=variable and variable.island and #plan.tracks==5 and #plan.groups==3
    and (not through or turnback)
   if (#plan.tracks==1 or group.count>=2 or islandSplit) and (not through or turnback or group.count~=2) then
    flanks(ctx,sub,group,-1,render,deck)
    if through then flanks(ctx,sub,group,1,render,deck)end
   end
  end
 end
 place(models,start,plan,result.edgeLists[1])
end
