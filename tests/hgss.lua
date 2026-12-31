local root=arg[1] or "."
local function start(game)
  local handlers={}
  local host={generation=4,game=game,manifest={api=3},exports={},events={}}
  function host:supports(kind,event) return kind=="events" and event~="world.stepped" end
  function host.events:on(k,fn) assert(k~="world.stepped");handlers[k]=fn end
  function host:read(name)
    local f=assert(io.open(root.."/"..name,"rb"))
    local data=f:read("*a");f:close();return data
  end
  local main=arg[2] or "compat/gen4/main.lua"
  assert(loadfile(root.."/"..main))(host)
  return host.exports,handlers
end
local a,event=start("heartgold")
local b=start("soulsilver")
for _,api in ipairs({a,b})do
  local sky=api.newSky()
  local budget={rain=600,snow=640}
  for i,id in ipairs({"RAIN_LIGHT","RAIN_HEAVY","STORM","SNOW_LIGHT","SNOW_LIGHT","BLIZZARD","CLEAR","THUNDERSNOW"})do
    if i~=8 then assert(api.nativeWeather(i)==id)end
    api.update(.6,id,budget,256,192)
    local r,s=api.counts()
    if i==3 then assert(r==600 and s==0)end
    if i==6 or i==8 then assert(s==640 and r==0)end
    if i==7 then assert(s==0 and r==0)end
    local n=0
    api.volume(function(x,y,d,w,rain)
      n=n+1
      assert(x==x and y==y and d>=0 and d<=1 and w>0 and type(rain)=="boolean")
    end)
    assert(n==r+s)
    sky.update(.02,0,12,20.75)
    assert(sky.hour==20.75 and math.abs(sky.night-.5)<.000001)
    assert(sky.bodies.sun.dx and sky.mesh.v[1] and sky.motion and #sky.stars==1280)
  end
  for _,pair in ipairs({{19,0},{22.5,1},{1,1},{4,.5},{7,0}})do
    sky.update(.05,0,0,pair[1])
    assert(math.abs(sky.night-pair[2])<1e-6)
  end
end
for _,k in ipairs({"map.entered","map.exited","session.ending"})do
  a.update(.02,"STORM",{rain=32})
  event[k]()
  local r,s=a.counts()
  assert(r==0 and s==0 and select(2,b.counts())==640)
end
local dust=a.newCaveDust()
assert(dust.update(.01,"sample",1,2,3,false)>0)
assert(dust.update(.01,nil,1,2,3,false)==0)
print("PASS HGSS API, volumes, clock, two sessions and event reset")
