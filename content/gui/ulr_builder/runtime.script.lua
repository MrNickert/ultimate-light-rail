-- Native builder lifecycle, following Parallelism's MIT event sequence (see license).
-- No own selector/input tool. Only ULR's native TRACK action can start a job.
local P=require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"
local M={EVENT="ulrNativeRailBuilder"}
local current={active=false};local jobs={};local busy=false;local busyFrames=0;local seen={};local cache
local subscribed=false
local function trace(s)if log and log.message then log.message("[ULR RAIL] "..s)end end
local function notify(s)
 trace(s)
 pcall(function()api.cmd.sendCommand(api.cmd.makeScriptingSendEventCmd("","Notifications","add",{
  type="mrnickert_ultimate_metro::/gui/ulr_builder/notification.script",
  params={title=_("ULR_NATIVE_NAME"),description=s},autoDismissDuration=20000}))end)
end
local function subscribe(state)
 if subscribed then return end
 for _,name in ipairs({"builder.proposalCreate","builder.proposalApply",M.EVENT})do state:subscribeToEvent(name)end
 subscribed=true
end
local function reject(message)
 return{errorMessages={[message]=true},skipRender=false}
end
local function check(param)
 if busy or #jobs>0 then return reject(_("ULR_NATIVE_WAIT"))end
 if current.previewConflict then return reject(_("ULR_NATIVE_PREVIEW_CONFLICT"))end
 local ok,answer=pcall(function()
  local good=M.nativeGood(param[2]);if not good then return nil end
  if not P.hasDrawnGeometry(param[1] and param[1].proposal)then return nil end
  local s=P.snapshot(param[1].proposal);local key=P.signature(s);local now=os.clock()
  if cache and cache.key==key and now-cache.at<.2 and P.refsValid(cache.plan)then return cache.answer end
  local plan=P.plan(s);trace("checking complete native drag before placement")
  local valid,why=P.validate(plan,true)
  local result=not valid and reject(_("ULR_NATIVE_INVALID")..(why~=""and(": "..why)or""))or nil
  cache={key=key,at=now,answer=result,plan=plan}
  return result
 end)
 if not ok then trace("validation refused: "..tostring(answer));return reject(_("ULR_NATIVE_INVALID")..": "..tostring(answer))end
 return answer
end
function M.nativeGood(data)return P.verdict(data)end
local function process()
 if busy then
  busyFrames=busyFrames+1
  if busyFrames>300 then busy=false;cache=nil;notify(_("ULR_NATIVE_SECOND_FAILED"))end
  return
 end
 local job=jobs[1];if not job then return end
 if not P.applied(job.source)then
  job.frames=job.frames+1
  if job.frames>300 then table.remove(jobs,1);notify(_("ULR_NATIVE_CANCELLED"))end
  return
 end
 table.remove(jobs,1);busy=true;busyFrames=0
 local ok,why=pcall(function()
  -- Re-plan against the actual post-build world, re-check snap targets/collisions.
  local plan=P.plan(job.source);local valid,message,proposal=P.validate(plan,false)
  if not valid then error(message~=""and message or _("ULR_NATIVE_INVALID"))end
  -- The only command issued is for the SECOND rail. Primary placement is native.
  api.cmd.sendCommand(api.cmd.makeWorldBuildProposalCmd(proposal,P.context(),false,true,true),function(res,success)
   busy=false;cache=nil
   if success then trace("second rail built; fixed spacing=6m")
   else notify(_("ULR_NATIVE_SECOND_FAILED"))end
  end)
 end)
 if not ok then busy=false;cache=nil;notify(_("ULR_NATIVE_SECOND_FAILED").." "..tostring(why))end
end
function data()
 return {
  update=function(_,state)subscribe(state)end,
  handleEvent=function(_,state)subscribe(state)end,
  guiUpdate=function()local ok,why=pcall(process);if not ok then jobs={};busy=false;notify(_("ULR_NATIVE_SECOND_FAILED").." "..tostring(why))end end,
  guiHandleEvent=function(_,_,_,_,id,name,param)
   if name==M.EVENT then
    current={active=param.active==true,previewConflict=param.previewConflict==true}
    cache=nil;return
   end
   if id~="trackBuilder"or not current.active then return end
   if name=="builder.proposalCreate"then return check(param)end
   if name=="builder.proposalApply"and not busy then
    local ok,why=pcall(function()
     local s=P.snapshot(param[1].proposal);local key=P.signature(s)
     if seen[key]and os.clock()-seen[key]<1 then return end
     seen[key]=os.clock()
     local count=0;for _ in pairs(seen)do count=count+1 end;if count>64 then seen={[key]=os.clock()}end
     if #jobs>=8 then notify(_("ULR_NATIVE_WAIT"));return end
     jobs[#jobs+1]={source=s,frames=0};cache=nil
     trace("native primary accepted; waiting for insertion before second rail")
    end)
    if not ok then notify(_("ULR_NATIVE_SECOND_FAILED").." "..tostring(why))end
   end
  end,
 }
end
