-- Run with luajit tests/snow_spill.lua . and with -joff.
local loadObjects=assert(loadfile((arg[1] or '.')..'/compat/gen3/SnowObjects.lua'))
local player={x=.5,z=4}
local g={}
local clock,alive,shaders,draws,uploads=0,0,0,0,0
love={graphics=g,timer={getTime=function()clock=clock+1;return clock end}}
function g.newMesh(_,rows,kind,usage)
 assert(kind=='triangles')
 local mesh={rows=type(rows)=='table' and rows or {},usage=usage}
 alive=alive+1
 function mesh:setVertices(src,first,n)
  assert(not self.dead)
  if self.usage=='dynamic' then uploads=uploads+1 end
  for i=1,n or #src do self.rows[(first or 1)+i-1]=src[i]end
 end
 function mesh:setVertexMap(idx)
  for _,i in ipairs(idx)do assert(self.rows[i])end
  self.idx=idx
 end
 function mesh:setTexture(tex)self.texture=tex end
 function mesh:release()assert(not self.dead);self.dead=true;alive=alive-1 end
 return mesh
end
function g.newShader()
 shaders=shaders+1
 return {send=function()end,release=function()shaders=shaders-1 end}
end
function g.draw(mesh)assert(not mesh.dead and mesh.idx);draws=draws+1 end
for _,name in ipairs{'push','pop','setShader','setDepthMode','setMeshCullMode','setBlendMode','setColor'}do
 g[name]=function()end
end

-- Two adjoining roof pages with different textures and winding. A raised
-- strip on another atlas has a false front edge directly under the perch.
local function page(x0,x1,y,z0,z1,flip)
 local points={{x0,y,z0,0,0},{x1,y,z0,1,0},{x1,y,z1,1,1},{x0,y,z1,0,1}}
 local atlas={}
 local mesh={}
 function mesh:typeOf(k)return k=='Mesh'end
 function mesh:getVertexCount()return #points end
 function mesh:getTexture()return atlas end
 function mesh:getVertexMap()return flip and {1,3,2,1,4,3} or {1,2,3,1,3,4}end
 function mesh:getVertex(i)return unpack(points[i])end
 function mesh:release()error('released borrowed page')end
 return {kind='building',page=mesh}
