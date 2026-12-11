-- Scoped native builder integration. Preview/lifecycle mechanisms adapted from
-- Parallelism, copyright (c) 2026 Imsvale, MIT (content/licenses/parallelism.txt).
local P=require "mrnickert_ultimate_metro::/gui/ulr_builder/planner.lua"
local probe=require "mrnickert_ultimate_metro::/gui/ulr_builder/selection_probe.lua"
local M={};local installed=false
local TRAM="mrnickert_ultimate_metro::/lightrail_fenced.street_template"
local EVENT="ulrNativeRailBuilder"
local function copy(t)local r={};for k,v in pairs(t)do r[k]=v end;return r end
function M.install()
 if installed then return true end
 local util=ug_require "::/gui/construction/construction_react_util.tl"
 local builtin=ug_require "::/gui/main/builtin.lua"
 local trackDefinitions,streetDefinitions,action=util.getTrackDefinitions,util.getStreetDefinitions,util.getActionParams
 if not(trackDefinitions and streetDefinitions and action)then return false end
 installed=true
 probe.install(builtin)
 local definitions={};local preview={version=0};local refs={};local inject=false
 local traced={}
 local function trace(key,message)
  if not traced[key]then traced[key]=true;if log and log.message then log.message("[ULR RAIL] "..message)end end
 end
 local active=false;local conflict=false;local lastEvent
 local function send()
  local key=tostring(active)..":"..tostring(conflict)
  if lastEvent~=key then
   api.gui.fireGuiScriptEvent(EVENT,EVENT,{active=active,previewConflict=conflict});lastEvent=key
  end
 end
 local function redraw()
  for _,ref in ipairs(refs)do
   if ref and not ref:hasExpired()then
    local wrap=ref:get()
    if wrap and wrap:getIdentity()then
     local a=wrap:getApi();local p=a.getParamByKey("ulrRailRedraw")
     if p then if p.value~=preview.version then a.changeParam(p.index,preview.version)end;return end
    end
   end
  end
 end
 local function clear()
  if preview.plan or preview.problem then preview={version=preview.version+1};redraw()end
 end
 local function foreignOff(params)
  local p=copy(params)
  -- Only this ULR action: ask known parallel-builder wrappers for ONE rail.
  -- Their ordinary tracks/roads and stored settings are never modified.
  p.parallelTracksEnabled=1;p.parallelTracksNumber=1;p.parallelismCount=1
  return p
 end
 local decorate
 local changingNetwork=false
 local function native(which)
  local name=which==1 and P.RAIL or TRAM
  if definitions[name]then return definitions[name]end
  local source=which==1 and trackDefinitions()or streetDefinitions()
  for _,d in ipairs(source)do if d.resName==name then definitions[name]=d;return d end end
 end
 local function parameters(def,which,source)
  local p={}
  for _,v in ipairs((source or def).params or{})do
   local k=v.key or""
   if not(k:find("^ulrRail")or k:find("^parallelTracks")or k:find("^parallelism"))then p[#p+1]=v end
  end
  local enum=api.type.enum
  p[#p+1]={key="ulrRailNetwork",group="ulrRail",name=_("ULR_NATIVE_NETWORK"),values={_("ULR_NATIVE_LIGHT_RAIL"),_("ULR_NATIVE_TRAM")},
   defaultIndex=def.resName==TRAM and 2 or 1,uiType=enum.ScriptParamType.Button,location=enum.ScriptParamLocation.Toolbar,yearFrom=0,yearTo=0,
   resetOnDefinitionChange=true,resetOnMenuClose=true,resetOnCategoryChange=true,
   onChangeFn=function(value,paramsApi)
    if changingNetwork then return end
    local base=native(value);if not base then return end
    -- Keep the selected catalogue entry, but replace its native parameter set.
    changingNetwork=true
    local ok,why=pcall(function()
     def.params=parameters(def,value,base)
     local category=paramsApi.getCategory()
     paramsApi.setActiveDefinition(def,category,"light_rail")
     local info=paramsApi.getParamByKey("ulrRailNetwork")
     if info and info.value~=value then paramsApi.changeParam(info.index,value)end
     paramsApi.updateVisibility()
    end)
    changingNetwork=false
    if not ok then error(why,0)end
   end}
  p[#p+1]={key="ulrRailTracks",group="ulrRail",name=_("ULR_NATIVE_TRACKS"),values={_("ULR_NATIVE_DOUBLE"),_("ULR_NATIVE_SINGLE")},
   defaultIndex=1,uiType=enum.ScriptParamType.Button,location=enum.ScriptParamLocation.Toolbar,yearFrom=0,yearTo=0,
   resetOnDefinitionChange=true,resetOnMenuClose=true,resetOnCategoryChange=true,
   checkEnabledFn=function(values)return(values.ulrRailNetwork or which)==1 and"Enabled"or"Hidden"end}
  p[#p+1]={key="ulrRailRedraw",group="ulrRail",name="",values={""},numbers={0},defaultIndex=1,uiType=enum.ScriptParamType.Button,
   yearFrom=0,yearTo=0,resetOnCategoryChange=true,resetOnMenuClose=true,
   location=enum.ScriptParamLocation.Toolbar,checkEnabledFn=function()return"Hidden"end}
  return p
 end
 decorate=function(list,which)
  local out={}
  for _,d in ipairs(list)do
   if d.resName==(which==1 and P.RAIL or TRAM)then
    definitions[d.resName]=d
    local own=copy(d);own.params=parameters(own,which);out[#out+1]=own
   else out[#out+1]=d end
  end
  return out
 end
 util.getTrackDefinitions=function(...)if probe.stage=="native"then return trackDefinitions(...)end;return decorate(trackDefinitions(...),1)end
 util.getStreetDefinitions=function(...)if probe.stage=="native"then return streetDefinitions(...)end;return decorate(streetDefinitions(...),2)end
 util.getActionParams=function(def,params,...)
  local ours=def and(def.resName==P.RAIL or def.resName==TRAM)
  if not ours then probe.cancel();active=false;inject=false;conflict=false;if probe.stage=="full"then send()end;clear();return action(def,params,...)end
  probe.begin(def,params)
  if probe.stage=="native"then
   -- Identical definition and parameter references, no ULR runtime or preview.
   local result=action(def,params,...)
   probe.action("native",result)
   return result
  end
  local which=tonumber(params.ulrRailNetwork)or(def.resName==TRAM and 2 or 1)
  -- The selected native definition already contains its action/parameter refs.
  -- Do not rebuild a native catalogue or replace the definition on every render.
  local effective=def
  if def.resName~=(which==1 and P.RAIL or TRAM)then
   local base=native(which);if not base then return action(def,params,...)end
   effective=copy(base);effective.params=def.params
  end
  trace("action:"..which,"delegating native builder, network="..which)
  local result=action(effective,foreignOff(params),...)
  probe.action("before ULR callbacks",result)
  trace("action-return:"..which,"native builder returned, network="..which)
  if probe.stage=="action"then return result end
  active=which==1 and(params.ulrRailTracks or 1)==1 and params.mode~=2
  if not active then inject=false;conflict=false;if probe.stage=="full"then send()end;clear();return result end
  if probe.stage=="full"then send()end;inject=true
  local sublistRef=select(6,...);local mainRef=select(3,...);refs={sublistRef,mainRef}
  local a=result and result.constructionActionParams
  if not(a and a.getProposalStringsFn and a.trackEdgeBuilder)then active=false;if probe.stage=="full"then send()end;return result end
  local old=a.getProposalStringsFn
  a.getProposalStringsFn=function(proposal,data)
   local strings=old(proposal,data)or{}
   local ok,why=pcall(function()
    if not P.verdict(data)then clear();return end
    local streetProposal=proposal and proposal.proposal
    if not P.hasDrawnGeometry(streetProposal)then clear();return end
    trace("preview-input","live native rail geometry received")
    local s=P.snapshot(streetProposal);local key=P.signature(s);local now=os.clock()
    if preview.key~=key then
     local plan=P.plan(s)
     trace("preview-validation","validating combined rail preview")
     local valid,message,p=P.validate(plan,true)
     trace("preview-validated","engine preview validation returned")
     preview={version=preview.version+1,key=key,plan=plan,proposal=p,problem=not valid and message or nil,checked=now}
     redraw()
    elseif not preview.checked or now-preview.checked>.25 then
     if not P.refsValid(preview.plan)then clear();return end
     local valid,message=P.validate(preview.plan,true)
     preview.problem=not valid and message or nil;preview.checked=now
    end
    strings[#strings+1]=preview.problem and(_("ULR_NATIVE_INVALID")..": "..preview.problem)or _("ULR_NATIVE_PREVIEW")
   end)
   if not ok then clear();preview.problem=tostring(why);strings[#strings+1]=_("ULR_NATIVE_INVALID")..": "..tostring(why)end
   if conflict then strings[#strings+1]=_("ULR_NATIVE_PREVIEW_CONFLICT")end
   return strings
  end
  -- Leave the native userdata callback alone. The next empty proposal clears
  -- the preview, and leaving the selected item clears it as well.
  probe.action("after ULR callbacks",result)
  return result
 end
 -- Each earlier stage leaves the actual descriptor path untouched by ULR's
 -- preview adapter. The probe only logs and forwards builtins directly.
 if probe.stage~="full"then return true end
 local viewers=setmetatable({},{__mode="k"});local viewer=builtin.ProposalViewer;local descriptor=builtin.ActionDescriptor
 local inDescriptor=false;local descriptorHasViewer=false
 builtin.ProposalViewer=function(...)
  -- Guard the engine's one-Viewer constraint, including wrappers installed earlier.
  if active and inDescriptor and descriptorHasViewer then conflict=true;send();return nil end
  local n=viewer(...);if n~=nil then viewers[n]=true end
  if inDescriptor then descriptorHasViewer=true end
  return n
 end
 builtin.ActionDescriptor=function(p,...)
  local relevant=active and inject and p and p.children and type(p.tool)=="string"and p.tool:find("construction-menu-",1,true)==1
  if not relevant then return descriptor(p,...)end
  inject=false
  local has=false;for _,n in ipairs(p.children)do if viewers[n]then has=true end end
  conflict=has;send()
  if not has and preview.plan and P.refsValid(preview.plan)then
   trace("viewer","attaching supplemental native ProposalViewer")
   local shown=preview.key;local generation=preview.version
   p.children[#p.children+1]=builtin.ProposalViewer{
    simpleProposal=preview.proposal,entityForRefundableContext=api.engine.util.getPlayer(),
    proposalId="ulr-native-double:"..generation,
    onCreateProposalData=function(data)
     if preview.key==shown then local valid,message=P.verdict(data);preview.problem=not valid and message or nil end
    end}
   has=true
  end
  inDescriptor=true;descriptorHasViewer=has
  trace("descriptor","rendering native builder action descriptor")
  local packed=table.pack(pcall(descriptor,p,...));inDescriptor=false;descriptorHasViewer=false
  trace("descriptor-return","native builder action descriptor returned")
  if not packed[1]then error(packed[2],0)end
  return table.unpack(packed,2,packed.n)
 end
 return true
end
return M
