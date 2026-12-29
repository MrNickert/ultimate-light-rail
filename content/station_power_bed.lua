-- Station-owned visual transition, local X from the flat platform approach
-- to the raised free track. TF3 supplies the running rails and vehicle paths.
local height=require "mrnickert_ultimate_metro::/ulr_rail_visual_height.lua"
local root="mrnickert_ultimate_metro::/"
return function(half)
 local id={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}
 local bed=.008 -- station_turnback_track's embedded tram paving
 -- Keep the same longitudinal grade and UV direction across all three
 -- closed boxes. Positive Y scale on both shoulders preserves winding.
 local depth,drop=.52,.50
 local suffix=half==1.5 and "_3" or "_8"
 local function section(name,y,width,z,rise)
  local mesh=name=="station_power_left" and name or name..suffix
  return {name=name,mesh=root..mesh..".msh",
   materials={root.."ulr_rail_tram_underlay.mtl"},
   transf={10/6,0,(height.delta-bed)/6,0,0,width/4,rise/4,0,0,0,depth/2.4,0,0,y,z,1}}
 end
 -- Each 1:1.6 shoulder starts 1.5 m outside the outer track. At the high end
 -- its outer edge stays just below ground, concealing the vertical face.
 local children={
  section("station_power_bed",-half,2*half,bed,0),
  section("station_power_left",-half-.8,.8,bed-drop,drop),
  section("station_power_right",half,.8,bed,-drop),
 }
 return {version=2,metadata={},boundingInfo={bbMin={0,-half-.8,bed-drop-depth},bbMax={10,half+.8,height.delta}},
  collider={type="NONE",transf=id},
  lods={{visibleFrom=0,visibleTo=2000,node={name="station_power_ramp",transf=id,children=children}}}}
end
