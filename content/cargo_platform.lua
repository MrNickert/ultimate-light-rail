-- Visual finish only. The original structural decks, access openings, lanes
-- and the engine's live cargo display remain authoritative.
local furniture={
 ["::/stations/street/small_stops/small_new.mdl"]=true,
 ["::/assets/buildings/res/grd_frn/bench_c_metal.mdl"]=true,
 ["::/assets/buildings/com/misc/trashcan_c_01.mdl"]=true,
 ["::/assets/stations/street/tickets_era_c_1.mdl"]=true,
 ["::/assets/stations/rail/era_c_perron_pillar.mdl"]=true,
 ["::/assets/stations/rail/era_c_perron_holder.mdl"]=true,
 ["mrnickert_ultimate_metro::/elevated_platform_roof.mdl"]=true,
 ["mrnickert_ultimate_metro::/platform_roof20.mdl"]=true,
}

-- Positive across points from the stop towards its own platform. On a
-- shared island two stops face one another across a 5 m slab and two 1.5 m
-- track clearances. Use the actual stops so track order and yaw don't matter.
local function across(face,x,y)
 return (x-face.stop[1])*face.dy-(y-face.stop[2])*face.dx
end
local function neighbour(sub,face)
 for _,terminal in ipairs(sub.station.terminals)do
  local ref=terminal.vehicleNode
  local pos=sub.laneLists[ref[1]+1].nodes[ref[2]+1][1]
  if math.abs(across(face,pos[1],pos[2])-8)<1e-5 then return terminal end
 end
end

local function deck(models,f,length,underpass)
 local underground=f.stop[3]<0
 local outer=underground and 4.5 or (f.neighbour and 4 or 6.5)
 local function strip(a,b,inner,edge)
  local width=edge-inner
  local offset=(edge+inner)/2
  -- Local mesh X runs across the platform and Y along it. Repeat every
  -- ten metres. Recess the mesh base into the slab, leaving a 12 mm finish.
  while a<b-1e-6 do
   local span=math.min(10,b-a)
   local x=a+span/2
   models[#models+1]={id="mrnickert_ultimate_metro::/cargo_platform.mdl",transf={
    f.dy*width/10,-f.dx*width/10,0,0, f.dx*span/10,f.dy*span/10,0,0, 0,0,0.08,0,
    f.stop[1]+f.dx*x+f.dy*offset,f.stop[2]+f.dy*x-f.dx*offset,f.floor-0.0156,1}}
   a=a+span
  end
 end
 -- The underground stairs lie beyond the 3 m platform, inside the hall.
 local hole=underpass and 10 or (f.stop[3]>0 and 9)
 if not hole then strip(-length/2,length/2,1.5,outer);return end
 local half=underpass and 1.6 or 1.2
 strip(-length/2,-hole,1.5,outer)
 strip(-hole,hole,1.5,4-half)
 if not f.neighbour then strip(-hole,hole,4+half,outer) end
 strip(hole,length/2,1.5,outer)
end

local function replace(model,faces)
 if not furniture[model.id] then return false end
 local t=model.transf
 for _,f in ipairs(faces)do
  -- Shared passenger furniture belongs to the whole island. Keep it
  -- whenever either side still serves passengers. Exclude street plazas.
  if not (f.neighbour and f.neighbour.passengers) and
    t[15]>=f.floor-1.11 and t[15]<=f.floor+4 then
   local y=across(f,t[13],t[14])
   if y>=1.5 and y<=(f.stop[3]<0 and 10 or 6.5) then return true end
  end
 end
 return false
end

return function(sub,faces,length,underpass)
 local models={}
 for _,face in ipairs(faces)do face.neighbour=neighbour(sub,face) end
 for _,model in ipairs(sub.models)do
  if not replace(model,faces) then models[#models+1]=model end
 end
 for _,face in ipairs(faces)do deck(models,face,length,underpass) end
 sub.models=models
end
