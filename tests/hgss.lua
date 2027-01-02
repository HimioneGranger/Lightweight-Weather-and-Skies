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
local sample=string.char(23,125,31,255,103,64,22,255,0,180,0,0)
assert(a.treeSnow(sample,1,3,0)==sample)
local coat=a.treeSnow(sample,1,3,1)
assert(coat:byte(1)>150 and coat:sub(4)==sample:sub(4))
local b=start("soulsilver")
for _,api in ipairs({a,b})do
  local w=api.newWinter()
  local frame={mapId='field',outdoor=true,snow=1,weather='BLIZZARD'}
  for i=1,225 do w.update(.1,frame) end
  assert(math.abs(w.depth-.5)<1e-6 and w.active and api.newWinter().depth==0)
  assert(w.reset())
  local draw,freed,vertices,uploads,reads=0,0,0,0,0
  local rows={}
  local g={draw=function()draw=draw+1 end}
  function g.newMesh(fmt,data)
    assert(fmt[2][1]=='SnowLift' and #data==3601)
    local mesh={}
    function mesh:setVertexMap(ii)assert(#ii==13200)end
    function mesh:setDrawRange(a,n)assert(a==1 and n>=11616 and n<=13200)end
    function mesh:setVertices(r,first,n)
      assert(first+n-1<=3601 and (n%25==0 or n%24==0))
      for j=1,n do rows[first+j-1]={unpack(r[j])} end
      vertices=vertices+n;uploads=uploads+1
    end
    function mesh:release()freed=freed+1 end
    return mesh
  end
  local s=api.newSnowMesh(g)
  local f={mapId='A',matrix=0,outdoor=true,depth=0,revision=1}
  local p={x=4,z=6}
  local function sample(x,z)
    reads=reads+1
    if x==3 and z==6 then return end
    return x>=8 and 16 or 0
  end
  assert(s.prepare(f,p,sample)==0 and reads==0 and s.draw()==0)
  f.depth=.8
  local function tick(n)
    for i=1,n do
      local before=reads
      s.prepare(f,p,sample)
      assert(reads-before<=12)
      assert(s.draw()==1 and s.draw()==1 and s.uploads==uploads and s.vertices==vertices)
    end
  end
  tick(11)
  assert(s.count==120 and reads==121 and not s.heightAt(3,6))
  local h=s.heightAt(4,6)
  assert(h>.5 and h<2.2 and s.heightAt(8,6)>16 and s.heightAt(3.5,6)==.045)
  local calls,verts=uploads,vertices
  f.depth=.4;tick(300)
  assert(math.abs(s.heightAt(4,6)-.045-(h-.045)*.5)<.000001)
  assert(reads==121 and uploads==calls and vertices==verts)
  f.mapId='B'
  for k=1,50 do p.x=5;tick(1);p.x=4;tick(1) end
  assert(reads==121 and uploads==calls)
  p.x=6;tick(1)
  assert(reads==132 and vertices-verts<=825 and s.heightAt(4,6))
  print('HGSS cold samples 121, 300 stationary pairs 0 samples/0 uploads, step',reads-121,uploads-calls,vertices-verts)
  p.x=4;tick(1)
  assert(reads==132 and not s.heightAt(3,6))
  w.update(.05,f)
  assert(w.step({token=7,x=4,y=0,z=6,kind='walk',grounded=true,facing='up'}))
  s.prepare(f,p,sample,w)
  assert(s.tracks==1 and rows[3026][5]<.6 and rows[3026][2]>.045)
  local before=uploads
  for i=1,100 do s.prepare(f,p,sample,w);s.draw();s.draw() end
  assert(uploads==before)
  local sent=vertices
  assert(w.step({token=8,x=5,y=0,z=6,kind='walk',grounded=true,facing='right'}))
  s.prepare(f,p,sample,w)
  assert(s.tracks==2 and vertices-sent==24 and rows[3050][5]<.6)
  -- Only the step whose shading changed should transfer.
  local function pair(emit)
    emit(4,0,6,0,-1,10,.5)
    emit(5,0,6,1,0,1,1)
  end
  s.prepare(f,p,sample,{footprints=pair})
  assert(vertices-sent==48 and rows[3026][5]>.6 and rows[3050][5]<.6)
  w.reset();s.prepare(f,p,sample,w);assert(s.tracks==0)
  f.revision=2;tick(1)
  assert(reads==144 and s.count<=12)
  f.blocked=true;assert(s.prepare(f,p,sample)==0 and s.draw()==0)
  f.blocked=false;f.outdoor=false;s.prepare(f,p,sample)
  s.release();s.release();assert(freed==1 and s.draw()==0)
  -- Mixed coverage must meet on all four vertices at a shared corner.
  local function mixed(x,z)
    if x==4 and z==6 then return 0,.7 end
    if x==5 and z==6 then return 0,.5 end
    return 0
  end
  f.revision,f.outdoor,f.blocked,f.depth=3,true,false,.8
  for _=1,11 do s.prepare(f,p,mixed) end
  local function at(x,z,i,j)
    return rows[((z%11)*11+x%11)*25+j*5+i+1][4]
  end
  for j=0,4 do
    assert(math.abs(at(4,6,4,j)-at(5,6,0,j))<1e-6)
    assert(math.abs(at(4,6,j,4)-at(4,7,j,0))<1e-6)
  end
  assert(math.abs(at(4,6,4,4)-at(5,7,0,0))<1e-6)
  assert(math.abs(s.heightAt(4,6)-.045-(h-.045)*.7)<1e-6)
  s.release()
  local sky=api.newSky()
  local saved,writes,now=nil,0,20.75
  local options={localHour=function()return now end,load=function()return saved end,
    save=function(data)saved=data;writes=writes+1;return true end}
  local day=api.newSky(options)
  assert(day.label()=="60 min day" and day.hour==12)
  assert(day.cycle(-1))
  for _,minutes in ipairs({30,60,90,120,180}) do
    assert(day.pace()==minutes)
    local before=day.seconds
    day.update(3,0,0)
    assert(math.abs((day.seconds-before)%86400-4320/minutes)<=1)
    assert(day.save())
    local restored=api.newSky(options)
    assert(restored.pace()==minutes and restored.hour==day.hour)
    before=day.seconds
    assert(day.cycle(1))
    if minutes<180 then assert(day.seconds==before) end
  end
  assert(day.label()=="Real Time" and day.hour==now and day.seconds==74700)
  now=nil
  day.update(.1,0,0)
  assert(day.hour==20.75 and day.pace()=="real")
  now=23.5
  assert(api.newSky(options).hour==now)
  day.update(1,0,0,0)
  assert(day.hour==0)
  day.update(1,0,0)
  assert(day.hour==now and day.cycle(1) and day.hour==now)
  assert(not day.setPace(42) and not day.restore(3600))
  local n=writes
  day.update(60,0,0)
  assert(writes==n+1 and day.seconds==1080)
  sky.update(3,0,0,nil,2)
  assert(sky.seconds==43344)
  assert(api.newSky({load=function()return {pace=90,elapsed=-1} end}).pace()==60)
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
local final
local function persist(data) final=data end
local live=a.newSky({save=persist})
live.update(1,0,0)
for _,k in ipairs({"map.entered","map.exited","session.ending"})do
  a.update(.02,"STORM",{rain=32})
  event[k]()
  local r,s=a.counts()
  assert(r==0 and s==0 and select(2,b.counts())==640)
end
assert(final.elapsed==1801 and final.pace==60)
local dust=a.newCaveDust()
assert(dust.update(.01,"sample",1,2,3,false)>0)
assert(dust.update(.01,nil,1,2,3,false)==0)
print("PASS HGSS API, volumes, clock, two sessions and event reset")
