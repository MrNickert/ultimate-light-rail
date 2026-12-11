-- Cubic tram routes with staggered attachments, resolved into shared nodes.
local track=require 'mrnickert_ultimate_metro::/station_turnback_track.lua'
local M={}
local EPS=1e-8
function M.at(c,x)
 local span=c.x1-c.x0
 local t=(x-c.x0)/span
 local a=2*c.y0-2*c.y1+span*(c.m0+c.m1)
 local b=-3*c.y0+3*c.y1-span*(2*c.m0+c.m1)
 local d=span*c.m0
 return ((a*t+b)*t+d)*t+c.y0,((3*a*t+2*b)*t+d)/span
end
local function roots(a,b,c,d)
 local divisions={0,1}
 local function cut(t)if t>EPS and t<1-EPS then divisions[#divisions+1]=t end end
 if math.abs(a)<EPS then
  if math.abs(b)>EPS then cut(-c/(2*b))end
 else
  local disc=4*b*b-12*a*c
  if disc>=0 then local r=math.sqrt(disc);cut((-2*b-r)/(6*a));cut((-2*b+r)/(6*a))end
 end
 table.sort(divisions)
 local function f(t)return ((a*t+b)*t+c)*t+d end
 local result={}
 for _,t in ipairs(divisions)do if math.abs(f(t))<EPS then result[#result+1]=t end end
 for i=1,#divisions-1 do
  local lo,hi=divisions[i],divisions[i+1]
  if f(lo)*f(hi)<0 then
   for _=1,48 do local m=(lo+hi)/2;if f(lo)*f(m)<=0 then hi=m else lo=m end end
   result[#result+1]=(lo+hi)/2
  end
 end
 return result
end
function M.build(curves,bidirectional)
 local cuts,points={},{ }
 local function point(x,y)
  if math.abs(x)<EPS then x=0 end;if math.abs(y)<EPS then y=0 end
  local key=string.format('%.7f:%.7f',x,y)
  if not points[key]then points[key]={x,y,0}end
  return points[key]
 end
 for i,c in ipairs(curves)do
  assert(c.x1>c.x0)
  cuts[i]={{x=c.x0,p=point(c.x0,c.y0)},{x=c.x1,p=point(c.x1,c.y1)}}
 end
 for i=1,#curves do for j=i+1,#curves do
  local a,b=curves[i],curves[j]
  local lo,hi=math.max(a.x0,b.x0),math.min(a.x1,b.x1)
  if hi-lo>EPS then
   local ay0,am0=M.at(a,lo);local by0,bm0=M.at(b,lo)
   local ay1,am1=M.at(a,hi);local by1,bm1=M.at(b,hi)
   local d0,d1,m0,m1=ay0-by0,ay1-by1,(am0-bm0)*(hi-lo),(am1-bm1)*(hi-lo)
   local ca,cb,cc,cd=2*d0-2*d1+m0+m1,-3*d0+3*d1-2*m0-m1,m0,d0
   assert(math.abs(ca)+math.abs(cb)+math.abs(cc)+math.abs(cd)>EPS,'coincident compact tram routes')
   for _,t in ipairs(roots(ca,cb,cc,cd))do
    local x=lo+(hi-lo)*t
    -- Multiple roots at an existing endpoint can drift by sub-micrometres.
    -- Snap them to that endpoint before node canonicalisation.
    if math.abs(x-lo)<1e-5 then x=lo elseif math.abs(x-hi)<1e-5 then x=hi end
    local y=M.at(a,x);local p=point(x,y)
    cuts[i][#cuts[i]+1]={x=x,p=p};cuts[j][#cuts[j]+1]={x=x,p=p}
   end
  end
 end end
 local output={}
 for i,c in ipairs(curves)do
  table.sort(cuts[i],function(a,b)return a.x<b.x end)
  local unique={}
  for _,cut in ipairs(cuts[i])do if #unique==0 or cut.x-unique[#unique].x>1e-6 then unique[#unique+1]=cut end end
  local nodes={}
  for j=1,#unique-1 do
   local a,b=unique[j],unique[j+1];local span=b.x-a.x
   local _,ma=M.at(c,a.x);local _,mb=M.at(c,b.x)
   if c.forward then
    nodes[#nodes+1]={a.p,{span,ma*span,0},2};nodes[#nodes+1]={b.p,{span,mb*span,0},2}
   else
    table.insert(nodes,1,{a.p,{-span,-ma*span,0},2});table.insert(nodes,1,{b.p,{-span,-mb*span,0},2})
   end
  end
  output[#output+1]={nodes=nodes,transportModes=track.modes,speedLimit=40,forwardOnly=not bidirectional,needsReservation=true,linkable=false}
 end
 return output
end
return M
