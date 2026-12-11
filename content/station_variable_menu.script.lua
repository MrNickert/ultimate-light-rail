-- Native parameter visibility only. No UI recipes or world-state mutation.
local function tracks(p)local n=tonumber((p or {}).ulrTrackCount)or 2;return n%1==0 and n>=1 and n<=6 and n or 2 end
local function active(p)return tonumber((p or {}).placement)~=1 end
function data()
 return {
  checkLayoutFn=function(_,p)return active(p)and 'Enabled'or 'Hidden'end,
  checkFixedFn=function(_,p)return active(p)and tracks(p)<=3 and 'Disabled'or 'Hidden'end,
  checkFourFn=function(_,p)return active(p)and tracks(p)==4 and 'Enabled'or 'Hidden'end,
  checkSixFn=function(_,p)return active(p)and tracks(p)>=5 and 'Enabled'or 'Hidden'end,
  checkIslandFn=function(_,p)return active(p)and tracks(p)>1 and 'Enabled'or 'Hidden'end,
 }
end
