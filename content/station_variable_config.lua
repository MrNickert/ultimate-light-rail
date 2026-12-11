-- UI/save adapter only; public Station API v1/v2 specifications stay unchanged.
local M={}
local function choice(v,max,default)
 local n=tonumber(v)
 return n and n%1==0 and n>=1 and n<=max and n or default
end
function M.read(params,spec)
 local p=params or {}
 if spec.placement=='underground'then return nil end
 local n=choice(p.ulrTrackCount,6,2)
 local connections=n<=3 and 1 or(n==4 and choice(p.ulrConnectionsFour,2,1)or choice(p.ulrConnectionsSix,3,1))
 local island=n>1 and choice(p.ulrIsland,2,1)==2
 if n==2 and connections==1 and not island then return nil end
 return {tracks=n,connections=connections,island=island,length=spec.platformLength,
  terminus=spec.stationType=='terminus',turnback=spec.turnback or false,
  oneWay=n==1 and spec.stationType=='through'and not spec.turnback,platformSide=-1}
end
return M
