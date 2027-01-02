-- One LWS registration. Keep all session state local to the active game.
local mod=...
assert(mod.manifest.api==3 and mod.supports,"LWS requires G1R API 3")
local api=mod.exports
local function chunk(path)
 return assert(load(assert(mod:read(path),path),"@"..mod.id.."/"..path))
end
local shared=chunk("compat/WeatherProfile.lua")(mod)
api.weatherProfile=shared
api.generation=mod.generation
api.interface=1
if mod.generation==4 then
 chunk("compat/gen4/main.lua")(mod)
 return chunk("compat/gen4/Surface.lua")(mod,shared)
end
return chunk("bootstrap/Regional.lua")(mod)
