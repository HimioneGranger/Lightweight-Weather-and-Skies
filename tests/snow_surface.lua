local root=arg[1]or'.'
local n=0
local function check(v,m)n=n+1;assert(v,m)end
local state={level=1,intensity=1}
state.channel=function()return state.intensity end
local enabled=true
local settings={worldWeatherEnabled=function()return enabled end}
local policy=assert(loadfile(root..'/lib/SnowSurfacePolicy.lua'))()
local lib={require=function(k)
 return assert(({WeatherState=state,Settings=settings,SnowSurfacePolicy=policy})[k],k)
end}
local water,ledge,covered=false,false,false
local lookups,projects,uploads,draws,allocated,nativeLoads=0,0,0,0,0,0
local nativeImage={}
local shader
local recentVertices=0
love={graphics={
 newShader=function(f,v)
  shader=f..v
  return{send=function()end,release=function()end}
 end,
 newMesh=function(_,cap)
  allocated=cap
  return{setVertexMap=function()end,setVertices=function(_,rows,first,count)
   check(count<=3225 and count%25==0,'bounded native vertex upload')
   uploads=uploads+1;recentVertices=count
  end,setTexture=function()end,setDrawRange=function(_,a,c)check(c<=12384,'bounded indexed triangles')end,
  release=function()end}
 end,
 push=function()end,pop=function()end,setShader=function()end,setDepthMode=function()end,
 setMeshCullMode=function()end,setBlendMode=function()end,setColor=function()end,
 draw=function()draws=draws+1 end,
}}
local C={_mapId='TEST',_grid={},_mapDef={midLayout={collAt=function()lookups=lookups+1;return 0 end}},
 inBounds=function(x,z)return x>=0 and z>=0 and x<80 and z<80 end,
 behaviorOn=function()return 0 end,isWaterOn=function()return water end}
local manifest={anims={}}
for i=2,5 do manifest.anims[i]={{'frame',i-2,1,i==4,i==5}}end
local host={collision=C,permissions={isWalkable=function()return true end,isLedge=function()return ledge end},
 isExposed=function()return not covered end,
 fieldEffects={manifestObject=function()return manifest end,loadSheet=function()
  nativeLoads=nativeLoads+1;return{image=nativeImage,frames=4,fw=16,fh=16}
 end}}
local scene={rootId='TEST',generation=1,project=function(_,x,z)
 projects=projects+1;return x,0,z
end}
local view={scene=scene,outdoor=true}
local make=assert(loadfile(root..'/compat/gen3/SnowSurface.lua'))
local M=make(host,lib)
local p={x=20,z=20}
local vp={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}
local function tick(count)
 for i=1,count do
  local before=projects;M.prepare(view,.1,p,false)
  check(projects-before<=20,'at most four cells / twenty projection queries per frame')
 end
end
state.intensity=0;tick(100)
check(lookups==0 and allocated==0,'dry start makes no mesh or terrain queries')
state.intensity=1;tick(1000)
local s=M.status(view)
check(s.depth>.99 and s.active and s.count==81,'snow accumulates across cached ground cells')
check(allocated==3225 and nativeLoads==0,'fixed subdivided mesh; no native footprint image loaded')
local oldLookups,oldProjects,oldUploads=lookups,projects,uploads
tick(1000)
for i=1,300 do check(M.draw(view,vp)==1,'left eye one call');check(M.draw(view,vp)==1,'right eye one call')end
check(lookups==oldLookups and projects==oldProjects,'stable view has zero repeated terrain queries')
check(uploads==oldUploads,'stable view has zero uploads, including stereo redraws')
check(policy.hasOwner(),'active snow owns ground finish')
local player={cellX=20,cellY=20,prevCellX=20,prevCellY=20,targetX=21,targetY=20,moving=false,facing='right'}
for i=1,300 do check(not M.observePlayer(view,player),'standing still creates no tracks')end
player.moving=true
check(M.observePlayer(view,player),'actual native begin-step stamps departure tile')
check(not M.observePlayer(view,player),'same native step cannot stamp again')
local up=uploads
M.draw(view,vp);M.draw(view,vp)
check(uploads==up+1 and s.footprints==1,'one step upload reused by other eye')
check(recentVertices==50,'a new paired step uploads only fifty impression vertices, not the ground mesh')
local center
for _,tile in ipairs(s.tiles)do if tile.x==20 and tile.z==20 then center=tile end end
check(center and center.bits==0,'interior snow tiles join without rolled-down internal seams')
check(s.marks[1].dx==1 and s.marks[1].dz==0,'actual native facing rotates the boot pair')
player.prevCellX=21;player.targetX=22
check(M.observePlayer(view,player),'continuous native moving step observed')
player.prevCellX=22;player.targetX=23;player.biking=true
check(not M.observePlayer(view,player),'no boot prints while biking')
player.biking=false;player.surfing=true;player.prevCellX=23;player.targetX=24
check(not M.observePlayer(view,player),'no boot prints while surfing')
player.surfing=false;player.jumping=true;player.prevCellX=24;player.targetX=25
check(not M.observePlayer(view,player),'no boot prints during jump')
player.jumping=false
check(not M.step(view,{x=19,z=19,kind='walk',token='bad',grounded=false,facing='left'}),'airborne direct event rejected')
check(not M.step(view,{x=40,z=40,kind='walk',token='warp',grounded=true,facing='left'}),'teleport produces no trail')
-- A compact native walk in the loaded neighborhood, longer than the pool.
for i=1,100 do
 local x=20+i%2
 M.step(view,{x=x,z=20,kind='walk',token=i,grounded=true,facing='left'})
