-- One visual clock per Gen 3 session. Never mutate the game's RTC.
local mod, _, _, shared = ...
local C = {}
local minutes = {cycle=60, ["cycle:30"]=30, ["cycle:90"]=90,
                 ["cycle:120"]=120, ["cycle:180"]=180}
local key = "lwsGen3Clock"
local hour, rate, poll = 12, 60, 0
local function selectRate(value)
  if value == "rtc" or value == "system" or value == "off"
     or (type(value)=="string" and value:match("^fixed:")) then
    rate=nil
  else
    rate=minutes[value] or 60
  end
  poll=0
end
local function refresh()
  selectRate(shared.options.daytimeValue())
end
local function restore()
  local saved=mod.save and mod.save.get and mod.save:get(key)
  hour=type(saved)=="number" and saved>=0 and saved<24 and saved or 12
  refresh()
end
function C.tick(dt)
  if not dt or dt<=0 or dt~=dt or dt==math.huge then return end
  poll=poll+dt
  if poll>=1 then refresh() end
  if rate then hour=(hour+dt*.4/rate)%24 end
end
function C.sample(native)
  if rate then return hour end
  if native and native>=0 and native<24 then hour=native end
end
function C.bind(tod)
  local update=tod.update
  tod.update=function(dt)
    if not rate then
      update(dt)
      C.sample(tod.hour)
      return
    end
    tod.hour,tod.tod,tod.source=hour,tod.phaseAt(hour),"lws-cycle"
    if dt and dt>0 and dt<math.huge then tod.elapsed=tod.elapsed+dt end
  end
  refresh()
end
mod.events:on("mod.options_changed",function(e)
  if e and e.mod==mod.id and e.key=="gen3_daytime" then selectRate(e.value) end
end)
mod.events:on("game.ready",refresh)
mod.events:on("save.loaded",restore)
mod.events:on("save.created",function() hour=12;refresh() end)
mod.events:on("save.writing",function()
  if mod.save and mod.save.set then mod.save:set(key,hour) end
end)
return C
