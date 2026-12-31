-- Standalone LuaJIT fixture. From the repo run luajit tests/snow_tree_scan.lua .
local root=arg[1] or '.'
local loadModule=assert(loadfile(root..'/compat/gen3/SnowObjects.lua'))
local player,clock,alive,reads,queries={},0,0,0,0
local host={player=function()return player end}
local g={}
-- Advance a whole slice on every timer read so interruptions are deterministic.
love={graphics=g,timer={getTime=function()clock=clock+1;return clock end}}
function g.newMesh(_,rows)
 local m={rows=type(rows)=='table' and rows or {}}
 alive=alive+1
 function m:setVertices(slice,first,count)
  for j=1,count do self.rows[first+j-1]=slice[j]end
 end
 function m:setTexture(tex)self.tex=tex end
 function m:setVertexMap(idx)
  for _,i in ipairs(idx)do assert(self.rows[i],'stale mesh index')end
  self.idx=idx
 end
 function m:release()assert(not self.dead);self.dead=true;alive=alive-1 end
 return m
end
local atlas={id='trees'}
local function mesh(n)
 local m={tex=atlas,points={},idx={}}
 function m:getTexture()return self.tex end
 function m:getVertexCount()return #self.points end
 function m:typeOf(tag)return tag=='Mesh'end
 function m:getVertexMap()return self.idx end
 function m:getVertex(i)reads=reads+1;return unpack(self.points[i])end
 function m:release()error('released borrowed receiver')end
 for j=0,n-1 do
  -- Two separated crowns with exactly representable centroids at 0 and 1.
  -- A larger synthetic tree exercises resumable scans and staged uploads.
  local x,z=j,j
  if n>2 then x,z=j%12*.5,math.floor(j/12)*.5 end
  local k=#m.points
  m.points[k+1]={x-.125,2,z-.125,0,0}
  m.points[k+2]={x+.25,2,z-.125,1,0}
  m.points[k+3]={x-.125,2,z+.25,0,1}
  m.idx[k+1],m.idx[k+2],m.idx[k+3]=k+1,k+2,k+3
 end
 return m
end
local function forest(m,positions)
 return {positions=positions,templates={near={mesh=m}}}
end
local state={revision=1,mode=2,amount=1}
local function setup(trees)
 local entry={instance={id='EM_TEST',originX=0,originZ=0},scene={forestRecord=trees}}
 local scene={rootId='EM_TEST',generation=1,floor=0,visible={entry}}
 function scene:project(x,z)return x,0,z end
 function scene:logicalHeightAt()queries=queries+1;return self.floor end
 return {scene=scene},entry
end
local function tick(m,v)
 local s=m.prepare(v,state,0)
 assert(not s.error,s.error)
 return s
end
local function settle(m,v)
 for _=1,5000 do
  local s=tick(m,v)
  if s.ready and not s.nextBuild and s.cx==player.x and s.cz==player.z then
   assert(not s.hidden)
   return s
  end
 end
 error('build stalled at '..player.x..','..player.z)
