-- Test the actual native-menu adapter against stubbed native descriptors.
local setField=rawset
rawequal,rawget,rawset,collectgarbage=nil,nil,nil,nil
local logs,events={},{}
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
local A='ACTION_TRACK_BUILDER_UPGRADER'
local S=require(core..'gui/ulr_builder/shared.lua')
local defs={resName=S.RAIL,action=A,availability={yearFrom=1925},params={{key='mode'},{key='undergroundMode'}}}
local fence={resName=core..'ulr_rail_fence.edge',resIndex=21,action='ACTION_TRACK_EDGE_DECORATION_TOOL',builderAudioRes={'barrier'}}
local menus={TRACKS={{{category='tracks'},{defs}},{{category='rail_tools'},{fence}}}}
local cat=require(core..'gui/catalog.lua')
for i=1,2 do cat.inject(menus) end
local tools=menus.LIGHT_RAIL[2][2]
local t={}
for _,v in ipairs(tools)do if v.ulrElectrification then assert(not t[v.ulrElectrification]);t[v.ulrElectrification]=v end end
local third=core..'ulr_n01.street_template'
assert(t[third] and t[S.RAIL] and t[third].resName~=t[S.RAIL].resName)

api={res={edgeDecorationRep={find=function(s)if s==core..'ulr_n01.edge' then return id elseif s==fence.resName then return 21 end;error(s) end}},gui={fireGuiScriptEvent=function(a,b,c)events[#events+1]=c end}}
local builtin={ActionDescriptor=function(t)return t end}
local mode='normal'
local util={getTrackDefinitions=function()return{defs}end,getStreetDefinitions=function()return{}end,getActionParams=function(def,p)
 local out={}
 if def and def.action==A and p.mode==2 then
  local m={resName=def.resName,overrideLaneConfigs=true,overrideEdgeDecorations=false}
  if mode=='unstableDecoration' then
   local count=0
   setmetatable(out,{__index=function(_,k)
    if k=='trackEdgeModifier' then
     count=count+1
     return {edgeDecoration=count==1 and -1 or 73,resName=def.resName,overrideLaneConfigs=true,overrideEdgeDecorations=false}
    end
   end})
  elseif mode=='overheadSentinel' then
   m.edgeDecoration=-1
   out.trackEdgeModifier=setmetatable({},{__index=m,__newindex=function(obj,k,v)error('unexpected write '..k)end})
  elseif mode=='badTarget' then m.resName='foreign';out.trackEdgeModifier=m
  elseif mode=='wrongDecoration' then m.edgeDecoration=32;out.trackEdgeModifier=m
  elseif mode=='wrongLane' then m.overrideLaneConfigs=false;out.trackEdgeModifier=m
  elseif mode=='wrongOverride' then m.overrideEdgeDecorations=true;out.trackEdgeModifier=m
  elseif mode=='lost' then setmetatable(out,{__index=function(_,k)if k=='trackEdgeModifier' then return {resName=m.resName} end end})
  elseif mode=='loseRevert' then out.trackEdgeModifier=setmetatable(m,{__newindex=function(obj,k,v)if k~='resNameRevert' then setField(obj,k,v)end end})
  elseif mode=='rejectRevert' then out.trackEdgeModifier=setmetatable(m,{__newindex=function(obj,k,v)if k=='resNameRevert' then error('unwritable')end;setField(obj,k,v)end})
  elseif mode=='reject' then out.trackEdgeModifier=setmetatable(m,{__newindex=function()error('readonly')end})
  else out.trackEdgeModifier=m end
 end
 return {constructionActionParams=out}
end}
ug_require=function(s)if s:find('construction_react_util')then return util else return builtin end end
assert(require(core..'gui/ulr_builder/menu.lua').install())
local p={mode=1}
for _,k in ipairs({third,S.RAIL})do
 local m=util.getActionParams(t[k],p).constructionActionParams.trackEdgeModifier
 assert(m and m.resName==k and m.overrideLaneConfigs==true and m.overrideEdgeDecorations==false)
 if k==third then
  assert(m.edgeDecoration==id and m.resNameRevert==S.RAIL)
 else
  assert(m.resNameRevert==nil and m.edgeDecoration==nil)
 end
 local key=k==third and "ULR_THIRD_RAIL" or "ULR_OVERHEAD"
 assert(t[k].name==key.."_NAME" and t[k].description==key.."_DESC")
 assert(t[k].icon.icon==t[k].resName and t[k].previewIcon.icon==t[k].resName:gsub("%.tga$","_preview.tga"))
 assert(#t[k].params==1 and t[k].params[1].key=="undergroundMode")
 assert(events[#events].ulrElectrification==k and events[#events].mode==2 and events[#events].count==1 and p.mode==1 and t[k].resName~=k)
end
for _,k in ipairs({'lost','reject','missing','loseRevert','rejectRevert'})do
 mode=k;id=k=='missing' and -1 or 32
 assert(not util.getActionParams(t[third],p).constructionActionParams.trackEdgeModifier)
end
mode='overheadSentinel'
local clean=util.getActionParams(t[S.RAIL],p).constructionActionParams.trackEdgeModifier
assert(clean and clean.edgeDecoration==-1 and clean.resName==S.RAIL and clean.overrideLaneConfigs and not clean.overrideEdgeDecorations)
for _,k in ipairs({'unstableDecoration','badTarget','wrongDecoration','wrongLane','wrongOverride'})do
 mode=k
 assert(not util.getActionParams(t[S.RAIL],p).constructionActionParams.trackEdgeModifier,k)
end
mode='normal';id=0
assert(util.getActionParams(t[third],p).constructionActionParams.trackEdgeModifier.edgeDecoration==0)
local ordinary=util.getActionParams(t[S.RAIL],p).constructionActionParams.trackEdgeModifier
assert(ordinary and ordinary.edgeDecoration==nil and ordinary.resNameRevert==nil and ordinary.resName==S.RAIL)
for _,d in ipairs({defs,{resName='other',action=A,params={}}, {resName=t[third].resName,action=A}})do
 local m=util.getActionParams(d,{mode=2}).constructionActionParams.trackEdgeModifier
 assert(m and m.resName==d.resName and m.edgeDecoration==nil and m.resNameRevert==nil)
end
util.getActionParams(nil,{})
-- The existing builder logs its installation once, independently of electrification.
for _,line in ipairs(logs)do
 assert(line:find('[ULR RAIL] Parallelism adapter installed:',1,true)==1,line)
end
assert(#logs<=1,'unexpected repeated builder telemetry')
print('PASS tool pair, stock isolation, missing/read-only/lost modifier and rail ID 0')
