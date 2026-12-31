local root=arg[1] or "."
local dust=assert(loadfile(root.."/lib/CaveDust.lua"))()
local scene={mapId="FR_MT_MOON_1F",visible="world",indoors=true,outdoor=false}
assert(dust.isCave(scene))
for _,id in ipairs({"FR_PEWTER_CITY_GYM","EM_ROUTE113","RU_GRANITE_CAVE_ENTRANCE","FR_MT_MOON_OUTSIDE"}) do
  scene.mapId=id
  assert(not dust.isCave(scene))
end
scene.mapId="MT_MOON_1F"
assert(dust.isCave(scene))
scene.mapId="EM_GRANITE_CAVE_1F"
assert(dust.isCave(scene))
scene.outdoor=true
assert(not dust.isCave(scene))
scene.outdoor=false
scene.visible="battle"
assert(not dust.isCave(scene))
scene.visible="world"
scene.cave=false
assert(not dust.isCave(scene))
scene.cave=nil
local n,draws=0,0
local function noop()end
local mesh={setVertexMap=function(_,m)assert(#m==576)end,
 setVertices=function(_,p,start,k)
   n=n+1
   assert(start==1 and #p==384 and k<=384 and k>0)
   for i=1,k do assert(p[i][7]>0 and p[i][7]<1)end
 end,setDrawRange=noop}
love={graphics={newShader=function()return {send=noop}end,newMesh=function()return mesh end,
 setDepthMode=function(mode,write)assert(mode=="lequal" and not write)end,setMeshCullMode=noop,
 setBlendMode=noop,setColor=noop,setShader=noop,draw=function()draws=draws+1 end}}
local pass=assert(loadfile(root.."/lib/voxel_atmos/CavePass.lua"))(dust)
for i=1,80 do
 for eye=1,2 do
  pass.draw({vp={},eye={i*.1+eye,16,10}},scene,i,1/72,"lite")
  assert(pass.count<=48)
 end
end
assert(draws==160 and n==80)
pass.reset()
assert(pass.count==0)
local f=dust.new()
f.update(.016,"room",0,16,0,false)
local x={}
f.volume(function(px)x[#x+1]=px end)
f.update(0,"room",.0001,16,0,false)
local j=0
f.volume(function(px)j=j+1;assert(math.abs(x[j]-px)<1e-8)end)
assert(j==#x)
print("PASS cave filters, stereo reuse and world placement")