end
-- Compare the actual indexed triangles including winding, appearance, UVs
-- and multiplicity. The order of outlines emitted by pairs() is unspecified.
local function geometry(s)
 local faces={}
 for _,b in ipairs(s.batches)do
  local m=b.mesh
  assert(not m.dead and #m.rows==b.vertices and #m.idx==b.indices)
  local packed={}
  for i,r in ipairs(m.rows)do
   packed[i]=string.format('%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g',unpack(r))
  end
  for i=1,#m.idx,3 do
   faces[#faces+1]=table.concat({m.tex.id,packed[m.idx[i]],packed[m.idx[i+1]],packed[m.idx[i+2]]},'/')
  end
 end
 table.sort(faces)
 assert(#faces*3==s.indexCount)
 return table.concat(faces,'\n')
end
local M=loadModule(host)
local comparisons=0
local function check(v,x,z,reused,scanned)
 player.x,player.z=x,z
 reads,queries=0,0
 local s=settle(M,v)
 assert(s.reused==reused and s.scanned==scanned,
  ('at %g,%g reused %d scanned %d'):format(x,z,s.reused,s.scanned))
 if scanned==0 then assert(reads==0 and queries==0,'re-read unchanged trees')end
 local fresh,other=loadModule(host),{scene=v.scene}
 local ref=settle(fresh,other)
 assert(ref.reused==0 and ref.radius==s.radius and ref.candidateVertices==s.candidateVertices)
 assert(ref.receiverVertices==s.receiverVertices and #ref.batches==#s.batches)
 assert(geometry(s)==geometry(ref),'different triangles at '..x..','..z)
 fresh.dispose(other)
 comparisons=comparisons+1
 return s
end
local function dispose(v)
 local s=v._snowObjects
 M.dispose(v);M.dispose(v)
 assert(not v._snowObjects and not s.treeScan and not s.nextBuild and alive==0)
end

do
 local trees=forest(mesh(2),{{3,0,1},{6,0,1},{9,0,1}})
 local v,e=setup(trees)
 local s=check(v,0,0,0,6)
 check(v,3,0,3,0)
 -- A new roof in the same atlas hides exactly one reused pair of crowns.
 e.scene.meshes={{kind='building',page=mesh(2),modelOffset={6,1,1}}}
 check(v,6,0,3,2)
 assert(s.candidateVertices==24 and s.indexCount==126)
 local high=0
 for _,row in ipairs(s.batches[1].mesh.rows)do
  if row[1]>5 and row[1]<8 then assert(row[2]==3);high=high+1 end
 end
 assert(high>0)
 e.scene.meshes=nil
 check(v,9,0,3,0)
 assert(s.candidateVertices==18 and s.indexCount==126)
 e.instance.originX=.25
 check(v,12,0,0,6)
 trees.positions[2][2]=.5
 check(v,12,3,2,2)
 trees.templates.near.mesh=mesh(2)
 check(v,9,3,0,6)
 trees.templates.near.mesh.tex={id='other'}
 check(v,6,3,0,6)
 v.scene.floor=2;state.revision=state.revision+1
 check(v,3,3,0,6);assert(s.indexCount==42)
 v.scene.floor=0;v.scene.generation=v.scene.generation+1
 check(v,3,6,0,6);assert(s.indexCount==126)
 assert((s.cacheHits or 0)==0)
 dispose(v)
end

do
 -- A neighboring map initially has no height for half the crown. Its data
 -- becomes available before the next window, without changing generation.
 local v=setup(forest(mesh(2),{{3,0,1}}))
 local ready=false
 function v.scene:logicalHeightAt(x,z)
  queries=queries+1
  if ready or x<3.5 then return 0 end
 end
 local s=check(v,0,0,0,2)
 assert(s.indexCount==21)
 ready=true
 check(v,3,0,0,2)
 assert(s.indexCount==42,'incomplete tree retained across neighbor arrival')
 check(v,6,0,1,0)
 -- A reversal may retrieve the complete middle upload, but never the old
 -- incomplete start. Rebuild it using the now-resolved tree scan.
 player.x=3
 assert(settle(M,v).indexCount==42)
 check(v,0,0,1,0)
 assert(s.indexCount==42,'incomplete mesh retained across neighbor arrival')
 dispose(v)
end

do
 -- Kanto layers share an offset but have independent meshes and atlases.
 local layers={mesh(1),mesh(2)}
 layers[2].tex={id='second'}
 local entry={ox=1,oz=3,frVoxelTrees={{near={layers=layers},offsets={{3,0,1}}}}}
 local v=setup(nil)
 v.scene.rootId='FR_TEST';v.scene.visible={entry}
 local s=check(v,0,0,0,3)
 check(v,3,0,2,0)
 assert(#s.batches==2 and s.indexCount==63)
 layers[1]=mesh(2)
 check(v,6,0,1,2)
 assert(#s.batches==2 and s.indexCount==84)
 entry.oz=4
 check(v,6,3,0,4)
 dispose(v)
end

-- The origin is inside the window but the second triangle is exactly at
-- the strict 12-cell boundary. Test both axes and an unchanged clipped axis.
for _,swap in ipairs{false,true}do
 local v=setup(forest(mesh(2),{{swap and 0 or 11,0,swap and 11 or 0}}))
 local function at(x,z,reused,count)
  if swap then x,z=z,x end
  local s=check(v,x,z,reused,count>0 and reused==0 and 2 or 0)
  assert(s.candidateVertices==count*3)
 end
 at(0,0,0,1);at(0,3,1,1);at(3,3,0,2);at(6,3,1,2)
 at(6,6,1,2);at(3,6,1,2);at(0,6,0,1);at(-3,6,0,0)
 dispose(v)
end

do
 -- A large incoming tree interrupts the scan after 128 of its 144 faces.
 local trees=forest(mesh(2),{{6,0,0}})
 trees.groups={forest(mesh(144),{{14,0,0}})}
 local v=setup(trees)
 local s=check(v,0,0,0,2)
 local original=s.treeScan
 player.x=3;tick(M,v)
 assert(s.nextBuild and s.treeScan==original and s.cx==0)
 -- Abandon the unfinished window. Only the completed small tree can be reused.
 check(v,12,0,1,144)
 player.x=15
 for _=1,300 do
  tick(M,v)
  if s.nextBuild and s.nextBuild.pendingMesh then break end
 end
 local pending=assert(s.nextBuild.pendingMesh)
 state.blocked=true;tick(M,v);state.blocked=false
 assert(pending.dead and not s.treeScan and not s.nextBuild and alive==0)
 check(v,12,0,0,146)
 player.x=15;tick(M,v);assert(s.nextBuild)
 dispose(v)
end

do
 -- Exhaust the 24,000-candidate budget one triangle into the last tree.
 -- When the nearer filler leaves the window, both faces must be scanned.
 local fill=mesh(1)
 for i=1,7999*3 do fill.idx[i]=(i-1)%3+1 end
 local trees=forest(fill,{{-10,0,0}})
 trees.groups={forest(mesh(2),{{10.5,0,0}})}
 local v=setup(trees)
 player.x,player.z=0,0
 local s=settle(M,v);assert(s.limited and s.candidateVertices==24000)
 check(v,3,0,0,2)
 assert(not s.limited and s.indexCount==42)
 dispose(v)
end
do
 local v=setup(forest(mesh(2),{{3,0,1}}))
 local rec
 local function maps()
  v.scene.instances={{key='west',originX=-20,originZ=0}}
 end
 maps()
 v.scene.queue={get=function(_,key)assert(key=='west');return rec end}
 function v.scene:logicalHeightAt(x)
  queries=queries+1
  if x<3.5 then return 0 end
  if rec then return rec.query.base end
 end
 local s=check(v,0,0,0,2)
 assert(s.indexCount==21)
 maps()
 check(v,3,0,1,0)
 rec={query={base=0,project=function()end}}
 check(v,0,0,0,2)
 assert(s.indexCount==42)
 rec.query.base=4
 check(v,3,0,0,2)
 assert(s.indexCount==21)
 dispose(v)
end

do
 -- The look-ahead is speculative. Reversing before an upload completes
 -- must leave the live window intact and use the regular crossing next.
 local v=setup(forest(mesh(144),{{3,0,0}}))
 player.x,player.z=0,0
 local s=settle(M,v)
 for i=1,8 do player.x=i/4;tick(M,v) end
 assert(s.nextBuild and s.nextBuild.ahead and s.nextBuild.cx==6)
 tick(M,v) -- the player pauses on the turning tile
 player.x=1.75;tick(M,v)
 assert(not s.nextBuild and s.ready and not s.hidden and s.cx==0)
 for i=6,-12,-1 do player.x=i/4;tick(M,v) end
 assert(s.nextBuild and not s.nextBuild.ahead and s.nextBuild.cx==-3)
 settle(M,v)
 dispose(v)
end
-- Earlier lead applies only after a continuous run. It must not fire
-- while approaching the active center or on a short new start.
do
 local v=setup(forest(mesh(2),{{3,0,0}}))
 player.x,player.z=6,0
 local s=settle(M,v)
 for i=1,4 do player.x=6+i/4;tick(M,v)end
 assert(not s.nextBuild)
 s.run=6.75;s.x=6.75
 tick(M,v)
 assert(s.nextBuild and s.nextBuild.ahead and s.nextBuild.cx==12 and s.cx==6)
 player.x=6.75;tick(M,v)
 assert(not s.nextBuild and not s.hidden)
 dispose(v)
end
-- Snow relief belongs to the exposed receiver, even when a fence, roof
-- and tree share an atlas. Check the rim foot, seams, depth and reuse.
do
 local v,e=setup(forest(mesh(1),{{4,0,0}}))
 function atlas:getDimensions()return 16,16 end
 local function quad(x,w,h,tag)
  local a,b,c,d={x,16,0,0,0},{x+w,16,0,16,0},{x+w,16,h,16,16},{x,16,h,0,16}
  return {tris={{a,b,c,1,tag},{c,d,a,1,tag}}}
 end
 local post=assert(M.capture(quad(0,5,4,'stake-end'),'terrain',0,atlas))
 local roof=assert(M.capture(quad(16,32,16),'building',0,atlas))
 e.scene.snowProbeReceivers={post}
 v.scene.visible[2]={instance={id='neighbor',originX=0,originZ=0},scene={snowProbeReceivers={roof}}}
 local s=check(v,0,0,0,5)
 assert(#s.batches==1 and s.candidateVertices==15)
 local rows=s.batches[1].mesh.rows
 local edge,peak,tree,roofMin,roofMax=0,0,0,10,0
 local heights,feet={},{}
 for _,r in ipairs(rows)do
  if r[1]>3.5 then
   assert(r[7]>0 and r[6]>=0 and r[6]<=1)
   tree=tree+1
  else
   assert(r[7]<0 and r[2]==1 and r[4]>=0 and r[4]<=1 and r[5]>=0 and r[5]<=1)
   local id=string.format('%.6f %.6f',r[1],r[3])
   if r[6]<0 then feet[id]=-r[6]
   else
    assert(not heights[id] or heights[id]==r[6]);heights[id]=r[6]
    if r[1]>=1 then
     roofMin=math.min(roofMin,r[6]);roofMax=math.max(roofMax,r[6])
    elseif r[1]==0 or r[1]==5/16 or r[3]==0 or r[3]==4/16 then
     edge=math.max(edge,r[6])
    else peak=math.max(peak,r[6])end
   end
  end
 end
 assert(peak>edge and edge>0 and tree>0 and roofMax-roofMin>.3 and next(feet))
 for id,h in pairs(feet)do assert(h==heights[id])end
 check(v,3,0,1,4)
 local hits=s.cacheHits or 0
 check(v,0,0,0,5)
 assert(s.cacheHits==hits+1)
 dispose(v)
end
do
 -- Oversized roof patches must return intact with no partial subdivision.
 local v,e=setup(nil)
 local t={{{-15,1,-15,0,0},{15,1,-15,1,0},{0,1,15,.5,1}}}
 e.instance.id='neighbor'
 e.scene.snowProbeReceivers={{texture=atlas,kind='building',triangles=t}}
 local s=check(v,0,0,0,1)
 assert(s.indexCount==21)
 for _,r in ipairs(s.batches[1].mesh.rows)do assert(r[6]>=0 and r[7]>0)end
 dispose(v)
end
print('PASS tree scans, new occluders, residency, look-ahead, cancellation, raised surfaces, cap, disposal;',comparisons,'cold comparisons')
