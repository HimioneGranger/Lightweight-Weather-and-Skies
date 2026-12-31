-- HGSS host-facing API 3. No global hooks or game memory access.
local mod=...
assert(mod.manifest.api==3 and mod.supports,"LWS HGSS requires API 3")
local api=mod.exports
api.generation,api.interface=mod.generation,1
local function read(name,...)
  local text=assert(mod:read(name),"Missing LWS source "..name)
  return assert(load(text,"@LWS/"..name))(...)
end
local opts={questLitePrivate=true,hgss=true}
local types=read("lib/Types.lua",opts)
local pool=read("lib/Particles.lua",opts)
local dust=read("lib/CaveDust.lua")
local last,time=nil,0
api.types=types
api.counts=pool.counts
api.volume=pool.volume
api.newCaveDust=dust.new
api.newWinter=read("lib/Winter.lua")
api.treeSnow=read("compat/gen4/TreeSnow.lua")
api.newSnowMesh=read("compat/gen4/SnowMesh.lua")
local events,hooks={},{}
api.capabilities={events=events,hooks=hooks}
api.events={}
local function reset()
  last,time=nil,0
  pool.reset()
end
api.reset=reset
for _,name in ipairs({"map.entered","map.exited","session.ending","game.ready","world.stepped"}) do
  events[name]=not not mod:supports("events",name)
  if events[name] then
    api.events[name]=0
    mod.events:on(name,function()
      api.events[name]=api.events[name]+1
      if name~="world.stepped" and name~="game.ready" then reset() end
    end)
  end
end
for _,name in ipairs({"input.step","render.hud","render.output"}) do
  hooks[name]=not not mod:supports("hooks",name)
end
local native={"RAIN_LIGHT","RAIN_HEAVY","STORM","SNOW_LIGHT","SNOW_LIGHT","BLIZZARD"}
function api.nativeWeather(id) return native[id] or "CLEAR" end

local limits={}
local function cap(n,max) return math.floor(math.max(0,math.min(tonumber(n) or 0,max))) end
local function tick(dt) return math.min(.05,math.max(0,dt or 0)) end
function api.update(dt,id,budget,width,height,wind)
  local def=assert(types.byId[id],"Unknown weather "..tostring(id))
  if id~=last then reset();last=id end
  dt=tick(dt)
  time=time+dt
  local storm=id=="STORM" or id=="BLIZZARD" or id=="THUNDERSNOW"
  if wind==nil and storm then
    local p=.5+.5*math.sin(time*2.16+.64*math.sin(time*.93))
    wind=21+3.2*(1+8.8*p*p)+6*math.sin(time*3.42)
  end
  budget=budget or {}
  limits.rain,limits.snow=cap(budget.rain,600),cap(budget.snow,640)
  limits.splash,limits.grain=0,0
  pool.setRect(width or 256,height or 192,1)
  pool.update(dt,def.ch,limits,wind or 4,0,0,false,false)
  return math.min(1,(def.ch.rain or 0)+.6*(def.ch.snow or 0))
end

function api.newSky()
  local cfg={time={source="cycle",cycleMinutes=24,grade=true,gradeStrength=1,indoors=0}}
  local deps={Config={get=function()return cfg end},Interop={dayNight=function()end}}
  local V={mod=mod,require=function(name)return deps[name] end}
  local clock=read("lib/TimeOfDay.lua",V)
  clock.elapsed=720
  deps.TimeOfDay=clock
  local sim=read("lib/CelestialSim.lua",V)
  deps.CloudLight=read("compat/CloudLightSource.lua",V)
  deps.CloudSpace=read("compat/CloudSpace.lua",V)
  deps.DayNight={time=function()return ((clock.hour-6)*50)%1200 end}
  local s={stars=read("compat/gen4/Catalog.lua"),eye={0,20,0},pos={},fog={0,0,0,0},
           palette={horizon={},zenith={}},mul={},add={}}
  deps.Sky={haze=function()return s.palette.horizon end}
  deps.Mat4={translate=function(x,y,z)
    s.pos[1],s.pos[2],s.pos[3]=x,y,z
    return s.pos
  end}
  deps.Voxel3D={
    newMesh=function(v,i)return {v=v,i=i} end,
    glass=function()end,seams=function()end,
    skyDeck=function(on,d,start,haze,cut,motion)
      if on then s.fog[1],s.fog[2],s.cut,s.motion=d,start,cut,motion end
    end,
    draw=function(mesh)s.mesh=mesh end
  }
  local deck=read("compat/CloudsSource.lua",V)
  deck.hoist=true
  deck.image=function()return true end
  deck.setWeatherProvider(function()
    local ch=types.get(last or "CLEAR").ch
    return ch.rain,ch.snow,ch.dim,ch.gust,ch.ash,last
  end)
  -- Sunlit horizon and a cooler zenith. The host applies terrain grade once.
  local function color(c,r,g,b,night,cloud,sunset)
    local day=1-night
    c[1]=(.055*night+day*(r+.19*sunset))*(1-.24*cloud)
    c[2]=(.085*night+day*(g-.16*sunset))*(1-.26*cloud)
    c[3]=(.17*night+day*(b-.28*sunset))*(1-.28*cloud)
  end
  function s.update(dt,x,z,hour)
    dt=math.max(0,dt or 0)
    if hour~=nil then clock.elapsed=(hour%24)*60 end
    clock.update(hour~=nil and 0 or dt)
    s.hour,s.phase=clock.hour,clock.tod
    local r,g,b,u,v,w=clock.grade(false)
    s.night=clock.nightWeight or 0
    s.mul[1],s.mul[2],s.mul[3]=r,g,b
    s.add[1],s.add[2],s.add[3]=u,v,w
    s.bodies=sim.sample(s.hour)
    deck.update(dt)
    local strength=deck.weatherVisuals().intensity
    local sunset=math.max(0,1-math.abs(math.abs(s.hour-12)-6)/2)
    color(s.palette.horizon,.77,.87,.98,s.night,strength,sunset)
    color(s.palette.zenith,.28,.56,.91,s.night,strength,.45*sunset)
    s.eye[1],s.eye[3]=x,z
    assert(deck.draw(s.eye),"Unable to prepare cloud deck")
  end
  return s
end
return api
