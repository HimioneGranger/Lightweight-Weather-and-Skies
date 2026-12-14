-- The packaged PCM is the original Vorbis decoder's output. Keep one stopped
-- streaming Source per recording so rotations need only seek and start it.
-- A stream reads bounded buffers. None of the 95-second recordings is static.
local Pool = {}
Pool.__index = Pool

local function retire(src)
  pcall(src.stop, src)
  if src.release then pcall(src.release, src) end
end

function Pool.new(audio)
  local self = setmetatable({idle = {}, names = {}}, Pool)
  local prepared = 0
  for _, family in ipairs({"birds", "insects"}) do
    for index = 1, 4 do
      local name = family .. "-long-" .. index
      local relative = "assets/sounds/nature/" .. name .. ".ogg"
      local path = "quest-runtime/shared/weather-nature-pcm/" .. name .. ".wav"
      local ok, src = pcall(audio.newSource, path, "stream")
      if ok and src then
        self.idle[relative], self.names[src] = src, relative
        prepared = prepared + 1
      end
    end
  end
  return self, prepared
end

function Pool:acquire(relative, kind, fallback)
  local src = self.idle[relative]
  if not src then return fallback(relative, kind) end
  self.idle[relative] = nil
  return src
end

function Pool:retire(src, broken)
  local name = self.names[src]
  if name and not broken and pcall(src.stop, src) then
    self.idle[name] = src
    return
  end
  self.names[src] = nil
  retire(src)
end

return Pool
