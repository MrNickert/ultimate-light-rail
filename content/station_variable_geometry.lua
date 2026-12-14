-- Geometry primitives shared by the new surface/elevated architecture.
local track=require "mrnickert_ultimate_metro::/station_turnback_track.lua"
local M={}
function M.matrix(x,y,z,sx,sy,sz)return {sx or 1,0,0,0,0,sy or 1,0,0,0,0,sz or 1,0,x,y,z,1}end
function M.rect(x0,x1,y0,y1,z)return {{x0,y0,z or 0},{x1,y0,z or 0},{x1,y1,z or 0},{x0,y1,z or 0}}end
function M.add(ctx,id,t)ctx.sub.models[#ctx.sub.models+1]={id=id,transf=t}end
function M.walk(ctx,points,public)
 local lane=track.lane(points,{"PERSON"},false,public or false)
 ctx.sub.laneLists[#ctx.sub.laneLists+1]=lane
 return #ctx.sub.laneLists-1
end
function M.slab(ctx,x0,x1,y0,y1,top,thickness,visual)
 while x0<x1-1e-8 do
  local span=math.min(6,x1-x0)
  M.add(ctx,visual and "mrnickert_ultimate_metro::/elevated_concrete_visual.mdl"or "mrnickert_ultimate_metro::/elevated_concrete.mdl",M.matrix(x0,y0,top,span/6,(y1-y0)/4,thickness/2.4))
  x0=x0+span
 end
end
-- Keep collision-bearing slabs intact; a continuous world-mapped finish
-- removes the dependency between top texture density and slab dimensions.
function M.deckSlab(ctx,x0,x1,y0,y1,top,thickness)
 M.slab(ctx,x0,x1,y0,y1,top,thickness)
 M.add(ctx,"mrnickert_ultimate_metro::/elevated_deck_finish.mdl",M.matrix(x0,y0,top+0.025,(x1-x0)/6,(y1-y0)/4,1))
end
function M.floor(ctx,x0,x1,y0,y1)
 while x0<x1-1e-8 do
  local span=math.min(20,x1-x0)
  M.add(ctx,"mrnickert_ultimate_metro::/platform20.mdl",M.matrix(x0,(y0+y1)/2,ctx.H,span/20,(y1-y0)/5,1))
  x0=x0+span
 end
end
function M.fence(ctx,x0,x1,y,z,rise)
 local count=math.ceil((x1-x0)/1.6)
 for i=1,count do
  local span=(x1-x0)/count
  local t=M.matrix(x0+(i-0.5)*span,y,z+(rise or 0)*(i-0.5)/count,span/1.6,1,1)
  t[3]=(rise or 0)/count/1.6
  M.add(ctx,"mrnickert_ultimate_metro::/lightrail_fence.mdl",t)
 end
end
-- Follow an arbitrary outer-boundary segment; mesh local X is the panel run.
function M.fenceSegment(ctx,a,b)
 local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
 local length=math.sqrt(dx*dx+dy*dy)
 if length<1e-8 then return end
 local count=math.ceil(length/1.6)
 for i=1,count do
  local f=(i-0.5)/count
  M.add(ctx,"mrnickert_ultimate_metro::/lightrail_fence.mdl",{dx/count/1.6,dy/count/1.6,dz/count/1.6,0,-dy/length,dx/length,0,0,0,0,1,0,a[1]+dx*f,a[2]+dy*f,a[3]+dz*f,1})
 end
end
function M.guard(ctx,x,y0,y1,z)
 local count=math.ceil((y1-y0)/1.6)
 for i=1,count do
  local span=(y1-y0)/count
  M.add(ctx,"mrnickert_ultimate_metro::/lightrail_fence.mdl",{0,span/1.6,0,0,-1,0,0,0,0,0,1,0,x,y0+(i-0.5)*span,z,1})
 end
end
function M.ground(ctx,face,key)
 local pieces={face}
 -- Paint must not cover an underpass cutout. The native hole material remains
 -- a separate face; remove its rectangle from every ordinary ground fill.
 for _,hole in ipairs(ctx.terrainOpenings or {})do
  local remaining={}
  for _,piece in ipairs(pieces)do
   local x0,x1,y0,y1=piece[1][1],piece[2][1],piece[1][2],piece[3][2]
   local a,b,c,d=math.max(x0,hole[1]),math.min(x1,hole[2]),math.max(y0,hole[3]),math.min(y1,hole[4])
   if a>=b or c>=d then remaining[#remaining+1]=piece
   else
    local function add(l,r,low,high)if r>l and high>low then remaining[#remaining+1]=M.rect(l,r,low,high,piece[1][3])end end
    add(x0,a,y0,y1);add(b,x1,y0,y1);add(a,b,y0,c);add(a,b,d,y1)
   end
  end
  pieces=remaining
 end
 for _,piece in ipairs(pieces)do ctx.sub.groundFaces[#ctx.sub.groundFaces+1]={face=piece,modes={{type="FILL",key=key or "::/stations/shared/industry_floor_high_priority.gtex"}}}end
end
return M
