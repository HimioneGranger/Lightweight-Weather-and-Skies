# Gen 3 rain surfaces

The optional adapter needs a compatible Gen 3 view. A renderer that already draws these effects should keep one owner. Registering a second pass will double the splashes.

After mods load, obtain the weather mod's exports and create one surface module per view. Skip this integration if the export is absent.

```lua
local make = weather.exports.gen3 and weather.exports.gen3.newRainSurface
local surface = make and make {
  collision = collision, permissions = permissions,
  options = rendererOptions, weatherCache = dataset.cache()
}
-- Once per frame after scene preparation
if surface then surface.prepare(view, dt, player, blocked) end
-- For each eye with terrain depth bound, before overlays
if surface then calls = calls + surface.draw(view, vp, eyeX, eyeY, eyeZ) end
-- On view teardown
if surface then surface.release(view) end
```

Use seconds for dt, native cell coordinates for player.x and player.z, a row-major view-projection matrix and world coordinates for each eye. Pass blocked during battles, mixed reality or blackout transitions. The adapter skips indoor and Dive views. The view provides outdoor, diveColor, scene and optional billboards for sprite mirrors. The host must expose the FRLG scene projection, map ownership and collision interfaces used in [RainSurface.lua](../compat/gen3/RainSurface.lua). No collision or save data is changed.

The shader falls back to procedural rings when the host cache lacks the native splash sheet. The water_reflections option controls sprite mirrors independently of water impacts. The host handles its water material, scenery reflections and the optional questWaterStrike lightning callback.

For a window, call `weather.exports.lib.require('QuestStormFront').windowCoverage(mapId,x,z)` at the exterior anchor in Gen 3 cells. A nil result means the front has no origin for that map. Respect the host clock, local weather overrides and weather-off setting. Keep the precipitation outside.
