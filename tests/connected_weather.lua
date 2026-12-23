local root = ... or "."
local function load(name) return assert(loadfile(root.."/"..name..".lua")) end
local maps = {
  HOME={connections={{dir="east",map="UPPER",offset=-4},{dir="east",map="LOWER",offset=7}}},
  LOWER={connections={{dir="west",map="HOME",offset=-7}}},
  UPPER={connections={{dir="west",map="HOME",offset=4}}}
}
for _,m in pairs(maps) do m.width=20; m.height=16; m.mapType=3 end
package.loaded["src.core.Game"]={data={maps=maps}}
love={timer={getTime=os.clock}}
local scene, saves = {}, {}
local mod={find=function() end, log={warn=function() end},
  save={set=function(_,k,v) saves[k]=v end,get=function(_,k) return saves[k] end}}
local modules={Scene={now=scene,sample=function() return scene end},QuestNature={},
  QuestStorm={preferences=function() return {motion="moving"} end}}
local host={mod=mod,require=function(k) return assert(modules[k],k) end}
local front=load("lib/QuestStormFront")(host)
modules.QuestStormFront=front
local world=load("compat/gen3/Gen3World")(mod,nil,host,{})
local space=load("compat/CloudSpace")().new()
local function step(dt) front.update(dt,{id="STORM",level=1},{}) end
local function visit(id,x,z)
  scene.mapId=id; scene.visible="world"; scene.outdoor=true; scene.indoors=false
  scene.playerX=x; scene.playerZ=z
  step(0)
  local map={id=id}
  space:observe(map,world.cloudNeighbors(map))
end
front.reset()
front.seed=17
visit("HOME",316,128)
for i=1,360 do step(.25) end
local field=front.cloudField()
local x,z=field[1],field[2]
assert(field[4]==1)
assert(front.windowCoverage('FR_HOME',19.75,8)==front.sample(316,128))
assert(front.windowCoverage('UNKNOWN',0,0)==nil)
for _,exit in ipairs(maps.HOME.connections) do
  scene.mapId=nil
  step(0)
  local dz=16*exit.offset
  visit(exit.map,-4,128-dz)
  assert(space.x==320 and space.z==dz)
  local function check()
    local f=front.cloudField()
    assert(front.localMap and f[4]==1 and f[1]==x-320 and f[2]==z-dz)
  end
  check()
  front.store(); front.restore(); step(0); check()
  visit("HOME",316,128)
  assert(space.x==0 and space.z==0)
end
print("Connected storm and cloud offsets passed")

local previous=function() end
local renderer={questWaterStrike=previous}
modules.Voxel3D=renderer
modules.DayNight={}
modules.Sky={}
modules.QuestStormBolt={drawWorld=function(r) return r==renderer end}
local storm=load("lib/QuestStorm")(host)
storm.attach(host,{})
local id,flash=renderer.questWaterStrike(false)
assert(id==nil and flash==0 and renderer.questWaterStrike(true))
storm.detach()
assert(renderer.questWaterStrike==previous)
storm.attach(host,{})
local replacement=function() end
renderer.questWaterStrike=replacement
storm.detach()
assert(renderer.questWaterStrike==replacement)
print("Water lightning hook ownership passed")
