local mod,profile=...
local api=mod.exports
local options=mod.options
local function get(k,d)
 if not options or not options.get then return d end
 local v=options:get(k)
 if v==nil then return d end
 return v
end
local presets=api.types.PINNED
local modes={{"AUTO","AUTO"},{"CYCLE","CYCLE"},{"OFF","OFF"}}
for _,id in ipairs(presets)do
 if api.types.byId[id] then modes[#modes+1]={api.types.get(id).label,id} end
end
local rows={
 {key="johto_weather",label="WEATHER",type="choice",choices=modes,default="AUTO"},
 {key="johto_clock",label="WORLD CLOCK",type="choice",default="cycle",choices={
 {"30 MIN DAY","cycle:30"},{"60 MIN DAY","cycle"},{"90 MIN DAY","cycle:90"},{"120 MIN DAY","cycle:120"},{"180 MIN DAY","cycle:180"},{"REAL TIME","system"}}},
 {key="johto_storm",label="STORM MOTION",type="toggle",default=true},
 {key="johto_flash",label="LIGHTNING",type="choice",choices={{"OFF","off"},{"SOFT","soft"},{"FULL","full"}},default="soft"},
 {key="johto_pace",label="STORM PACE",type="choice",choices={{"SLOW","slow"},{"NORMAL","normal"},{"FAST","fast"}},default="normal"},
 {key="johto_stars",label="STARS",type="toggle",default=true},
 {key="johto_moon",label="MOON",type="toggle",default=true}
}
for _,row in ipairs(profile.rows)do rows[#rows+1]=row end
local show=assert(load(assert(mod:read('compat/gen4/Show.lua'))))(mod,rows,get)
if options and options.define then options:define(rows) end
local sky=api.newSky
local rates={cycle=60,system="real",["cycle:30"]=30,["cycle:90"]=90,["cycle:120"]=120,["cycle:180"]=180}
local active,mode,elapsed
local wet={amount=0,time=0}
api.surface=wet
api.newSky=function(settings)
 local s=sky(settings)
 active=s
 local sample=s.update
 s.moonData=assert(load(assert(mod:read("lib/QuestMoon.lua"))))({}).imageData
 function s.update(dt,x,z,hour,pace)
  local rate=rates[get("johto_clock","cycle")] or 60
  if s.pace()~=rate then s.setPace(rate) end
  sample(dt,x,z,hour,pace)
  show.sky(s,dt)
  if not get("johto_moon",true) then s.bodies.moon.alpha=0 end
  s.hideStars=not get("johto_stars",true)
  if (wet.flash or 0)>0 then
   for i=1,3 do s.add[i]=s.add[i]+wet.flash end
  end
 end
 return s
end
local function resolve(native,dt)
 local v=get("johto_weather","AUTO")
 if v~=mode then elapsed=0;mode=v end
 if v=="CYCLE" then
  elapsed=elapsed+math.max(0,dt)
  return presets[1+math.floor(elapsed/(({slow=180,fast=45,test=5})[get('johto_speed')] or 90))%#presets]
 end
 if v=="OFF" then return "CLEAR" end
 return api.types.byId[v] and v or api.nativeWeather(native)
end
function api.resolve(native,dt)
 return show.resolve(resolve(native,dt),dt,get('johto_weather','AUTO'),native)
end
local update=api.update
local cap={}
local emitCurrent,scale
local function scaled(x,y,z,size,rain,kind)
 emitCurrent(x,y,z,size*scale,rain,kind)
end
local volume=api.volume
function api.volume(emit)
 if not scale or scale==1 then return volume(emit) end
 emitCurrent=emit
 volume(scaled)
 emitCurrent=nil
end
local function reset()
 wet.amount,wet.time,wet.flash=0,0,0
end
for _,e in ipairs({"map.entered","map.exited","session.ending"})do
 if mod:supports("events",e) then mod.events:on(e,reset) end
end
function api.update(dt,id,budget,w,h,wind)
 local intensity=get('johto_intensity','normal')
 local gain=profile.amount()*(intensity=='soft' and .65 or intensity=='heavy' and 1.24 or intensity=='auto' and (id=='STORM' and 1.12 or .9) or 1)
 scale=math.max(1,gain)
 cap.rain=math.min(600,(budget and budget.rain or 600)*math.min(1,gain))
 cap.snow=math.min(640,(budget and budget.snow or 640)*math.min(1,gain))
 if not get("johto_storm",true) then wind=4 end
 cap.grain=math.floor(((id=="ASHFALL" or id=="SANDSTORM") and 256 or (api.types.get(id).ch.debris or 0)>0 and 96 or 0)*math.min(1,gain))
 local value=update(dt,id,cap,w,h,show.wind(id,wind))
 local rain=math.min(1,api.types.get(id).ch.rain or 0)
 dt=math.min(.1,math.max(0,dt))
 wet.time=(wet.time+dt)%3600
 wet.rain=rain
 wet.mirror=profile.mirrors()
 if not profile.puddles() or mode=="OFF" or (api.types.get(id).ch.snow or 0)>0 then wet.amount=0
 elseif rain>0 then wet.amount=math.min(1,wet.amount+dt*rain*.36)
 else wet.amount=math.max(0,wet.amount-dt*.065) end
 wet.flash=0
 local storm=id=="STORM" or id=="THUNDERSNOW"
 local flash=get("johto_flash","soft")
 if storm and flash~="off" then
  local interval=({fast=7,slow=26})[get("johto_pace","normal")] or 15
  local t=(wet.time+3)%interval
  if t<.32 then wet.flash=(1-t/.32)*(flash=="full" and .21 or .075) end
 end
 show.step(wet,dt,id,flash)
 return value
end
-- Same deterministic spray for both eyes, independent of framerate.
local seeds={}
for i=0,23 do seeds[i+1]={(i+.5)/24-.5,(i*17%23)/23,(i*11%19)/19} end
function api.fallMist(time,span,level)
 if level>0 then return seeds,time%240,math.max(.45,math.min(1.45,span/78)),level end
end
return api
