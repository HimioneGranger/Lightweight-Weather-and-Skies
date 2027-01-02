-- Exercise the real option schema, time module, input hook and both bridges.
local root=arg[1] or "."
local function check(game,rtc)
 local rse=game~="firered" and game~="leafgreen"
 local session={version=game}
 local native={hours=5,minutes=30,seconds=0,days=9}
 local imports={
  ["src.core.game3.profile"]=package.loaded["src.core.game3.profile"] or {family=function(s)assert(s.version==game);return "rse" end},
  ["src.core.game3.runtime"]={getSession=function()return session end},
  ["src.core.game3.rtc"]={calcLocalTime=function(s)assert(s==session);return native end},
  ["src.core.game3.scripting.natives"]={ALLOW={["special:57600"]=function(ctx)
    ctx.specialVars={[32772]=3,[32773]=5,[32774]=30,[32775]=0}
  end}}
 }
 local env=setmetatable({require=function(k)return assert(imports[k],k)end,
  os={date=function()return {hour=5,min=30,sec=0}end,clock=function()return 1 end}}, {__index=_G})
 local function load(path,...)
  local f=assert(loadfile(root.."/"..path));setfenv(f,env);return f(...)
 end
 local function noop()end
 local events,steps,stored,shared={},{},{},{}
 local row,value,reader
 local mod={id="lws",generation=3,game=game,events={},options={},hooks={},exports={},
   content={render_pipelines={}},save={},log={info=noop,warn=function(_,msg)error(msg)end}}
 function mod.events:on(k,fn)events[k]=events[k] or {};table.insert(events[k],fn)end
 local function fire(k,data)for _,fn in ipairs(events[k] or {})do fn(data)end end
 function mod.hooks:wrap(k,fn,p)steps[p]=fn end
 function mod.save:get(k)return stored[k]end
 function mod.save:set(k,v)stored[k]=v end
 function mod.options:define(schema)
  for _,v in ipairs(schema)do
   if v.key=="gen3_daytime" then row=v end
   if v.key=="gen3_weather" then
    assert(#v.choices==20)
    assert(v.choices[rse and 16 or 18][2]=="SANDSTORM")
    assert(v.choices[rse and 19 or 16][2]=="BLIZZARD")
   end
  end
 end
 function mod.options:get(k)if k=="gen3_daytime" then return value or row.default end end
 function mod.find(id)
  if id=="FRLG_VOXEL" then return {exports={vrHost={clock={register=function(_,fn)reader=fn end}}}} end
  if rtc and id=="RealTimeClockTest" then return {version="0.1.0"} end
 end
 local cfg={time={source="auto",cycleMinutes=20}}
 local deps={Config={get=function()return cfg end},Interop={}}
 local V={mod=mod,require=function(n)return assert(deps[n],n)end}
 local tod=load("lib/TimeOfDay.lua",V);deps.TimeOfDay=tod
 local function install(file)return load("compat/gen3/"..file..".lua",mod,load,V,shared)end
 shared.rse=rse;mod.exports.weatherProfile=load("compat/WeatherProfile.lua",mod)
 install("Gen3Tick");install("Gen3Options")
 mod.options:define({})
 install(rse and "RseClock" or "RealTimeClockCompat")
 fire("game.ready");fire("save.loaded")
 assert(row.label=="WORLD CLOCK" and row.default=="cycle")
 local elapsed=0
 mod.content.render_pipelines:register("weather",{update=function(dt)elapsed=elapsed+dt;tod.update(dt)end})
 local function tick(dt)
  local before=elapsed
  steps[-950](noop,{},dt)
  assert(elapsed-before==dt)
  local a=reader().hour
  assert(math.abs(a-tod.hour)<1e-7 and reader().hour==a)
  return a
 end
 local function select(i)
  value=row.choices[i][2]
  fire("mod.options_changed",{mod=mod.id,key=row.key,value=value})
 end
 assert(tick(3)==12.02)
 for i,n in ipairs({30,60,90,120,180}) do
  local h=tod.hour
  select(i)
  assert(tick(0)==h)
  assert(math.abs(tick(3)-h-1.2/n)<1e-7)
  fire("save.writing")
  local saved=tod.hour
  tick(1);fire("save.loaded");assert(tick(0)==saved)
 end
 select(6);assert(tick(1)==5.5)
 select(2);assert(tick(0)==5.5)
 assert(tick(2775)==0 and native.hours==5 and native.days==9)
 assert(shared.worldClock.sample()==0)
 value="rtc"
 mod.options:define({})
 assert(row.choices[6][2]=="rtc")
 select(6);assert(tick(1)==5.5)
 select(2);fire("save.created");assert(tick(0)==12)
 local fo=load("compat/FrameOnce.lua",mod)
 fo.setOn(true)
 steps[-950](noop,{},.1);steps[-950](noop,{},.1)
 fo.frameBegin()
 assert(math.abs(tod.hour-12-.2*.4/60)<1e-7)
 fo.setOn(false)
 print("PASS",game,rtc and "external RTC" or "native",#row.choices)
end
for _,game in ipairs({"firered","leafgreen","ruby","sapphire","emerald"})do
 check(game,false)
 if game=="firered" or game=="leafgreen" then check(game,true)end
end
