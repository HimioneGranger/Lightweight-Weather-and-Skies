-- Gen 3 world rules: the outdoor test, the storm-front map graph, and
-- nature ambience. DESIGN.md §4.3 Gen3World. Loaded from Gen3Compat's
-- mods.loaded@50 listener, so TWS's own cached modules (via hostLib) are
-- available.

local mod, loadModule, hostLib, shared = ...

local Gen3World = {}

local OUTDOOR_MAP_TYPES = (shared.maps and shared.maps.OUTDOOR_MAP_TYPES)
  or { [1] = true, [2] = true, [3] = true, [6] = true } -- fallback if Gen3Maps failed to load

local function tryRequire(path)
  local ok, m = pcall(require, path)
  if ok then return m end
  return nil
end

local FieldMoves = tryRequire("src.core.game3.field_moves")
local Game3 = tryRequire("src.core.Game")
local Connections = tryRequire("src.core.game3.connections")
local Game3Map = tryRequire("src.core.game3.map")

local function isOutdoorMapType(mapType)
  if FieldMoves and type(FieldMoves.isOutdoors) == "function" then
    local ok, out = pcall(FieldMoves.isOutdoors, mapType)
    if ok then return out end
  end
  return OUTDOOR_MAP_TYPES[tonumber(mapType) or 0] == true
end

local function mapDefFor(mapId)
  local maps = Game3 and Game3.data and Game3.data.maps
  return maps and mapId and maps[mapId]
end

-- ------- 1. Outdoor rule: AND our reliable mapType check onto TWS's -----
--
-- Scene.lua's outdoorOf() reads def.environment first (a Gen 2 field:
-- ROUTE/TOWN strings) and falls through to Map.isOutdoor/def.outdoor/
-- def.tileset=="OVERWORLD" -- none of which is FRLG's schema, and the
-- fallthrough marks most FRLG interiors "outdoor" (T1 §7.4). We AND our
-- own mapType-based answer onto whatever TWS's own test already produced,
-- rather than replacing it outright: a false positive from TWS's heuristic
-- is corrected (mapType says indoors), but if the mapType read itself
-- fails we do not downgrade a TWS "outdoor" answer to false -- an
-- unreadable mapType is more likely our own probe failing than the map
-- actually being indoors, and understating "outdoor" costs a session its
-- weather where overstating it draws rain through a roof.
local Scene = hostLib.require("Scene")
if Scene and type(Scene.sample) == "function" then
  local origSample = Scene.sample
  Scene.sample = function(...)
    local now = origSample(...)
    if now and now.mapId then
      local def = mapDefFor(now.mapId)
      if def then
        local outdoorByType = isOutdoorMapType(def.mapType)
        now.outdoor = (now.outdoor and outdoorByType) and true or false
        now.indoors = not now.outdoor
      end
    end
    return now
  end
else
  mod.log:warn("gen3: Scene.sample not found; FRLG outdoor rule not installed")
end

-- Connected weather in renderer pixels.
local function gen1Spelling(id)
  if type(id) ~= "string" then return id end
  return (id:gsub("^FR_", ""):gsub("_", ""))
end

