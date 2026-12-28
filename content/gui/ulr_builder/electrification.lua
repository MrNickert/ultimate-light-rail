-- Only the ULR electrification tools use this adapter. TF3 owns the upgrade.
-- Keep the original ulr_n01 resource names for tracks saved with the prototype.
local M={}
local core="mrnickert_ultimate_metro::/"
local third=core.."ulr_n01.street_template"
local overhead=core.."ulr_light_rail.street_template"
function M.target(def)
 if not def or def.action~="ACTION_TRACK_BUILDER_UPGRADER" then return end
 if def.ulrElectrification==third and def.resName==core.."ui/ulr_third_rail.tga" then return third end
 if def.ulrElectrification==overhead and def.resName==core.."ui/ulr_overhead.tga" then return overhead end
end


local function railId()
 local rail=api.res.edgeDecorationRep.find(core.."ulr_n01.edge")
 assert(type(rail)=="number" and rail>=0,"missing-decoration")
 return rail
end

local function configure(result,target)
 local rail=railId()
 local modifier=result.constructionActionParams.trackEdgeModifier
 assert(modifier and modifier.resName==target,"missing-native-upgrade")
 local initial=modifier.edgeDecoration
 if target==third then
  modifier.edgeDecoration=rail
  modifier.overrideLaneConfigs=true
  modifier.overrideEdgeDecorations=false
  modifier.resNameRevert=overhead
 end
 -- Re-read the native descriptor. A retained wrapper can mask a failed write.
 local actual=result.constructionActionParams.trackEdgeModifier
 if target==third then
  assert(actual.resNameRevert==overhead,"revert-mismatch")
  assert(actual.edgeDecoration==rail,"decoration-mismatch")
 else
  assert(actual.edgeDecoration==initial and initial~=rail,"non-stock-decoration")
 end
 assert(actual.resName==target and actual.overrideLaneConfigs==true
  and actual.overrideEdgeDecorations==false,"descriptor-mismatch")
end

function M.configure(result,target)
 -- Never run a partial upgrade if the native descriptor cannot be verified.
 if not pcall(configure,result,target) and result then result.constructionActionParams={} end
end

-- Pair by unordered endpoints, never by proposal order. A split or duplicate
-- needs a different mapping before we can verify preservation of fence sides.
local function endpointKey(c)
 local a,b=c.node0,c.node1
 assert(a>=0 and b>=0 and a~=b,"unresolved-endpoints")
 return math.min(a,b)..":"..math.max(a,b)
end
local function filtered(c,rail)
 local kept,count={},0
 for _,pair in ipairs(c.edgeDecorations)do
  assert(type(pair[1])=="number" and type(pair[2])=="boolean","invalid-decoration")
  if pair[1]==rail then count=count+1 else kept[#kept+1]={pair[1],pair[2]} end
 end
 return kept,count
end
local function verify(expected,actual,reversed)
 assert(#expected==#actual,"other-decoration-count")
 for i,d in ipairs(expected)do
  assert(d[1]==actual[i][1] and (d[2]~=reversed)==actual[i][2],"other-decoration-changed")
 end
end
-- Table keys compare object identity even when typed clones define value equality.
local function sameObject(a,b)
 return ({[a]=true})[b]==true
end
local function restoreOverhead(param)
 if param[2].errorState.critical then return end
 local rail=railId()
 local street=param[1].proposal
 local track=api.type.enum.RoadType.TRACK
 local sources,plans={},{}
 local segments=street.addedSegments
 for _,segment in ipairs(street.removedSegments)do
  local c=segment.comp
  if c.roadType==track then
   assert(c.roadTemplate==overhead or c.roadTemplate==third,"foreign-track")
   local k=endpointKey(c)
   assert(not sources[k],"duplicate-source")
   local kept,n=filtered(c,rail)
   assert(n>0 or c.roadTemplate==overhead,"profile-change-without-rail")
   sources[k]={a=c.node0,kept=kept,segment=segment}
  end
 end
 for i,segment in ipairs(segments)do
  local c=segment.comp
  if c.roadType==track then
   assert(c.roadTemplate==overhead,"unexpected-target")
   local k=endpointKey(c)
   local src=assert(sources[k],"unmatched-target")
   sources[k]=nil
   local kept,n=filtered(c,rail)
   verify(src.kept,kept,src.a~=c.node0)
   if n>0 then
    assert(not sameObject(segment,src.segment),"shared-segment")
    local copy=c:clone()
    assert(not sameObject(copy,c),"shared-component")
    copy.edgeDecorations=kept
    plans[#plans+1]={index=i,copy=copy,kept=kept}
   end
  end
 end
 assert(not next(sources),"unmatched-source")
 if #plans==0 then return end
 -- Commit only after checking the whole selection. Preserve the native
 -- replacement component's remapped objects, lanes and all segment metadata.
 for _,plan in ipairs(plans)do
  local segment=segments[plan.index]
  segment.comp=plan.copy
  segments[plan.index]=segment
 end
 street.addedSegments=segments
 local fresh=param[1].proposal.addedSegments
 for _,plan in ipairs(plans)do
  local c=fresh[plan.index].comp
  assert(c.roadTemplate==overhead and c.node0==plan.copy.node0 and c.node1==plan.copy.node1,"write-target")
  verify(plan.kept,c.edgeDecorations,false)
 end
end
-- The native decoration modifier toggles existing rails. Do not edit the
-- placement proposal: reject the whole selection if any toggle would remove,
-- move or duplicate a rail. Revisit when TF3 provides an add-only modifier.
local function validatePlacement(param)
 if param[2].errorState.critical then return end
 local rail=railId()
 local street=param[1].proposal
 local track=api.type.enum.RoadType.TRACK
 local sources,added={},false
 for _,segment in ipairs(street.removedSegments)do
  local c=segment.comp
  if c.roadType==track then
   local k=endpointKey(c)
   assert(not sources[k],"duplicate-source")
   sources[k]=c
  end
 end
 for _,segment in ipairs(street.addedSegments)do
  local c=segment.comp
  if c.roadType==track then
   local k=endpointKey(c)
   local source=assert(sources[k],"unmatched-target")
   sources[k]=nil
   local reversed=source.node0~=c.node0
   local old,prior=filtered(source,rail)
   local new,count=filtered(c,rail)
   if prior==0 and count==1 then
    assert(source.roadTemplate==overhead or source.roadTemplate==third,"foreign-track")
    assert(c.roadTemplate==third,"unexpected-target")
    verify(old,new,reversed)
    added=true
   else
    -- Relay tracks can be present without being upgraded.
    assert(prior==count,"rail-toggle")
    assert(source.roadTemplate==c.roadTemplate,"unexpected-profile-change")
    verify(source.edgeDecorations,c.edgeDecorations,reversed)
   end
  end
 end
 assert(not next(sources),"unmatched-source")
 assert(added,"no-new-rail")
end

function M.prepare(target,param)
 if target~=third and target~=overhead then return end
 local placement=target==third
 if not pcall(placement and validatePlacement or restoreOverhead,param) then
  local message=placement and _("ULR_THIRD_RAIL_BLOCKED") or _("ULR_OVERHEAD_BLOCKED")
  return {errorMessages={[message]=true}}
 end
end
return M
