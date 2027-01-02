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
local clocks=setmetatable({},{__mode="k"})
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
      if name=="session.ending" then
        for save,sky in pairs(clocks) do sky.save();clocks[save]=nil end
      end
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
  limits.splash,limits.grain=0,cap(budget.grain,256)
  pool.setRect(width or 256,height or 192,1)
  pool.update(dt,def.ch,limits,wind or 4,0,0,false,false)
  return math.min(1,(def.ch.rain or 0)+.6*(def.ch.snow or 0))
end

function api.newSky(options)
  options=options or {}
  local cfg={time={source="cycle",cycleMinutes=60,grade=true,gradeStrength=1,indoors=0}}
  local deps={Config={get=function()return cfg end},Interop={dayNight=function()end}}
  local V={mod=mod,require=function(name)return deps[name] end}
  local clock=read("lib/TimeOfDay.lua",V)
  clock.elapsed=1800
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
  -- One fixed 3600-second dial, independent of the selected day length.
  local rates={30,60,90,120,180,"real"}
  local index,age=2,0
  local function find(value)
    for i,v in ipairs(rates) do if value==v then return i end end
  end
  local function valid(n) return type(n)=="number" and n>=0 and n<math.huge end
  local function localHour()
    if options.localHour then return options.localHour() end
    if os and os.date then
      local t=os.date("*t")
      return t.hour+t.min/60+t.sec/3600
    end
  end
  function s.restore(value)
    if not valid(value) or value>=3600 then return false end
    clock.elapsed=value
    return true
  end
  function s.sample(dt,hour,pace)
    if hour==nil and rates[index]=="real" then
      hour=localHour()
      -- Hold the last reading during a temporary loss of the host clock.
      if not valid(hour) or hour>=24 then hour=clock.elapsed/150 end
    end
    if hour~=nil then
      clock.elapsed=(hour%24)*150
    else
      local speed=pace or 60/rates[index]
      assert(valid(speed) and speed>0,"Invalid day speed")
      clock.elapsed=(clock.elapsed+math.max(0,dt or 0)*speed)%3600
    end
    clock.update(0)
    s.elapsed=clock.elapsed
    s.seconds=math.floor(clock.elapsed*24+1e-8)%86400
    s.hour,s.phase=clock.hour,clock.tod
    local r,g,b,u,v,w=clock.grade(false)
    s.night=clock.nightWeight or 0
    s.mul[1],s.mul[2],s.mul[3]=r,g,b
    s.add[1],s.add[2],s.add[3]=u,v,w
    s.bodies=sim.sample(s.hour)
  end
  function s.pace() return rates[index] end
  function s.label() return rates[index]=="real" and "Real Time" or rates[index].." min day" end
  function s.save()
    if not options.save then return true end
    local ok,why=options.save({pace=rates[index],elapsed=clock.elapsed})
    if ok~=false then age=0 end
    return ok~=false,why
  end
  function s.setPace(value)
    local i=find(value)
    if not i then return false,"Invalid day length" end
    local hour
    if value=="real" then
      hour=localHour()
      if not valid(hour) or hour>=24 then return false,"Local hour unavailable" end
    end
    index=i
    s.sample(0,hour)
    return s.save()
  end
  function s.cycle(direction)
    if direction~=nil and direction~=1 and direction~=-1 then return false,"Invalid direction" end
    return s.setPace(rates[(index-1+(direction or 1))%#rates+1])
  end
  local saved=options.load and options.load()
  if type(saved)=="table" and find(saved.pace) and s.restore(saved.elapsed) then
    index=find(saved.pace)
  end
  if rates[index]=="real" then
    local h=localHour()
    if not valid(h) or h>=24 then index=2;h=nil end
    s.sample(0,h)
  else s.sample(0) end
  function s.update(dt,x,z,hour,pace)
    dt=math.max(0,dt or 0)
    s.sample(dt,hour,pace)
    if options.save and hour==nil and rates[index]~="real" then
      age=age+dt
      if age>=60 then age=0;s.save() end
    end
    deck.update(dt)
    local strength=deck.weatherVisuals().intensity
    local sunset=math.max(0,1-math.abs(math.abs(s.hour-12)-6)/2)
    color(s.palette.horizon,.77,.87,.98,s.night,strength,sunset)
    color(s.palette.zenith,.28,.56,.91,s.night,strength,.45*sunset)
    s.eye[1],s.eye[3]=x,z
    assert(deck.draw(s.eye),"Unable to prepare cloud deck")
  end
  if options.save then clocks[options.save]=s end
  return s
end
return api