local function connectionsOf(def)
  if Connections and type(Connections.each) == "function" then
    local ok, list = pcall(Connections.each, def)
    if ok and type(list) == "table" then return list end
  end
  -- Fallback: read def.connections directly in the same shape ENG's own
  -- Connections.each documents (array of {dir|direction, map|mapId, offset}).
  local out, conns = {}, def and def.connections
  if type(conns) == "table" then
    for _, c in ipairs(conns) do
      local dir = c.dir or c.direction
      local m = c.map or c.mapId
      if dir and m then out[#out + 1] = { dir = dir, map = m, offset = tonumber(c.offset) or 0 } end
    end
  end
  return out
end

-- Game3's native layout and manifest both count 16 px cells. The
-- generic Gen1 front's 32 px block convention does not apply here.
local function size(def)
  local L = def and def.midLayout
  local w, h = tonumber(L and L.width or def.width), tonumber(L and L.height or def.height)
  if w and h and w > 0 and h > 0 then return w, h end
end

local directions = { up="north", down="south", left="west", right="east" }
local Route = {}
Route.__index = Route
local cached
local function routeFor(raw)
  local def = mapDefFor(raw)
  if not def then return end
  if cached and cached.def == def and cached.connections == def.connections then
    return cached
  end
  local id = gen1Spelling(raw)
  local w, h = size(def)
  if not w then return end
  local r = setmetatable({id=id, def=def, connections=def.connections, links={}, neighbors={}}, Route)
  for _,c in ipairs(connectionsOf(def)) do
    local dir, dst = directions[c.dir] or c.dir, mapDefFor(c.map)
    if dst then
      local dw, dh = size(dst)
      local x, z, off = nil, nil, tonumber(c.offset) or 0
      if dw then
        if dir == "north" then x,z = off,-dh
        elseif dir == "south" then x,z = off,h
        elseif dir == "west" then x,z = -dw,off
        elseif dir == "east" then x,z = w,off end
      end
      if x then
        -- Index by destination, including multiple exits on the same edge.
        local link = {map={id=c.map:gsub("^FR_", "")}, raw=c.map, ox=x*16, oy=z*16}
        r.links[gen1Spelling(c.map)] = link
        r.neighbors[#r.neighbors+1] = link
      end
    end
  end
  cached = r
  return r
end

-- Only needed for an older save made away from its original storm.
-- Follow metadata back to the saved root without loading any layouts.
function Route:restoreOrigin(root)
  if self.id == root then return {x=0,z=0} end
  local queue = {{node=self,x=0,z=0}}
  local seen = {[self.id]=true}
  local i = 1
  while queue[i] and i <= 512 do
    local v = queue[i]
    i = i + 1
    for _,link in ipairs(v.node.neighbors) do
      local id = gen1Spelling(link.raw)
      if not seen[id] then
        local x,z = v.x+link.ox, v.z+link.oy
        if id == root then return {x=-x,z=-z} end
        seen[id] = true
        local node = routeFor(link.raw)
        if node then queue[#queue+1] = {node=node,x=x,z=z} end
      end
    end
  end
end

-- The Gen3 overworld facade doesn't supply the Gen1 neighbor list.
-- Use the same local offsets for the repeating cloud texture as the front.
function Gen3World.cloudNeighbors(map)
  if not map or not map.id then return end
  local r = routeFor(map.gen3Id or map.id)
  return r and r.neighbors
end

local QuestStormFront = hostLib.require("QuestStormFront")
if QuestStormFront then
  QuestStormFront.contextProvider = function()
    local scene = hostLib.require("Scene")
    local s = scene and scene.now
    if not (s and s.mapId) then return end
    local ok, route = pcall(routeFor, s.mapId)
    if not ok or not route then return end
    return {
      route=route, mapId=route.id, climateMapId=s.mapId,
      x=s.playerX or s.camX or 0, z=s.playerZ or s.camY or 0,
      outdoor=s.outdoor, indoors=s.indoors, visible=s.visible,
    }
  end
else
  mod.log:warn("gen3: QuestStormFront not found; storm fronts stay unmanaged on Gen 3")
end


-- ------- 3. Nature ambience: beds on, local cries off ------------------
--
-- QuestNature's cry pool reads Gen 1/2-shaped species data and finds
-- nothing useful on game3 (R4 (b) [I/H]); v1 keeps it off unconditionally,
-- runtime-only (never a save write). The play gate is #N.pool==0
-- (QuestNature.lua:97).
local QuestNature = hostLib.require("QuestNature")
if QuestNature then
  QuestNature.pool = {}
else
  mod.log:warn("gen3: QuestNature not found; local cries not clearable (should already be empty)")
end

-- Mirror the NATURE AMBIENCE row into Game.save.options.qNatureAudio /
-- qNatureCalls -- the only keys QuestNature itself reads (QuestNature.lua
-- :46,85-97) -- but only if that table exists on game3 (open probe,
-- DESIGN.md §7.1 P0 (10)). If it does not, nature plays at its default
-- level, which DESIGN.md accepts.
local function mirrorNatureOption()
  local on = shared.options and shared.options.natureOn and shared.options.natureOn()
  if on == nil then on = true end
  local ok = pcall(function()
    local g = Game3 or tryRequire("src.core.Game")
    local opts = g and g.save and g.save.options
    if type(opts) ~= "table" then return end
    opts.qNatureAudio = on and "on" or "off"
    -- qNatureCalls stays whatever the player set for individual cry
    -- playback; v1 forces the pool empty regardless (see above), so this
    -- key currently has no effect on Gen 3, but is left untouched rather
    -- than overwritten, in case a later game3 pool (§5.1) reads it.
  end)
  return ok
end
shared.mirrorNatureOption = mirrorNatureOption
mirrorNatureOption()

return Gen3World
