# HeartGold and SoulSilver renderer guide

This experimental API 3 target is for compatible G1R renderers. The host draws the field, sky and weather. Installing a mod in an emulator alone cannot add a 3D renderer.

## Build and install

Use the [unified LWS package](../README.md#install-and-use) for all seven games. The old HGSS packaging command now builds that same ZIP. Register only the root manifest. Keep the shared mod ID and migrate earlier HGSS settings before removing a legacy provider. The renderer supplies game data, projection, audio playback and menu navigation.

## Host integration

Read the exports for `the_world_weather_quest_lite_private` from the current session. Interface 1 exposes `types`, `nativeWeather`, `reset`, `update`, `counts`, `volume`, `newSky`, `newCaveDust`, `newWinter` and `newSnowMesh`. The host decides whether a map is outdoors. Use native weather IDs 1 through 6 for light rain, heavy rain, thunderstorm, light snow, light snow and blizzard. Other IDs map to clear. Thunder Blizzard is a manual preset.

```lua
-- Allocate once per session.
local sky = lws.newSky()
local air = lws.newCaveDust()
local budget = {rain=600, snow=640}

-- Run once per simulation step. Positions use 16 world units per tile.
local id = outside and (override or lws.resolve(code, dt)) or "CLEAR"
local cover = lws.update(dt, id, budget, 256, 192)
sky.update(dt, worldX, worldZ, sampleHour)
air.update(dt, inCave and mapId or nil, worldX, eyeHeight, worldZ, lite)
lws.volume(emitParticle) -- x, y, depth, size, isRain, grainKind
air.volume(emitDust)     -- world x, y, z, radius, opacity
```

Use `resolve` once per outdoor simulation step to apply the selector and advance storm transitions. The sixth particle field distinguishes sand (2), leaves (3) and ash (4 or 5). Read `lws.surface` for wetness, reflections and flash strength. Use `lws.show` for sky events, moon phase, lightning and ambience. The host supplies region, encounter and camera context and draws the corresponding effects. Respect the native sky flag when drawing celestial bodies. Register the transient actions from `lws.weatherRows(game, setOption)` in the weather menu. Write the game’s options table before saving changes.

Cache the resulting mesh for both eyes. For the weather volume, map x around a cylinder with angle x/256 × 2π, radius 12 + (1 − depth) × 83 and height (1 − y/192) × 82. Use depth testing with depth writes off. The host owns streak tilt, fog, lightning, terrain sampling, occlusion and camera transforms. Pass a sixth argument to `update` to supply your own wind. Omit it for the built-in gusts. The weather step is capped at 50 ms.

Call `reset()` on map or session changes if your host lacks those events. Also clear host meshes and the cave field at those boundaries. Stop emitting dust in menus, battles, ordinary rooms and outdoors. A cave requires an explicit host classification. Matrix membership alone cannot distinguish a cave from a building.

## One clock for both eyes

The default day takes 60 minutes. Bind the World Clock menu to `sky.label()` and `sky.cycle(-1)` or `sky.cycle(1)`. Direct selections use `sky.setPace(30)`, 60, 90, 120, 180 or `"real"`. Changing accelerated speeds preserves the displayed hour. Real Time follows local time. Leaving it resumes from the displayed hour. Pass unscaled frame time to weather and sky once per frame.

Create one sky per live session with `lws.newSky({load=loadClock, save=saveClock, localHour=readLocalHour})`. These callbacks are optional. The host stores a table with `pace` and `elapsed` (seconds on a fixed 3600-second dial). Load returns that table or nil. Save returns false and an error on failure. LWS requests saves on selection, every minute of accelerated play and on supported session end. Call `sky.save()` before teardown on other hosts. Without storage callbacks the settings last for the session. Supply a decimal local hour in [0,24) if the sandbox lacks local date access.

A host already managing its own clock can use `sky.restore(elapsed)`, then `sky.sample(0,hour)` and the optional fifth argument to `sky.update(dt,x,z,hour,paceMultiplier)` with 60 divided by day minutes. Use only one pace controller. Only the day advances at that multiplier.

Use `sky.seconds` (seconds since midnight) or `sky.hour` for Vivid Worlds and any installed Modern Spawns or National Dex provider. Keep system timestamps and the calendar unchanged. Only expose Timed Spawns (Off, Prefer, Strict) through Modern Spawns' native settings when loaded. Camera and sprite options belong to the host. LWS neither installs nor enables optional providers.

An explicit decimal sample hour holds the clock at that instant. Use `sky.hour`, `sky.phase` and `sky.night` for lights, shadows, star visibility and the terrain. Apply `sky.mul` and `sky.add` once. `sky.palette` supplies horizon and zenith, `sky.bodies` supplies sun and moon, and `sky.stars` supplies fixed directions. The cloud deck uses `sky.mesh.v`, `sky.mesh.i`, `sky.eye`, `sky.pos`, `sky.motion`, `sky.fog` and `sky.cut`. The host uploads the shared 512 × 512 field and handles stereo projection.

The API is experimental. Desktop source tests exercise independent sessions and the shared sky clock. Physical headset, controller and frame-rate qualification are pending.


## Raised snow and tracks

Read the [winter contract](WINTER.md) for session and movement events. Allocate `winter = lws.newWinter()` and `mesh = lws.newSnowMesh(love.graphics)` once. The sample callback takes integer x,z and returns the safe ground height in model units. Add any renderer-specific support height exactly once. Return nil for missing terrain, water, steep slopes, ambiguous layers and unclassified obstacles.

An optional second return value scales snow height from 0.1 to 1. Omit it for full depth. Use thinner cover on paths and among grass blades. Only include ground beneath a blocked tree when the host identifies the tree and confirms a single support layer. This affects rendering only. Keep the native collision and grass encounter rules.

```lua
-- Clear the optional external depth override before updating.
frame.depth = nil
frame.snow = lws.types.byId[id].ch.snow or 0
frame.weather = id
frame.depth = winter.update(dt, frame)
mesh.prepare(frame, player, sample, winter)
-- For each verified walk/run step, pass integer tile coordinates and
-- mesh.heightAt(x,z) as the support to winter.step(event).
```

The 11 × 11 sliding window checks at most 12 new cells per tick. Supply a stable `frame.revision` and increment it on terrain edits. Set `frame.matrix` only for maps sharing a verified coordinate system. Passing a zero shift on a connected map preserves the trail. The one-tile margin absorbs short reversals. Both drifts and up to 24 pairs of impressions use one indexed mesh and the same depth input.

Inside each eye pass, keep the terrain depth buffer bound with lequal testing. Bind the host shader, send the current depth and camera center and call `mesh.draw()` before restoring the old camera. `VertexPosition.xyz` is absolute model space with a tile centered at (16x+8, y, 16z+8). In the vertex shader add `SnowLift.x * depth` to Y and subtract the active scene center once. Use `SnowLift.y` for brightness before applying the shared tint and fog. Avoid subtracting the walk offset again. Release with `mesh.release()` and `winter.reset()` at teardown.

Adjacent cells share edge and corner heights. To conceal the edge of the moving window, taper both lift and opacity using horizontal distance from the shared camera center before the eye offset. Reach zero before four tiles and use the same falloff for the prints. Fade the last strip of low snow into the original terrain using world coordinates so the pattern stays fixed during head turns.

This mesh covers ground. Elevated props, wildlife perches and ice movement require separate host integration.

## Tree coverage

Call `api.treeSnow(rgba,width,height,depth)` only for a tree sprite, using the original RGBA8 bytes and a snow depth from 0 to 1. Cache the resulting pixels by pose and depth band for both eyes. At zero depth restore the original image. Keep the original object, collision, Cut and harvest handling. The helper preserves alpha and leaves brown bark alone.

For custom 3D trees, use the same winter depth for every instance and distance model. Derive the receiving weight from the original crown height before wind animation. Exclude bark by material or a trunk mask. A distant tree card can use leaf UVs on its top edge, so do not exclude that edge by texture row alone. Apply snow before scene lighting and fog. The host supplies the meshes, materials and rendering.