end
local spot={kind='canopy',x=0,y=1}
local function setup(direct)
 local sky={taken={}}
 local entry={instance={id='EM_TEST',originX=0,originZ=0},scene={meshes={
  page(-1,.5,2,0,2),page(.5,2,2,0,2,true),page(.1,.9,2.4,.6,1.6)}}}
 local scene={rootId='EM_TEST',visible={entry},floor=0}
 function scene:project(x,z)return x,0,z end
 function scene:logicalHeightAt()return self.floor end
 local view={scene=scene,outdoor=true}
 local state={mode=2,amount=1,revision=1}
 local env={sky=sky,lookups=0}
 local m=loadObjects({birdEvents=direct,player=function()return player end},function(id)
  assert(id=='wilds_of_hoenn')
  env.lookups=env.lookups+1
  return env.sky and {exports={skyFlyers=env.sky}}
 end)
 player.x,player.z=.5,4
 local function step(dt)
  local s=m.prepare(view,state,dt or .05)
  assert(not s.error,s.error)
  assert((s.cacheBytes or 0)<=4194304 and #(s.recent or {})<=2)
  return s
 end
 local function settle(x)
  player.x=x or player.x
  for _=1,1000 do
   local s=step(0)
   if s.ready and not s.nextBuild then return step()end
  end
  error('snow window stalled')
 end
 local function stereo(count)
  local before,writes=draws,uploads
  for i=1,2 do assert(m.draw(view,state,{vp={}})==count)end
  assert(draws==before+2*count and uploads==writes,'draw advanced simulation')
 end
 local function dispose()
  m.dispose(view);m.dispose(view)
  assert(not view._snowObjects and alive==0 and shaders==0,'leaked spill or mesh')
 end
 return step,settle,stereo,dispose,sky,view,state,env,m
end
local function front(f,reason)
 assert(f.active and f.reason==reason,reason)
 assert(f.x>=-1 and f.x<=2 and f.z==2 and f.nz==1 and f.nx==0,'seam or interior edge')
 assert(f.y>2 and f.y<2.4,'incorrect snow depth')
end
do
 local step,settle,stereo,dispose,sky,view,state,env=setup()
 env.sky=nil
 local s=settle()
 local f=assert(s.spill)
 assert(not f.active and not f.mesh and #s.batches==3)
 stereo(3)
 local rng=math.random
 math.random=function()error('snow changed game RNG')end
 for i=1,160 do
  step(.1)
  if f.active then assert(i>=49);break end
 end
 math.random=rng
 front(f,'ambient')
 local mesh=f.mesh
 assert(#mesh.rows<=72 and #mesh.idx<=288 and mesh.usage=='dynamic')
 local age=f.age
 stereo(4)
 assert(f.age==age and f.count==1)
 local y=mesh.rows[1][2]
 for _=1,4 do step(.1)end
 assert(mesh.rows[1][2]<y and mesh.rows[1][3]>f.z,'snow should fall outside the edge')
 for _=1,15 do step(.1)end
 assert(not f.active and f.count==1 and s.builds==1)
 stereo(3)
 f.wait=0;step()
 front(f,'ambient')
 assert(f.mesh==mesh and f.count==2)
 state.blocked=true;step()
 assert(mesh.dead and not s.spill and not s.roof and alive==0)
 stereo(0);dispose()
end
do
 local step,settle,stereo,dispose,sky,view,state,env=setup()
 local b={sitting=true,perch=spot}
 sky.taken[spot]=b
 local s=settle()
 local f=s.spill
 f.wait=60
 assert(not f.active,'initial snapshot is not a landing')
 b.perch=nil;b.sitting=false;sky.taken[spot]=nil
 step();front(f,'takeoff')
 for _=1,42 do step()end
 assert(not f.active and f.count==1)
 -- A swooping bird reserves the tile before it actually touches down.
 sky.taken[spot]={fx={mode='swoop',view=b}}
 b.perch=spot;step()
 assert(not f.active)
 b.sitting=true;step();front(f,'landing')
 for _=1,3 do step()end
 assert(f.count==2,'each contact gets one spill')
 b.sitting=false;b.perch=nil;sky.taken[spot]=nil
 step()
 assert(f.pending=='takeoff' and f.count==2)
 for i=1,35 do
  step()
  if not f.active then break end
 end
 assert(not f.active and f.cooldown>0)
 for i=1,8 do
  step()
  if f.active then assert(i>=4,'cooldown skipped');break end
 end
 front(f,'takeoff')
 assert(f.count==3 and not f.pending)
 local first=s.roof
 settle(3.5)
 assert(s.recent[1].roof==first and not s.recent[1].spill)
 settle(.5)
 assert(s.cacheHits==1 and s.roof==first and s.spill==f)
 -- A pending hop must not outlive its map or turn up after a mode switch.
 b.perch=spot;b.sitting=true;sky.taken[spot]=b;step()
 assert(f.pending)
 state.mode=1;step();stereo(3)
 assert(not f.active and not f.pending)
 state.mode=2;step()
 assert(not s.spill.active)
 for _=1,10 do step()end
 b.perch=nil;b.sitting=false;sky.taken[spot]=nil;step()
 front(s.spill,'takeoff')
 local mesh=s.spill.mesh
 b.perch=spot;b.sitting=true;sky.taken[spot]=b;step()
 assert(s.spill.pending)
 view.scene.generation=2
 settle()
 assert(mesh.dead and s.roof~=first and not s.spill.active and not s.spill.pending)
 dispose()
end
do
 local step,settle,stereo,dispose,sky,view,state,env=setup()
 env.sky=nil
 local s=settle()
 s.spill.wait=60
 env.sky=sky
 for i=1,48 do step(.1)end
 assert(env.lookups==1,'absent mod polled every frame')
 for i=1,5 do step(.1)end
 assert(env.lookups==2,'late binding missed')
 local b={sitting=true}
 for _,p in ipairs{{kind='canopy',x=0,y=2},{kind='fence',x=0,y=1}}do
  b.perch=p;sky.taken[p]=b;step()
  b.perch=nil;b.sitting=false;sky.taken[p]=nil;step()
  b.sitting=true
 end
 assert(not s.spill.active,'off-roof or unrelated contact')
 b.perch=spot;b.hidden=true;sky.taken[spot]=b;step()
 assert(not s.spill.active)
 sky.taken={};step()
 b.hidden=false;sky.taken[spot]=b;step()
 front(s.spill,'landing')
 b.sitting=false;b.perch=nil;sky.taken[spot]=nil;step()
 assert(s.spill.pending)
 sky.taken={}
 for _=1,42 do step()end
 assert(not s.spill.pending and not s.spill.active and s.spill.count==1,
  'stale contact fired after the perch registry changed')
 view.scene.floor=1.75;s.spill.wait=0;step()
 assert(not s.spill.active,'insufficient drop')
 view.scene.floor=0;s.spill.wait=0;state.amount=.2;step()
 assert(not s.spill.active)
 state.amount=1;state.mode=0;step();stereo(0)
 view.outdoor=false;step()
 assert(not s.spill and alive==0)
 dispose()
end
do
 -- A perched bird on a tree or a high fence must not shed roof snow.
 local step,settle,stereo,dispose,sky,view,state,env=setup()
 local entry=view.scene.visible[1].scene
 entry.meshes=nil
 local atlas={}
 local function top(y,kind)
  return {kind=kind,texture=atlas,triangles={{{0,y,1,0,0},{1,y,1,1,0},{.5,y,2,.5,1}}}}
 end
 entry.snowProbeReceivers={top(2,'tree'),top(1,'terrain')}
 local s=settle()
 assert(not s.roof and not s.spill and #s.batches==1)
 sky.taken[spot]={sitting=true,perch=spot}
 for _=1,170 do step(.1)end
 assert(env.lookups==0 and not s.spill and alive==1)
 stereo(1);dispose()
end
do
 local step,settle,stereo,dispose,sky,view,state,env,m=setup(true)
 local s=settle()
 s.spill.wait=60
 local e={source='roof',token=1,action='land',x=.5,y=2,z=1.5,covered=true}
 assert(m.bird(view,e) and not m.bird(view,e))
 step();front(s.spill,'landing')
 e.action='takeoff';e.token=2;assert(m.bird(view,e))
 step();assert(s.spill.pending)
 for i=1,80 do step() end
 assert(s.spill.count==2 and s.spill.reason=='takeoff' and env.lookups==0)
 local seat={}
 s.signSeats={[seat]=.4}
 view.snowSurface={heightAt=function()return .07 end}
 for k,kind in ipairs({'sign','tree','fence','ground'}) do
  e.token=k+2;e.source=kind;e.seat=seat;e.logicalX=0;e.logicalZ=1
  assert(m.bird(view,e))
  step();assert(s.spill.active and s.spill.kind==kind,kind)
  for i=1,40 do step() end
 end
 dispose()
end
print('PASS exposed roof spills, stereo, ambient timing, landing, takeoff, cooldown, cache, reset, disposal')
