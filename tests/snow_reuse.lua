local ticks,alive,uploads=0,0,0
local player={x=.5,z=.5}
local g={}
love={graphics=g,timer={getTime=function()ticks=ticks+1;return ticks end}}
local uniforms={}
function g.newShader()return{send=function(_,k,v)uniforms[k]=v end,release=function()end}end
function g.newMesh(_,rows)
 alive=alive+1;uploads=uploads+1
 local mesh={rows=rows,id=uploads}
 function mesh:setTexture(t)self.tex=t end
 function mesh:setVertexMap(indices)self.idx=indices end
 function mesh:release()assert(not self.dead);self.dead=true;alive=alive-1 end
 return mesh
end
function g.draw(mesh)assert(not mesh.dead)end
for _,k in ipairs{'push','pop','setShader','setDepthMode','setMeshCullMode','setBlendMode','setColor'}do g[k]=function()end end
local m=assert(loadfile((arg[1] or '.')..'/compat/gen3/SnowObjects.lua'))({player=function()return player end})
local tex={getDimensions=function()return 16,16 end}
local model={tris={{{0,16,0,0,0},{16,16,0,16,0},{16,16,16,16,16},1,'fence-cap'}}}
local rec=assert(m.capture(model,'terrain',0,tex))
local entry={instance={id='EM_TEST',originX=0,originZ=0},scene={snowProbeReceivers={rec}}}
local view={outdoor=true,snowBrightness=.4,scene={rootId='EM_TEST',project=function(_,x,z)return x,0,z end,
 logicalHeightAt=function()return 0 end,visible={entry}}}
local state={mode=2,amount=1,revision=1}
local function step(x)
 player.x=x
 local s=m.prepare(view,state,.016);assert(not s.error,s.error)
 assert((s.cacheBytes or 0)<=4194304 and #(s.recent or {})<=2)
 assert(alive<=4)
 return s
end
local function settle(x)
 for i=1,100 do local s=step(x);if s.ready and not s.nextBuild then return s end end
 error('timeout')
end
local s=settle(.5)
local first=s.batches[1].mesh
assert(s.indexCount==21)
for i=1,50 do
 for _,x in ipairs{3.5,6.5,3.5,.5}do
  settle(x)
  assert(s.cx==x and m.draw(view,state,{vp={}})==1 and uniforms.snowWindow[1]==x)
 end
end
assert(s.cacheHits==198 and s.builds==3 and alive==3 and uploads==3)
assert(s.batches[1].mesh==first)
state.amount=.3;state.mode=1;view.snowBrightness=.82
settle(3.5);m.draw(view,state,{vp={}})
assert(uniforms.snowWindow[4]==.82 and uniforms.snowCap[2]==.3)
entry.instance.originX=1
settle(.5)
assert(first.dead and s.builds==4 and s.batches[1].mesh.rows[1][1]==1)
entry.scene.snowProbeReceivers[1]=m.capture(model,'terrain',0,tex)
settle(3.5);assert(s.builds==5)
-- Exact centers only. A small discrepancy must miss.
settle(.4999);assert(s.builds==6)
-- Reversal keeps completed replacement, while leaving current mesh intact.
local n=uploads
assert(step(7).nextBuild)
settle(.4999);assert(s.cx==.4999 and uploads==n+1)
settle(7);assert(s.cx==7 and uploads==n+1)
-- Revision, generation, scene and block invalidate all borrowed geometry.
for _,reset in ipairs{
 function()state.revision=state.revision+1 end,
 function()view.scene.generation=1 end,
 function()view.scene=setmetatable({},{__index=view.scene})end,
 function()view.scene.rootId='EM_TEST2'end,
}do
 settle(.5);settle(3.5);assert(alive>=2)
 reset()
 local before=uploads
 settle(.5);assert(alive==1 and uploads==before+1 and s.cacheBytes==0)
end
settle(3.5);step(6.5)
state.blocked=true;step(.5)
assert(alive==0 and s.cacheBytes==0 and not s.nextBuild)
state.blocked=false;settle(.5)
-- Simulate a large upload without creating a large file.
s.receiverVertices=120000;settle(3.5);assert(s.cacheBytes>3300000)
s.receiverVertices=120000;settle(6.5);assert(#s.recent==1 and alive==2)
s.receiverVertices=160000;settle(9.5);assert(#s.recent==1 and alive==2)
m.dispose(view);assert(alive==0)
-- Sub-tile frame jitter must not create a fresh mesh on every reversal.
s=settle(.5)
for i=1,8 do
 settle(3.43);settle(3.5+i*.01)
 assert(s.cx==3.5 and s.x==player.x and not s.hidden)
 settle(.57);settle(.5-i*.01)
 assert(s.cx==.5 and s.x==player.x and not s.hidden)
end
assert(s.builds==2 and s.cacheHits==15)
m.dispose(view);assert(alive==0)
-- An upload can finish partway through the next crossing. Model the
-- frame immediately after it completes, with one previous mesh retained.
for _,axis in ipairs{'x','z'} do
 for _,sign in ipairs{-1,1} do
  local function at(distance)
   player.z=axis=='z' and .5+sign*distance or .5
   return axis=='x' and .5+sign*distance or .5
  end
  for _,d in ipairs{4.2,5.99,6} do
   s=settle(at(0))
   settle(at(3))
   local mesh=s.batches[1].mesh
   settle(at(0))
   s.direction=sign*(axis=='x' and 1 or 2)
   s.x=at(d+.1);s.z=player.z
   local before=uploads
   settle(at(d))
   assert(s.x==player.x and s.z==player.z and not s.hidden)
   if d<6 then
    assert(s.batches[1].mesh==mesh and s.cacheHits==2 and uploads==before)
   else
    assert(s.cx==s.x and s.cz==s.z and uploads==before+1)
   end
   for i=1,15 do assert(not step(at(d)).nextBuild)end
   m.dispose(view);assert(alive==0)
  end
 end
end
-- A jump or off-axis movement still needs the actual player center.
player.z=.5
s=settle(.5)
s.returnDistance=8
settle(4.75);assert(s.cx==4.75 and not s.returnDistance)
s.returnDistance=8;s.x=.75;s.z=.4
settle(.6);assert(s.cx==.6 and s.cz==.5 and not s.returnDistance)
m.dispose(view);assert(alive==0)
-- Neighbor ingestion between boot and movement invalidates the starting upload.
s=settle(.5)
entry.instance.originX=entry.instance.originX+1
assert(step(3.5).nextBuild)
settle(.5);assert(s.cx==.5 and s.builds==2 and s.cacheBytes==0)
m.dispose(view);assert(alive==0)
print('PASS exact 3/201 builds, live uniforms, invalidation, reversal, bound, teardown')
