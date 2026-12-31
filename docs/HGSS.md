# HeartGold and SoulSilver renderer guide

This experimental API 3 target is for compatible G1R renderers. The host draws the field, sky and weather. Installing a mod in an emulator alone cannot add a 3D renderer.

## Build and install

Run `python tools/package_hgss.py --output-dir dist` from the repository. Install **only** the resulting `LWS-HGSS-1.5.0-rc.2.zip` in an API 3 host with HGSS support. Disable the previous copy first. The Gen 1–3 build has the same mod ID and uses API 2. Never load both into the same session. The mod contains no game, save, host renderer or ROM. Supply your own game through the host.

## Host integration

Read the exports for `the_world_weather_quest_lite_private` from the current session. Interface 1 exposes `types`, `nativeWeather`, `reset`, `update`, `counts`, `volume`, `newSky` and `newCaveDust`. The host decides whether a map is outdoors. Use native weather IDs 1 through 6 for light rain, heavy rain, thunderstorm, light snow, light snow and blizzard. Other IDs map to clear. Thunder Blizzard is a manual preset.

```lua
-- Allocate once per session.
local sky = lws.newSky()
local air = lws.newCaveDust()
local budget = {rain=600, snow=640}

-- Run once per simulation step. Positions use 16 world units per tile.
local id = outside and (override or lws.nativeWeather(code)) or "CLEAR"
local cover = lws.update(dt, id, budget, 256, 192)
sky.update(dt, worldX, worldZ, sampleHour)
air.update(dt, inCave and mapId or nil, worldX, eyeHeight, worldZ, lite)
lws.volume(emitParticle) -- x, y, depth, size, isRain
air.volume(emitDust)     -- world x, y, z, radius, opacity
```

Cache the resulting mesh for both eyes. For the weather volume, map x around a cylinder with angle x/256 × 2π, radius 12 + (1 − depth) × 83 and height (1 − y/192) × 82. Use depth testing with depth writes off. The host owns streak tilt, fog, lightning, ground accumulation, occlusion and camera transforms. Pass a sixth argument to `update` to supply your own wind. Omit it for the built-in gusts. The weather step is capped at 50 ms.

Call `reset()` on map or session changes if your host lacks those events. Also clear host meshes and the cave field at those boundaries. Stop emitting dust in menus, battles, ordinary rooms and outdoors. A cave requires an explicit host classification. Matrix membership alone cannot distinguish a cave from a building.

## One clock for both eyes

The default cycle takes 24 minutes. An explicit decimal sample hour holds the clock at that instant. Use `sky.hour`, `sky.phase` and `sky.night` for lights, shadows, star visibility and the terrain. Apply `sky.mul` and `sky.add` once. `sky.palette` supplies horizon and zenith, `sky.bodies` supplies sun and moon, and `sky.stars` supplies fixed directions. The cloud deck uses `sky.mesh.v`, `sky.mesh.i`, `sky.eye`, `sky.pos`, `sky.motion`, `sky.fog` and `sky.cut`. The host uploads the shared 512 × 512 field and handles stereo projection.

The API is experimental. Desktop source tests exercise independent sessions and the shared sky clock. Physical headset, controller and frame-rate qualification are pending.