end
M.draw(view,vp)
check(s.footprints==24 and s.count==129,'footprints capped at 24; shared mesh max129 subdivided cards')
local first=s.marks[1].birth
tick(140);M.draw(view,vp)
check(s.footprints==0,'fresh snow refills tracks within bounded lifetime')
state.intensity=0;tick(500)
check(s.depth>0 and s.depth<1,'snow melts gradually after snowfall stops')
tick(2400)
check(not s.active and s.depth==0 and not policy.hasOwner(),'melted snow releases legacy owner')
state.intensity=1;tick(200)
scene.generation=2;water=true;tick(30)
check(not s.active and s.count==0,'water fails admission')
water=false;ledge=true;scene.generation=3;tick(30)
check(not s.active,'ledges fail admission')
ledge=false;covered=true;scene.generation=4;tick(30)
check(not s.active,'host shelter mask excludes covered ground')
covered=false;scene.generation=5;tick(30)
check(s.active,'safe ground resumes')
local off=lookups
M.prepare(view,.1,p,true)
check(not s.active and not policy.hasOwner(),'blocked transition disables snow and ownership')
view.outdoor=false;M.prepare(view,.1,p,false)
check(not s.active and lookups==off,'indoors does not scan')
view.outdoor=true;view.diveColor={};M.prepare(view,.1,p,false)
check(not s.active,'Dive suppressed')
view.diveColor=nil;enabled=false;M.prepare(view,.1,p,false)
check(s.depth==0 and not s.active,'weather off clears depth')
enabled=true;state.intensity=1;tick(200)
p.x=35;M.prepare(view,.1,p,false)
check(s.footprints==0,'teleport clears stale footprints')
check(not shader:find('sin(',1,true),'snow shader avoids trigonometry and per-fragment footprint loops')
local borrowed=false
nativeImage.release=function()borrowed=true end
M.release(view)
check(not view.snowSurface and not policy.hasOwner()and not borrowed,'release preserves borrowed native image')
-- Missing native art still renders cover, never invents a footprint asset.
host.fieldEffects=nil
local other={scene=scene,outdoor=true};M.prepare(other,.1,p,false)
for i=1,200 do M.prepare(other,.1,p,false)end
check(other.snowSurface.active and other.snowSurface.count>0,'snow renders when native footprint sheet is unavailable')
check(M.step(other,{x=35,z=20,grounded=true,kind='walk',token=1,facing='up'}),'original boot impressions do not depend on native square sprites')
M.release(other)
-- Exercise the exported combined adapter under both Gen 3 routing shapes.
love.timer={getTime=function()return 0 end}
local function noop()end
local function load(name,...)
 if name:find('Lightning') or name:find('SunMoon') then return {} end
 return assert(loadfile(root..'/'..name))(...)
end
local oldRequire=lib.require
lib.require=function(k)if k=='Quality' or k=='QuestRainSurface' then return {} end;return oldRequire(k)end
for _,rse in ipairs({false,true})do
 local mod={exports={},events={on=noop},find=noop,log={warn=noop,info=noop}}
 load('compat/gen3/Gen3Host.lua',mod,load,lib,{rse=rse})
 local api=mod.exports.gen3
 check(api.newWinter().depth==0)
 host.player=function()return p end
 local r=api.newWinterRenderer(host)
 local a,b={},{}
 scene.rootId='TEST';scene.rootKey='A';C._mapId=scene.rootId
 scene.queue={generation=scene.generation,get=function(_,k)return k=='A' and a or b end}
 local v={outdoor=true,scene=scene,fogFrame={drawRadius=35}}
 p.x=35;state.id='THUNDERSNOW'
 for i=1,230 do r.prepare(v,.1)end
 local s=r.status(v)
 check(s.active and s.depth>.50 and v.fogFrame.snowBed)
 check(r.step(v,{x=35,z=20,token=1,facing='right',grounded=true,kind='walk'}))
 check(r.draw(v,{vp=vp})==2 and r.draw(v,{vp=vp})==2)
 scene.softArrival={fromMapId='TEST',toMapId='NEXT',generation=scene.generation,
   sourceKey='A',key='B',record=b,shiftX=-10,shiftZ=0}
 scene.rootId='NEXT';scene.rootKey='B';C._mapId=scene.rootId
 C._grid={};p.x=25
 r.prepare(v,.1);r.draw(v,{vp=vp})
 check(v.snowFrame.crosses==1 and s.footprints==1 and s.dx==-10)
 scene.rootId='WARP';C._mapId='WARP';scene.softArrival=nil
 r.prepare(v,.1);r.draw(v,{vp=vp})
 check(s.footprints==0 and s.dx==0)
 r.release(v);check(not v.snowFrame and not v.fogFrame.snowBed and not policy.hasOwner())
end
print('PASS snow surface '..n..' checks; mock graphics; no GPU/headset performance claim')
