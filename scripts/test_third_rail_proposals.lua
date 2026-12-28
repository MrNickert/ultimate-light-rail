-- Restricted globals mirror the game sandbox. No command API is available.
rawequal=nil
rawget=nil
rawset=nil
collectgarbage=nil
local logs={}
log={message=function(s)logs[#logs+1]=s end}
_=function(x)return x end
local core='mrnickert_ultimate_metro::/'
local modules,orig={},require
function require(n)
 if n:sub(1,#core)~=core then return orig(n)end
 if not modules[n]then modules[n]=assert(loadfile('content/'..n:sub(#core+1)))()end
 return modules[n]
end
local id=32
local S=require(core..'gui/ulr_builder/shared.lua')
local third=core..'ulr_n01.street_template'
api={res={edgeDecorationRep={find=function(s)if s==core..'ulr_n01.edge' then return id elseif s==core..'ulr_rail_fence.edge' then return 21 end;error(s) end}},type={enum={RoadType={TRACK=0,STREET=1}},ComponentType={BASE_EDGE=1}},engine={}}
assert(loadfile('content/gui/ulr_builder/runtime.script.lua'))()
local rt=data()
local function evt(s,n,p)return rt.guiHandleEvent(nil,nil,nil,nil,s,n,p)end
local function arm(target)
 evt('ulr',S.EVENT_SET_PARAMS,{ulrElectrification=target,mode=2,resName=target or S.RAIL,count=1,side=S.SIDE_LEFT,spacing=S.GAP,reverse=false})
end
local function copy(t)
 if type(t)~='table'then return t end
 local r={}
 for k,v in pairs(t)do r[k]=copy(v)end
 return r
end
local function equal(x,y,where)
 where=where or ''
 if type(x)~='table'then assert(x==y,where..' '..tostring(x)..' vs '..tostring(y));return end
 assert(type(y)=='table',where)
 for k,v in pairs(x)do equal(v,y[k],where..'.'..k)end
 for k in pairs(y)do assert(x[k]~=nil,where..'.'..k)end
end
local function row(i,source,ds,old)
 return {entity=old and 1000+i or -i,extra='metadata',comp={roadType=0,node0=i,node1=i+1,roadTemplate=source,edgeDecorations=copy(ds),clone=copy,objects={{17931,2}},position0={i,0,0},position1={i+1,0,0},laneConfigs={{width=4,speed=(source==third and 110 or 100)/3.6}},typeIndex=3}}
end
local function proposal(ds,src)
 local old=row(1,src or third,ds,true)
 return {{proposal={removedSegments={old},addedSegments={row(1,S.RAIL,ds)}}},{errorState={critical=false,messages={}}},{}}
end
local function create(p)return evt('streetTrackModifier','builder.proposalCreate',p)end
local function blocked(p,case)
 local d=create(p)
 assert(d and d.errorMessages and next(d.errorMessages),'missing block '..case..' '..tostring(logs[#logs]))
end
local function accepted(p,case)
 local d=create(p)
 assert(not(d and d.errorMessages and next(d.errorMessages)),'unexpected block '..case..' '..tostring(logs[#logs]))
end
local function railPair(side)return {{21,false},{id,side},{44,true},{21,true}}end
local expected={{21,false},{44,true},{21,true}}
local function success(p,out,name)
 local wanted=copy(p)
 wanted[1].proposal.addedSegments[1].comp.edgeDecorations=copy(out)
 accepted(p,name)
 equal(wanted,p,name)
 accepted(p,name..' again')
 equal(wanted,p,name..' again')
end

-- Third rail may only add a single rail. A native toggle must block the full preview.
do
arm(third)
local function changed(src,dst,d0,d1)
 local p=proposal(d0,src)
 p[1].proposal.addedSegments[1]=row(1,dst,d1)
 return p
end
local function check(p,yes,scenario)
 local old=copy(p)
 local r=create(p)
 if yes then assert(r==nil,'blocked '..scenario..' '..tostring(logs[#logs]))
 else assert(r and r.errorMessages and r.errorMessages.ULR_THIRD_RAIL_BLOCKED,'unblocked '..scenario)end
 equal(old,p,scenario)
end
for _,side in ipairs({true,false})do
 for _,profile in ipairs({S.RAIL,third})do
  check(changed(profile,third,{},{{id,side}}),true,'bare placement')
  check(changed(profile,third,expected,railPair(side)),true,'fence placement')
  check(changed(profile,third,{},{{id,side},{id,not side}}),false,'double addition')
  check(changed(profile,third,railPair(side),railPair(side)),false,'no-op')
  check(changed(profile,S.RAIL,railPair(side),expected),false,'toggle')
  check(changed(profile,third,railPair(side),expected),false,'drop')
  check(changed(profile,third,railPair(side),railPair(not side)),false,'switch side')
  check(changed(profile,third,railPair(side),{{21,false},{id,side},{id,not side},{44,true},{21,true}}),false,'second side')
 end
end
local p=changed(S.RAIL,third,expected,railPair(true))
local c=p[1].proposal.addedSegments[1].comp
c.node0,c.node1=c.node1,c.node0
check(p,false,'reversed fence lost')
for _,pair in ipairs(c.edgeDecorations)do pair[2]=not pair[2]end
check(p,true,'reversed placement')
check(changed('foreign',third,expected,railPair(true)),false,'foreign conversion')
check(changed(S.RAIL,S.RAIL,expected,railPair(true)),false,'wrong profile')
check(changed(S.RAIL,third,expected,{{id,true}}),false,'lost fence')
check(changed(S.RAIL,third,expected,expected),false,'no rail added')
print('PASS placement only, sides, prior third, stock and foreign, no-op/reversal/fence')
p=changed(S.RAIL,third,expected,railPair(false));local st=p[1].proposal
for i=2,42 do
 local profile=({S.RAIL,third,S.RAIL,'foreign'})[1+i%4]
 local ds=profile==third and railPair(true) or expected
 local add=profile==S.RAIL and i%3==0
 local orig=row(i,profile,ds,true)
 local new=row(i,add and third or profile,add and railPair(false)or ds)
 if i%2==1 then
  new.comp.node0,new.comp.node1=new.comp.node1,new.comp.node0
  for _,pair in ipairs(new.comp.edgeDecorations)do pair[2]=not pair[2]end
 end
 table.insert(st.addedSegments,1,new)
 st.removedSegments[i]=orig
end
check(p,true,'long mixed unchanged neighbors')
local function bad(change,name)
 local q=copy(p);change(q[1].proposal)
 check(q,false,name)
end
bad(function(s)s.addedSegments[2].comp.edgeDecorations[2][2]=true end,'late side movement')
bad(function(s)table.remove(s.addedSegments[2].comp.edgeDecorations,2)end,'late rail toggle')
bad(function(s)table.insert(s.addedSegments[2].comp.edgeDecorations,{id,true})end,'late rail duplicate')
bad(function(s)s.addedSegments[2].comp.roadTemplate=S.RAIL end,'late removal profile')
bad(function(s)table.remove(s.addedSegments)end,'unmatched source')
bad(function(s)s.removedSegments[4]=copy(s.removedSegments[2])end,'ambiguous source')
bad(function(s)s.addedSegments[2].comp.node1=-1 end,'unresolved endpoint')
local toggle=changed(third,S.RAIL,railPair(true),expected)
local intact=copy(toggle)
assert(not evt('streetTrackModifier','builder.proposalApply',toggle))
assert(not evt('other','builder.proposalCreate',toggle))
arm(nil);accepted(toggle,'unselected');arm(third)
equal(toggle,intact)
toggle[2].errorState.critical=true;accepted(toggle,'native failure');toggle[2].errorState.critical=false
for i=1,3 do
 check(toggle,false,'repeat invalid')
 check(changed(S.RAIL,third,expected,railPair(false)),true,'repeat valid')
 evt('streetTrackModifier','builder.proposalApply',toggle)
end
print('PASS placement-only guard, mixed selections, reversed endpoints and event scope')
end

-- Overhead removes only the owned rail through the nested proposal setter.
id=32
arm(S.RAIL)
local p=proposal(railPair(false));local before=copy(p)
local original=p[1].proposal
local nestedWrites,parentWrites=0,0
local parent=setmetatable({},{__index=function(_,k)
 if k=='proposal' then
  return setmetatable({},{__index=function(_,k)return copy(original[k])end,
   __newindex=function(_,k,v)assert(k=='addedSegments');nestedWrites=nestedWrites+1;original[k]=copy(v)end})
 end
end,__newindex=function()parentWrites=parentWrites+1;error('read-only proposal parent')end})
p[1]=parent

accepted(p,'read-only parent with writable nested proposal')
assert(nestedWrites==1 and parentWrites==0)
equal(before[1].proposal.removedSegments,original.removedSegments)
equal(original.addedSegments[1].comp.edgeDecorations,expected)
accepted(p,'read-only parent repeated')
assert(nestedWrites==1 and parentWrites==0)
print('PASS read-only parent, nested setter, fresh getters, repeated no-op')
arm(S.RAIL)
for _,side in ipairs({true,false})do
 success(proposal(railPair(side)),expected,'side '..tostring(side))
 success(proposal(railPair(side),S.RAIL),expected,'residual rail on normal profile')
 success(proposal({{id,side}}),{},'rail only')
end
success(proposal({{id,false},{21,false},{id,true},{44,true},{21,true}}),expected,'both rails')
local p=proposal(railPair(true))
p[1].proposal.addedSegments[1].comp.edgeDecorations=copy(expected)
success(p,expected,'already absent in proposal')
success(proposal(expected,S.RAIL),expected,'ordinary no rail')
p=proposal(railPair(true));local c=p[1].proposal.addedSegments[1].comp
c.node0,c.node1=c.node1,c.node0
c.edgeDecorations={{21,true},{id,false},{44,false},{21,false}}
success(p,{{21,true},{44,false},{21,false}},'reversed')
p=proposal(railPair(true))
local st=p[1].proposal
for i=2,27 do
 local old=row(i,i%3==0 and S.RAIL or third,i%3==0 and expected or railPair(i%2==0),true)
 st.removedSegments[i]=old
 table.insert(st.addedSegments,1,row(i,S.RAIL,old.comp.edgeDecorations))
end
local street=row(28,'other.street_template',{{id,true}},true);street.comp.roadType=1
st.removedSegments[28]=street;st.addedSegments[28]=copy(street)
local want=copy(p)
for i=1,27 do want[1].proposal.addedSegments[i].comp.edgeDecorations=copy(expected)end
accepted(p,'mixed long')
equal(want,p,'mixed long')
print('PASS both sides, paired rails, residual rail, preserved metadata/objects, reversed, native removal, long mixed + street')
blocked(proposal(expected),'third with no rail')
assert(create(proposal(expected)).errorMessages.ULR_OVERHEAD_BLOCKED)
blocked(proposal(railPair(false),'foreign'),'foreign')
blocked(proposal(expected,'foreign'),'foreign without rail')
p=proposal(railPair(true));p[1].proposal.addedSegments[1].comp.edgeDecorations={{id,true},{21,false}}
blocked(p,'missing fence')
p=proposal(railPair(true));p[1].proposal.addedSegments[1].comp.node1=99
blocked(p,'unmatched endpoints')
p=proposal(railPair(true));p[1].proposal.removedSegments[2]=copy(p[1].proposal.removedSegments[1])
blocked(p,'ambiguous')
p=proposal(railPair(true));p[1].proposal.addedSegments[1].comp.roadTemplate='foreign'
blocked(p,'wrong target')
p=proposal(railPair(true));p[1].proposal.addedSegments[1].comp.edgeDecorations[1][2]=true
blocked(p,'changed physical side')
p=proposal(railPair(true));id=-1;blocked(p,'no decoration resource');id=32
for _,kind in ipairs({'ignored setter','readonly setter'})do
 p=proposal(railPair(true))
 local s=p[1].proposal
 local nested=setmetatable({},{
  __index=function(_,k)return copy(s[k])end,
  __newindex=function(_,k)
   assert(k=='addedSegments')
   if kind=='readonly setter' then error('read only')end
  end
 })
 p[1]={proposal=nested}
 blocked(p,kind)
 equal(s.addedSegments[1].comp.edgeDecorations,railPair(true))
end
print('PASS safety checks, absent resource, lost/failed writes')
for _,target in ipairs({false,third,S.RAIL})do
 arm(target or nil);p=proposal(railPair(false));local before=copy(p)
 if not target then accepted(p,'other selection')elseif target==third then blocked(p,'third cannot revert') end
 evt('streetTrackModifier','builder.proposalApply',p)
 evt('other','builder.proposalCreate',p)
 p[2].errorState.critical=true;before[2].errorState.critical=true
 accepted(p,'critical native preview')
 equal(before,p,'out of scope')
end
arm(S.RAIL)
for i=1,3 do
 p=proposal(railPair(i%2==0));p[1].proposal.addedSegments[1].entity=-i
 success(p,expected,'many previews')
 if i%2==0 then evt('streetTrackModifier','builder.proposalApply',p)end
end
id=0;success(proposal(railPair(false)),expected,'id=0')
print('PASS runtime event scope, critical bypass, repeated previews, rail ID 0')
arm(S.RAIL)
p=proposal(railPair(false));st=p[1].proposal
st.removedSegments[2]=row(4,third,railPair(true),true)
st.addedSegments[2]=row(4,S.RAIL,{{21,true}})
local first=copy(st.addedSegments[1])
blocked(p,'late mismatch')
equal(first,st.addedSegments[1],'first edge untouched on validation failure')
p=proposal(railPair(false));st=p[1].proposal
st.addedSegments[1].comp.objects={{17973,2}}
local source=copy(st.removedSegments)
st.addedSegments[1].comp.edgeDecorations=st.removedSegments[1].comp.edgeDecorations
accepted(p,'shared list and remapped object')
equal(st.removedSegments,source)
equal(st.addedSegments[1].comp.objects,{{17973,2}})
equal(st.addedSegments[1].comp.edgeDecorations,expected)
p=proposal(railPair(true));st=p[1].proposal;st.addedSegments[1].comp.clone=function(self)return self end
blocked(p,'aliased clone')
p=proposal(railPair(true));st=p[1].proposal;st.addedSegments[1].comp.clone=function()error('clone unavailable')end
blocked(p,'clone failed')
p=proposal(railPair(false));st=p[1].proposal
local mutable=copy(st)
p[1]=setmetatable({},{__index=function(_,k)if k=='proposal'then return copy(mutable)end end,__newindex=function(_,k,v)if k=='proposal'then mutable=copy(v)end end})
blocked(p,'detached value-copy result must be refused')
equal(mutable.addedSegments[1].comp.edgeDecorations,railPair(false))
equal(mutable.removedSegments,st.removedSegments)
print('PASS late failure, no partial write, shared list, remapped objects, clone failure, by-value model')

arm(S.RAIL)
p=proposal(railPair(true),S.RAIL)
st=p[1].proposal
st.addedSegments[1]=st.removedSegments[1]
local original=copy(st.removedSegments)
blocked(p,'same segment alias')
equal(original,st.removedSegments)
print('PASS blocked segment alias, input intact')
local function equality(a,b)return true end
local mt={__eq=equality}
local function distinctClone(self)return setmetatable(copy(self),mt)end
p=proposal(railPair(true))
st=p[1].proposal
setmetatable(st.addedSegments[1],mt)
setmetatable(st.removedSegments[1],mt)
setmetatable(st.addedSegments[1].comp,mt)
st.addedSegments[1].comp.clone=distinctClone
local originalAdded=st.addedSegments[1].comp
assert(st.addedSegments[1]==st.removedSegments[1])
assert(distinctClone(originalAdded)==originalAdded)
success(p,expected,'distinct-but-equal segments/components')
equal(originalAdded.edgeDecorations,railPair(true),'distinct native clone')
print('PASS distinct clones and segment objects with __eq returning true accepted')
assert(#logs==0,'unexpected proposal telemetry')
