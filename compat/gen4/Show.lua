local mod,rows,get=...
local api=mod.exports
local fx={time=0,phase=0,day=0,area="LOCAL",night=false}
api.show=fx
local function toggle(k,label,default)
 rows[#rows+1]={key=k,type='toggle',default=default,label=label}
end
toggle('johto_regional','REGIONAL WEATHER',true)
toggle('johto_cries','RARE LOCAL CRIES',true)
toggle('johto_lines','CONSTELLATIONS',false)
rows[#rows+1]={key='johto_nature',label='NATURE VOLUME',type='choice',default='normal',
 choices={{'OFF','off'},{'LOW','low'},{'NORMAL','normal'},{'HIGH','high'}}}
local function choice(k,label,d,list)
 rows[#rows+1]={key=k,label=label,type='choice',default=d,choices=list}
end
choice('johto_speed','WEATHER ROTATION SPEED','normal',{{'SLOW','slow'},{'NORMAL','normal'},{'FAST','fast'},{'TEST','test'}})
choice('johto_sfx','WEATHER SFX','medium',{{'OFF','off'},{'LOW','low'},{'MEDIUM','medium'},{'HIGH','high'}})
choice('johto_shape','SNOW SHAPE','flake',{{'FLAKE','flake'},{'BALL','ball'}})
choice('johto_intensity','INTENSITY','normal',{{'SOFT','soft'},{'NORMAL','normal'},{'HEAVY','heavy'},{'AUTO','auto'}})
choice('johto_sky','SKY SOURCE','full',{{'FULL LWS SKY','full'},{'NATIVE SKY','native'}})
toggle('johto_debug','DEBUG HUD',false)
toggle('johto_enabled','WORLD WEATHER',true)
toggle('johto_beds','NATURE AMBIENCE',true)
local always={{'OFF','off'}}
for _,key in ipairs(api.types.PINNED)do always[#always+1]={api.types.get(key).label,key} end
choice('johto_always','ALWAYS','off',always)
local names={
 {'nature_cry','LOCAL CRY TEST'}, {'approaching_storm','APPROACHING STORM'},
 {'front','RESTART STORM'}, {'test','LIGHTNING TEST'}, {'spicy','LIGHTNING SPICY'},
 {'anvil_test','ANVIL CRAWLER'}, {'rolling_test','ROLLING LIGHTNING'}, {'cloud_test','CLOUD LIGHTNING'},
 {'rain_clearing','RAIN CLEARING'}, {'mountain_snow','AURORA + LIGHT SNOW'},
 {'moon_phase','MOON PHASE PREVIEW'}, {'meteor','METEOR SHOWCASE'}, {'meteor_spicy','METEORS SPICY'},
 {'aurora','AURORA SHOWCASE'}, {'aurora_spicy','AURORA SPICY'}}
local phases={'WAXING','FULL','WANING','CRESCENT','NEW'}
local bolts={test=1,anvil_test=2,rolling_test=3,cloud_test=4,spicy=5}
local function status(k)
 if k=='moon_phase' and (fx.native or not get('johto_moon',true)) then return 'MOON OFF' end
 if k=='moon_phase' then return phases[fx.phase] or 'NATURAL' end
 if fx.native and (k:find('meteor') or k:find('aurora') or k=='mountain_snow') then return 'FULL SKY ONLY' end
 if not fx.outside then return 'OUTDOORS ONLY' end
 if k=='nature_cry' then
  if not fx.species then return 'NO LAND CALLS' end
  if not fx.cries or fx.gain==0 then return 'AUDIO OFF' end
  if fx.wet then return 'CALM ONLY' end
 elseif bolts[k] then
  if get('johto_flash')=='off' then return 'FLASH OFF' end
  if not fx.wet then return 'RAIN ONLY' end
 elseif k=='rain_clearing' then
  if not fx.wet then return 'RAIN ONLY' end
 elseif k=='front' or k=='approaching_storm' then
  if k=='front' and not get('johto_storm') then return 'STATIC' end
 elseif not fx.night then return 'NIGHT ONLY' end
 return 'TRIGGER'
end
local function trigger(k,set)
 if k=='moon_phase' and status(k)=='MOON OFF' then return false end
 if status(k)~='TRIGGER' and k~='moon_phase' then return false end
 if k=='moon_phase' then fx.phase=(fx.phase+1)%6
 elseif k=='nature_cry' then fx.cry=5
 elseif k=='front' or k=='approaching_storm' then
  set('johto_storm',true);set('johto_weather','STORM');fx.front=12;fx.clear=nil;fx.event=nil
 elseif k=='rain_clearing' then set('johto_weather','CLEAR');fx.clear=8;fx.front=nil;fx.bolt=nil
 elseif bolts[k] then
  if k=='spicy' and fx.spicy then fx.spicy=nil;fx.bolt=nil;return true end
  fx.bolt=bolts[k];fx.age=0;fx.spicy=k=='spicy' and 120 or nil
 else
  if k=='mountain_snow' then set('johto_weather','PARTLY_SNOW');k='aurora_spicy' end
  fx.event=k;fx.life=k:find('spicy') and 120 or 12;fx.elapsed=0
 end
 return true
end
function api.weatherRows(g,set)
 local r={{id='quest:regional:area',label='WEATHER REGION',value=function()return fx.area end},
 {id='quest:moon:phase',label='LUNAR CYCLE',value=function()return 'DAY '..(fx.day+1)..'/30' end}}
 for _,a in ipairs(names)do
  local k=a[1]
  local id=k=='front' and 'quest:storm:front' or (bolts[k] and 'quest:lightning:' or 'quest:showcase:')..k
  r[#r+1]={id=id,label=a[2],value=function()return status(k)end,step=function()return trigger(k,set)end}
 end
 return r
end
local function reset()
 fx.front,fx.clear,fx.event,fx.bolt,fx.spicy,fx.cry,fx.outside=nil,nil,nil,nil,nil,nil,false
end
for _,event in ipairs({'map.entered','map.exited','session.ending'}) do
 if mod:supports('events',event)then mod.events:on(event,reset)end
end
function fx.resolve(id,dt,mode,native)
 fx.outside=true
 if not get('johto_enabled',true) or mode=='OFF' then reset();return 'CLEAR' end
 local locked=get('johto_always','off')
 if mode=='AUTO' and api.types.byId[locked] then return locked end
 if mode~='STORM' then fx.front=nil end
 if mode~='CLEAR' then fx.clear=nil end

 -- Keep native storms, special maps and explicit choices authoritative.
 if mode=='AUTO' and (native==0 or native==nil) and get('johto_regional',true) and fx.zone then
  local slot=math.floor((fx.hour or 12)/4)
  local roll=(fx.zone*37+fx.day*43+slot*17)%100
  local wet=fx.zone%4
  if roll<7+wet*3 then return 'RAIN_LIGHT'
  elseif roll<22+wet*4 then return 'MOSTLY_CLOUDY'
  elseif roll<45+wet*3 then return 'PARTLY_CLOUDY' end
 end
 if fx.front then
  fx.front=fx.front-dt
  if fx.front>8 then return 'MOSTLY_CLOUDY' elseif fx.front>4 then return 'RAIN_LIGHT' elseif fx.front>0 then return 'RAIN_HEAVY' end
  fx.front=nil
 elseif fx.clear then
  fx.clear=fx.clear-dt
  if fx.clear>5 then return 'RAIN_LIGHT' elseif fx.clear>0 then return 'PARTLY_CLOUDY' end
  fx.clear=nil
 end
 return id
end
function fx.sky(s,dt)
 s.show=fx
 fx.native=get('johto_sky')=='native'
 fx.debug=get('johto_debug')
 if fx.native then
  for i=1,3 do
   local c=i==1 and .51 or i==2 and .75 or .94
   s.palette.horizon[i]=c;s.palette.zenith[i]=c
  end
 end
 if fx.id=='HARSH_SUN' then s.add[1]=s.add[1]+.12;s.add[2]=s.add[2]+.06 end
 if fx.id=='SANDSTORM' or fx.id=='FOG' then
  local sand=fx.id=='SANDSTORM'
  local shade=sand and {.76,.61,.42} or {.65,.71,.76}
  for i=1,3 do
   local value=shade[i]*(1-.65*s.night)
   s.palette.horizon[i]=value
   s.palette.zenith[i]=s.palette.zenith[i]*.18+value*.82
  end
 end
 local h=s.hour
 if fx.hour and fx.hour>23 and h<1 then fx.day=(fx.day+1)%30 end
 fx.hour=h;fx.night=h>=20 or h<4
 fx.lines=not fx.native and get('johto_lines',false) and get('johto_stars',true)
 fx.lunar=({.25,.5,.75,.9,0})[fx.phase] or fx.day/30
end
function fx.wind(id,w)
 if not get('johto_storm') then return 4 end
 if id=='GALE' or id=='STRONG_WINDS' then return 24+10*math.sin(fx.time*1.7) end
 if id=='STORM' or id=='BLIZZARD' or id=='THUNDERSNOW' then return nil end
 return w
end
function fx.step(wet,dt,id,flash)
 fx.time=fx.time+dt;fx.id=id;fx.wet=wet.rain>0 or id=='THUNDERSNOW'
 fx.gain=({off=0,low=.08,normal=.17,high=.29})[get('johto_nature')] or 0
 if not get('johto_beds',true) then fx.gain=0 end
 fx.sfx=({off=0,low=.08,medium=.17,high=.28})[get('johto_sfx','medium')]
 fx.ball=get('johto_shape')=='ball'
 fx.cries=get('johto_cries');fx.regional=get('johto_regional')
 if fx.event then
  fx.elapsed=fx.elapsed+dt
  if fx.elapsed>=fx.life or not fx.night then fx.event=nil end
 end
 if fx.bolt then
  fx.age=fx.age+dt
  if flash=='off' or not fx.wet then fx.bolt,fx.spicy=nil,nil
  elseif fx.spicy then
   fx.spicy=fx.spicy-dt
   if fx.spicy<=0 then fx.spicy,fx.bolt=nil,nil
   elseif fx.age>6 then fx.age=0;fx.bolt=fx.bolt==2 and 1 or 2 end
  elseif fx.age>1 then fx.bolt=nil end
 end
 fx.power=fx.bolt and math.max(0,1-fx.age)*(flash=='soft' and .32 or 1) or 0
 if fx.power>0 then wet.flash=math.max(wet.flash,fx.power*.17) end
end
return fx
