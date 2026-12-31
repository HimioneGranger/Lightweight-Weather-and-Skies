local root=arg[1]or'.'
local ticks,uploads,freed=0,0,0
local g={}
love={graphics=g,timer={getTime=function()ticks=ticks+1;return ticks end}}
local uniforms={}
function g.newShader()return{send=function(_,k,v)uniforms[k]=v end,release=function()freed=freed+1 end}end
function g.newMesh(_,rows)
 uploads=uploads+1
 return {setTexture=function()end,setVertexMap=function()end,release=function()freed=freed+1 end}
end
for _,k in ipairs{'draw','push','pop','setShader','setDepthMode','setMeshCullMode','setBlendMode','setColor'}do g[k]=function()end end
local player={x=0,z=0}
local mod={exports={},events={on=function()end},find=function()end,log={warn=function()end,info=function()end}}
local function loadModule(name,...)if name:match('Snow')then return assert(loadfile(root..'/'..name))(...)end end
assert(loadfile(root..'/compat/gen3/Gen3Host.lua'))(mod,loadModule,{require=function()return{}end},{})
local api=mod.exports.gen3
local m=api.newSnowObjects({player=function()return player end})
local tex={getDimensions=function()return 16,16 end}
local model={tris={{{0,16,0,0,0},{16,16,0,16,0},{16,16,16,16,16},1}}}
assert(not m.capture(model,'terrain',0,tex))
model.tris[1][5]='fence-cap'
local rec=assert(m.capture(model,'terrain',0,tex))
local view={outdoor=true,snowBrightness=.4,scene={rootId='EM_TEST',project=function(_,x,z)return x,0,z end,
 logicalHeightAt=function()return 0 end,visible={{instance={id='EM_TEST',originX=0,originZ=0},scene={snowProbeReceivers={rec}}}}}}
local state={mode=2,amount=1,revision=1}
local function step()
 local s=m.prepare(view,state,.016);assert(not s.error,s.error);return s
end
local function settle()
 for i=1,100 do local s=step();if s.ready and not s.nextBuild then return s end end
 error('object snow never settled')
end
m.preload(view)
local s=settle()
assert(s.indexCount==21 and uploads==1)
assert(m.draw(view,state,{vp={}})==1 and uniforms.snowWindow[4]==.4)
view.snowSurface={params={1,0,.82}}
m.draw(view,state,{vp={}});assert(uniforms.snowWindow[4]==.82)
player.x=3.5;step();assert(s.ready and s.nextBuild and m.draw(view,state,{vp={}})==1)
player.x=0;settle();assert(s.cx==0 and freed==0 and #s.recent==1)
player.x=4;settle();assert(s.cx==4 and freed==0 and #s.recent==2)
local built=uploads
player.x=0;settle();assert(s.cx==0 and s.cacheHits==1 and uploads==built)
player.x=20;step();assert(m.draw(view,state,{vp={}})==0)
state.blocked=true;step();assert(not s.ready and not s.nextBuild and s.cacheBytes==0 and freed==uploads)
state.blocked=false;player.x=0;settle()
state.revision=2;step();assert(not s.ready);settle()
m.dispose(view);assert(not view._snowObjects and freed==uploads+1)
print('PASS exported object API, light, tracking, cancellation, invalidation and release')
