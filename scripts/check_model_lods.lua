-- Evaluate model data, including the generated strip and ramp factories.
-- The launcher supplies a closed inventory of local paths and blob sizes.
local function main()
 local files, models = {}, {}
 for line in io.lines() do
  local path, size = line:match("^([%w_./-]+)%s+(%d+)$")
  assert(path and not path:find("..",1,true), "Invalid inventory entry: "..line)
  files[path] = tonumber(size)
  if path:match("%.mdl$") then models[#models+1] = path end
 end
 assert(#models>0,"No Core models found")
 local function localPath(ref)
  return assert(ref:match("^mrnickert_ultimate_metro::/(.+)$"),"Unexpected resource: "..ref)
 end
 local function evaluate(path, model)
  assert(files[path],"Missing local file: "..path)
  local env={ipairs=ipairs}
  env.require=function(ref)
   local module=localPath(ref)
   assert(module:match("%.lua$"),"Not a local Lua module: "..ref)
   return evaluate(module,false)
  end
  local result=assert(loadfile("content/"..path,"t",env))()
  if model then return env.data() end
  return result
 end
 local external, maximum, largest = 0, 0, ""
 for _,path in ipairs(models) do
  local lods=evaluate(path,true).lods
  assert(lods and #lods>0,"Missing LOD: "..path)
  local total=0
  local function visit(node)
   if node.mesh then
    if node.mesh:match("^::/") then
     external=external+1
    else
     local mesh=localPath(node.mesh)
     local size=files[mesh..".blob"]
     assert(files[mesh] and size and size>0,path..": missing or empty mesh "..mesh)
     total=total+size
    end
   end
   for _,child in ipairs(node.children or {}) do visit(child) end
  end
  visit(lods[#lods].node)
  assert(total<=256*1024,path..": final LOD uses "..total.." bytes, maximum 262144")
  if total>maximum then maximum,largest=total,path end
 end
 print(("PASS: %d final LODs, largest %s (%d bytes), %d native references excluded"):format(#models,largest,maximum,external))
end
local ok,err=xpcall(main,debug.traceback)
if not ok then print(err);os.exit(1) end
