local new=assert(loadfile((arg[1] or '.')..'/lib/Winter.lua'))()
local root=arg[1] or '.'
local types=assert(loadfile(root..'/lib/Types.lua'))
local old=types({questLitePrivate=true,mod={generation=2}})
local t=types({questLitePrivate=true,mod={generation=3}})
assert(not old.byId.BLIZZARD and t.byId.BLIZZARD and t.byId.THUNDERSNOW)
for i,id in ipairs(old.PINNED)do assert(t.PINNED[i]==id)end
for i,d in ipairs(old.list)do assert(d.id==t.list[i].id)end
local state={LEVEL_IDS={false,'AUTO','CYCLE'},LEVEL_LABELS={'OFF','AUTO','CYCLE'},ch={}}
for _,id in ipairs(t.PINNED)do
 state.LEVEL_IDS[#state.LEVEL_IDS+1]=id
 state.LEVEL_LABELS[#state.LEVEL_LABELS+1]=t.byId[id].label
end
local deps={WeatherState=state,Types=t,Config={},Settings={},QuestStormFront={}}
local rse=assert(loadfile(root..'/compat/gen3/RseWeather.lua'))
setfenv(rse,setmetatable({require=function()return {} end},{__index=_G}))
rse({exports={}},nil,{require=function(k)return assert(deps[k],k)end},{})
for i,id in ipairs({'SANDSTORM','HARSH_SUN','FOG','BLIZZARD','THUNDERSNOW'})do
 assert(state.LEVEL_IDS[3+#old.PINNED+i]==id,id)
end
local w,other=new(),new()
local f={mapId='A',outdoor=true,snow=1,weather='SNOW_LIGHT',width=10,height=9}
local function noop()end
local function tick(n)
 for i=1,n do
  f.token=(f.token or 0)+1
  local d=w.update(.1,f)
  assert(d==w.update(.1,f))
 end
end
tick(225)
assert(math.abs(w.depth-.25)<.00001 and other.depth==0)
f.weather='THUNDERSNOW'
tick(225)
assert(math.abs(w.depth-.75)<.00001)
local e={x=4,y=1,z=3,token=1,kind='walk',grounded=true,facing='left'}
for _,k in ipairs{'surfing','biking','jumping','onIce'}do
 e[k]=true;assert(not w.step(e));e[k]=false
end
assert(w.step(e) and not w.step(e))
f.mapId,f.dx,f.dz='B',-2,3
tick(2)
assert(w.footprints(function(x,y,z,dx,dz,age,opacity)
 assert(x==2 and z==6 and dx==-1 and dz==0 and age>0 and opacity==1)
end)==1)
f.dx,f.dz=nil,nil
for i=2,50 do e.token=i;assert(w.step(e))end
assert(w.footprints(noop)==24)
for _,source in ipairs{'tree','sign','fence','roof','ground'}do
 for _,action in ipairs{'land','takeoff'}do
  local bird={source=source,action=action,token=source..action,x=3,y=2,z=5,covered=false}
  assert(not w.bird(bird))
  bird.covered=true
  assert(w.bird(bird)==(source~='ground' or action=='takeoff'))
  assert(not w.bird(bird))
 end
end
tick(1)
local puff=false
assert(w.particles(function(_,y,_,r,a,source)
 assert(r>0 and a>0 and a<1)
 if source=='ground' then puff=true;assert(y>2)end
end)==36 and puff)
tick(130)
assert(w.particles(noop)==0 and w.footprints(noop)==0)
e.token=51;assert(w.step(e))
f.mapId='C';tick(1);assert(w.footprints(noop)==0)
f.blocked=true;tick(2);assert(not w.active)
f.blocked=false;tick(1)
local p={x=1,z=1}
assert(not w.ice(f,p) and not w.bindIce({}))
local active,allow,reads,changes=nil,false,0,0
local function survey(x,z)
 reads=reads+1
 if z==3 and (x==2 or x==3) then return 'water' end
 if z==6 and x<=2 then return 'water' end
 if z==6 and x==6 then return 'water' end
 if z==7 and x==6 then return nil end
 return 'shore'
end
assert(w.bindIce({classify=survey,setIce=function(mask,width,height,id)
 assert(id=='C')
 if not allow then return false end
 active=mask;changes=changes+1;return true
end}))
for _,k in ipairs{'surfing','underwater','surfHopping','dismounting'}do
 p[k]=true;assert(not w.ice(f,p));p[k]=false
end
assert(reads==0)
assert(select(2,w.ice(f,p))=='declined')
allow=true;p.targetX,p.targetZ=3,3
assert(not w.ice(f,p))
p.targetX,p.targetZ=nil,nil
assert(w.ice(f,p) and active[32] and active[33] and not active[62] and not active[66])
local old=reads
assert(w.ice(f,p) and reads==old and changes==1)
f.depth=.4;tick(1);assert(w.ice(f,p))
p.x,p.z=2,3
f.enabled=false;tick(1)
assert(w.ice(f,p) and w.depth==0 and active)
assert(w.ice(f,nil))
p.x,p.z=1,1
allow=false;assert(w.ice(f,p) and not w.reset())
allow=true;assert(not w.ice(f,p) and not active)
f.width,f.height,f.enabled,f.depth=64,64,true,.8
tick(1)
assert(select(2,w.ice(f,p))=='scanning' and reads-old<1024)
for i=1,30 do if w.ice(f,p) then break end end
assert(active and active[194])
assert(w.reset() and not active and not w.active)
print('PASS winter depth, step continuity, bird bursts, inland survey, safe thaw and reset')
