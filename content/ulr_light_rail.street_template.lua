-- Shared factory preserves the accepted native single-track definition.
local build=require "mrnickert_ultimate_metro::/ulr_rail_profile.lua"
function data() return build(false) end
