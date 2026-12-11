-- Temporary, selectable isolation of the selection crash. Not a release profile.
local M={stage="native"}
local emit=function(s)if log and log.message then log.message("[ULR SELECT] "..s)end end
local scope;local count=0;local nodes={}
local function value(v)
 local t=type(v)
 if t=="nil"or t=="number"or t=="boolean"or t=="string"then return tostring(v)end
 return "<"..t..">"
end
local function fields(t,keys)
 local parts={}
 for _,k in ipairs(keys)do
  local ok,v=pcall(function()return t[k]end)
  parts[#parts+1]=k.."="..(ok and value(v)or"<unreadable>")
 end
 return table.concat(parts,",")
end
function M.begin(def,params)
 count=count+1;scope=count<=2 and def.resName or nil
 if not scope then return end
 emit("stage="..M.stage.."; render="..count.."; "..fields(def,{"resName","action","templateIndex","disabled"}))
 local keys={};for k in pairs(params or{})do keys[#keys+1]=k end;table.sort(keys)
 emit("parameters: "..fields(params,keys))
end
function M.cancel()scope=nil;nodes={}end
function M.action(label,result)
 if not scope then return end
 local a=result and result.constructionActionParams
 if not a then emit(label..": missing constructionActionParams");return end
 local keys={};for k in pairs(a)do keys[#keys+1]=k end;table.sort(keys)
 emit(label.." action: "..fields(a,keys))
 for _,key in ipairs({"trackEdgeBuilder","streetEdgeBuilder","constructionBuilder"})do
  local b=a[key]
  if b then emit(label.." "..key..": "..fields(b,{"resName","height","slope","level","enableSnapping","undergroundMode","builderAudioRes","onClearFn"}))end
 end
end
function M.install(builtin)
 for _,key in ipairs({"ConstructionAction","HudIconManagerConfig","LayerConfig","ProposalViewer"})do
  local kind=key;local original=builtin[kind]
  if original then builtin[kind]=function(p,...)
   if scope then emit("construct "..kind.."; params="..type(p))end
   local n=original(p,...)
   if scope then if n~=nil then nodes[n]=kind end;emit("returned "..kind.."; node="..value(n))end
   return n
  end end
 end
 local descriptor=builtin.ActionDescriptor
 builtin.ActionDescriptor=function(p,...)
  if not scope then return descriptor(p,...)end
  emit("descriptor: "..fields(p,{"tool","children"}))
  for i,n in pairs(p.children or{})do emit("child["..tostring(i).."]="..(nodes[n]or"unknown").."; node="..value(n))end
  local n=descriptor(p,...)
  emit("descriptor returned; node="..value(n).."; awaiting native tree processing")
  M.cancel()
  return n
 end
 emit("loaded stage="..M.stage.."; diagnostic stages never place a second rail (except full)")
end
return M
