-- Exercise the package entry point with the same option contract as an API 3 loader.
local root=arg[1] or "."
for _,game in ipairs({"heartgold","soulsilver"}) do
 local values,events,rows={},{},{}
 local mod={id="the_world_weather_quest_lite_private",generation=4,game=game,
  manifest={api=3},exports={},options={},events={}}
 function mod:read(path)
  local f=assert(io.open(root.."/"..path,"rb"))
  local s=f:read("*a");f:close();return s
 end
 function mod:supports(kind) return kind=="events" end
 function mod.events:on(k,fn)
  events[k]=events[k] or {}
  table.insert(events[k],fn)
 end
 function mod.options:define(schema)
  for _,r in ipairs(schema) do
   assert(not rows[r.key]);rows[r.key]=r;values[r.key]=r.default
  end
 end
 function mod.options:get(k)return values[k]end
 assert(loadfile(root.."/main.lua"))(mod)
 local api=mod.exports
 assert(api.resolve(3,0)=="STORM")
 assert(#rows.johto_weather.choices==20)
 local sky=api.newSky()
 for _,c in ipairs(rows.johto_weather.choices)do
  local key=c[2]
  values.johto_weather=key
  local id=api.resolve(0,.02)
  assert(id==key or key=="AUTO" or key=="CYCLE" or key=="OFF" and id=="CLEAR")
  api.update(.02,id,{rain=600,snow=640},256,192)
  sky.update(.02,0,0,22)
  local n=0
  api.volume(function(x,y,z,size,rain,kind)
   if kind then n=n+1 end
  end)
  if key=="SANDSTORM" or key=="ASHFALL" or key=="STRONG_WINDS" then assert(n>0,key) end
 end
 local actions=0
 for _,r in ipairs(api.weatherRows({},function(k,v) values[k]=v end))do
  if r.step then actions=actions+1 end
 end
 assert(actions==15)
 for _,fn in ipairs(events["session.ending"]) do fn() end
 assert(not api.show.outside)
 print("PASS unified entry",game)
end
