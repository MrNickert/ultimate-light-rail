-- Visual adapters only. Reuse the same native meshes as the existing ULR builders.
local M={}
local height=require "mrnickert_ultimate_metro::/ulr_rail_visual_height.lua"
local I={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}
local function model(children,minimum,maximum,raiseVisual)
 local result={boundingInfo={bbMin=minimum,bbMax=maximum},
  collider={type="BOX",params={halfExtents={0,0,0}},transf=I},
  lods={{node={name="RootNode",transf=I,children=children},visibleFrom=0,visibleTo=2000}},
  metadata={},version=2}
 if raiseVisual==false then return result end
 return height.raise(result)
end
function M.empty() return model({},{0,0,0},{0,0,0}) end
function M.straight(length)
 local children={}
 -- Repeat original 0.5 m strips without stretching their authored UVs.
 for i=0,length*2-1 do
  children[#children+1]={name="ulr_embedded_rail",mesh="mrnickert_ultimate_metro::/tram_ribbon.msh",
   materials={"::/infrastructure/street/tram/mat/new_medium_tram_track.mtl"},
   transf={1,0,0,0,0,1,0,0,0,0,1,0,-length/2+i/2,0,0.026,1}}
 end
 return model(children,{-length/2,-0.940379,0.026},{length/2,0.940379,0.026})
end
function M.pole(inner)
 -- Railway outer pole origin is the wire/track centre, not the mast foot.
 -- The native tram mesh has its foot at (0,0), arm towards +Y. Move the foot
 -- to the 3m shoulder and turn the arm towards the wire at X=0, rigidly.
 -- Inner parallel-strip poles use a different anchor; retain that adapter.
 local mesh=inner and "lod_0_pole_double_crossbar.msh" or "lod_0_pole_crossbar.msh"
 local transform=inner and {0,-1,0,0,1,0,0,0,0,0,1,0,0,0,0,1}
  or {0,1,0,0, -1,0,0,0, 0,0,1,0, 3,0,0,1}
 return model({{name="ulr_tram_catenary",mesh="::/assets/streets/msh/"..mesh,
  materials={"::/assets/streets/mat/tram_pole.mtl"},
  transf=transform}},
  inner and {-0.2,-0.2,0} or {-0.134,-0.15,0},
  inner and {6.13368,0.2,8.5} or {3.15,0.15,8.5},false)
end
return M
