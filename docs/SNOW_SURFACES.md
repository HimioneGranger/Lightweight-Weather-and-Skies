# Gen 3 snow surfaces

Use one snow renderer per active scene. Unmodified hosts retain the frost pass. A host with its own snow surfaces can use the [winter simulation](WINTER.md) independently.

## Integration

```lua
-- In mods.loaded after the Gen 3 adapter has initialized
local renderer = mod.exports.gen3.newWinterRenderer(host)
local options = {mode=2, revision=1}
renderer.preload(view) -- optional, on the graphics thread

-- Once per simulation frame after movement
options.transition = blocked
local ground, objects = renderer.prepare(view, dt, options)
-- For an optional ice controller, use ground.depth as frame.depth.

-- Once per eye with the depth buffer bound
renderer.draw(view, env)

-- On teardown
renderer.release(view)
```

The combined renderer calls `host.nativePlayer()` if supplied. Otherwise call `renderer.step(view,event)` for each real footfall. Use the same fields as the shared winter step. If you supply `host.birdEvents=true`, call `renderer.bird(view,event)` once on each actual landing and departure. Use source, action, token, x, y, z, covered and outward dx,dz from the shared contract. Ground takeoff requires cellX and cellZ. For signs provide the actual seat returned with the captured receiver. Provide logicalX and logicalZ where world height lookup needs logical coordinates. A queued event still needs visible snow at the contact. This adapter never changes encounter or capture rules.

Hosts integrating single passes can use `gen3.newSnowSurface(host)` and `gen3.newSnowObjects(host)` separately. The combined path tracks verified soft arrivals, applies a shared translation, rechecks tile ownership, and invalidates stale records on warps. The scene must provide a generation, root key, resident queue and matching source and destination records to preserve tracks at a connection.

Use root-map cell coordinates x,z and seconds for dt. The player callback returns a table with x and z. Supply the native collision module with _mapId, _mapDef, _grid, inBounds, behaviorOn and isWaterOn, and permissions with isWalkable and isLedge. Optional host.isExposed(x,z) rejects covered cells. Pass blocked during battles, transitions, indoor and mixed-reality modes. The ground module reads weather channels and observes ordinary native movement. Biking, swimming and jumping leave no shoe marks. Snow is visual and does not change collision.

The scene provides rootId, project or nativeToWorld, logicalHeightAt or heightAt and visible entries. The object pass expects compatible Gen 3 mesh records. While building a scene, call `renderer.capture(model,kind,datum,texture)` before flattening semantic tags and append each non-nil result to the scene record's snowProbeReceivers list. This internal field retains its original name for compatible hosts. The renderer supplies typed building meshes and forestRecord for Hoenn, or frVoxelTrees for Kanto trees. Root building meshes use modelOffset, firstIndex and indexCount. Camera-facing cards are excluded. Increment revision when replacing scene data or receiver meshes. Keep borrowed meshes and textures live until invalidation. Include receiver changes in renderer cache keys.

Mode 1 gives a thin coating and mode 2 gives raised caps. Mode 0 hides objects. Skip creating the object adapter for ground-only integrations. Set view.snowBrightness in [0,1] or allow the sky to supply the light. Supply row-major env.vp, camX, camZ and optional nativeFog and fogColor. Read the returned preparation state's error before accepting a scene.

## Walking and mesh reuse

The object pass can retain up to two completed snow meshes for recently visited areas. The inactive vertex and index payload is limited to 4 MiB total, excluding driver overhead and references to host assets. An unverified map change, new scene, generation or revision clears the cache. Increment the revision for in-place changes to receivers, textures or heights. Disposal releases all pending and retained meshes.

The object pass keeps one scan of static tree instances from the last completed rebuild, with at most 8,000 accepted triangles. This is additional Lua memory outside the 4 MiB inactive mesh allowance. Reuse requires the same mesh, position, texture and clipping result. Tops, occlusion against adjacent objects, seam closure and uploaded indices are built for the current window. Partial scans are discarded. In CleanScene the map keys, offsets, resident records and projection functions must still match. Hosts without residency information must supply heights or affected trees and uploads will be rebuilt. Bump the revision when height data changes in place.

Straight walks start preparing a six-unit advance after 1.65 units of uninterrupted movement. After a continuous run of six units, subsequent advances can start 0.85 units beyond the current center. The new mesh takes over only once it is nearer. On a return walk, a late rebuild can still use the regular three-unit crossing until the next crossing at six units. A jump or an off-axis position bypasses that alignment. The shader and footprints always follow the live position.

The usual per-frame preparation target is 0.6 ms. Walking away from the active center toward a pending replacement on a return leg allows 1.05 ms beyond three units. Sustained forward travel can use 1.55 ms. Both can rise to 2.2 ms as lag increases. These are cooperative time slices. Individual operations, especially uploads, can run longer. The visibility cutoff is still eight units.

## Snow depth on roofs and fences

With mode 2, small drifts start at different depths across a roof. Each connected fence cap gets a raised center that follows its footprint. Side faces anchor the snow at the original surface. Mode 1 keeps a thin coating. Switching modes or increasing the depth uses the existing mesh. An instanced forest renderer must provide its own crown shader when it sets `view.instancedCrownSnow`.

After exposure checks, the builder can split long edges to add up to 2,200 top triangles per window. Exposed edges also get side faces. If a texture batch exceeds the remaining allowance or the subdivision depth limit, that batch keeps its original triangles. The object pass still draws once per texture per eye. No changes to the source meshes or terrain heights are required.

## Snow falling from roofs

Use mode 2 and pass elapsed seconds to `renderer.prepare`. At 38% accumulation or more, a nearby exposed eave with enough snow can drop a few clumps and powder. The first attempt comes after 5–15 seconds. A successful spill resets the timer to 9–26 seconds. A private random sequence leaves encounters alone. Snow depth stays unchanged.

The optional `wilds_of_hoenn` integration reads its exported `skyFlyers.taken` perch registry. A bird sitting down on a canopy tile over a roof or taking off from that tile triggers a smaller spill. The weather mod never spawns birds or adds perches. The host controls their locations and visibility. A short hop can queue one follow-up until the previous burst clears. Switching maps, clearing perches or disabling raised snow clears that queue.

The snow window keeps up to 384 projected faces and 128 candidate edges alongside the cached mesh. A face overflow disables shedding in that window. Each view reuses one dynamic mesh of 72 vertices and 96 triangles, allocated at first use and updated once per simulation step while falling. Both eyes use that mesh. Each eye adds one draw during a spill and zero when idle. Spills never rebuild the roof.

## Scope

The ground uses a moving 9 by 9 grid with up to 24 pairs of impressions. Object snow has a 24,000 candidate-vertex budget. It fades near the boundary and builds replacements incrementally. Distant scenery can remain bare. Neither layer changes geometry used by gameplay. Full scene coverage depends on receiver metadata and host support. Exact-candidate performance, wildlife events and ice travel still require validation in each game.
