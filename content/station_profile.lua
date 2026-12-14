-- Creator inputs resolve to the standard Core options, never to arbitrary
-- lanes, junctions or independently editable platform coordinates.
local M={}
local function check(ok,message)
 if not ok then error("Ultimate Light Rail layout: "..message,3) end
end
local function integer(value,max)
 return type(value)=="number" and value>=1 and value<=max and value%1==0
end
function M.maxConnections(tracks)
 check(integer(tracks,6),"tracks must be an integer from 1 to 6")
 return tracks<=3 and 1 or (tracks==4 and 2 or 3)
end
function M.options(layout,length,operation)
 check(type(layout)=="table","layout must be a table")
 for key in pairs(layout) do
  check(key=="tracks" or key=="platforms" or key=="connections","unknown field "..tostring(key))
 end
 local n=layout.tracks
 local max=M.maxConnections(n)
 local connections=layout.connections
 if connections==nil then connections=1 end
 check(integer(connections,max),"connections must be an integer from 1 to "..max)
 local style=layout.platforms
 check(style==nil or style=="standard" or style=="island","platforms must be standard or island")
 check(n>1 or style~="island","island platforms require at least two tracks")
 check(type(length)=="number" and length>=40 and length<=120 and length%20==0,
  "platformLength must be 40, 60, 80, 100 or 120 metres")
 check(operation=="terminus" or operation=="through" or operation=="throughTurnback","unsupported operation")
 return {tracks=n,connections=connections,island=style=="island",length=length,
  terminus=operation=="terminus",turnback=operation=="throughTurnback",
  oneWay=n==1 and operation=="through",platformSide=-1}
end
return M
