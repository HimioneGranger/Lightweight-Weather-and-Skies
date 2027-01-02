local mod=...
local compile=loadstring or load
local function read(path)
  return assert(compile(assert(mod:read(path)), "@"..path))(mod)
end
mod.exports.weatherProfile=read("compat/WeatherProfile.lua")
return read("bootstrap/Regional.lua")
