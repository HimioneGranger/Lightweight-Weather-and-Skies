-- The weather mod owns precipitation. Accumulation follows its live snow channel.
local host,Ground,Objects=...
local M={}
-- The renderer verifies the native connection, inverse origin and published
-- destination before setting softArrival. Track its translation once per view.
local function snowFrame(view,p,blocked)
 local sc=view.scene
 local f=view.snowFrame or {dx=0,dz=0,offset={0,0},epoch=0,crosses=0}
 view.snowFrame=f
 f.moved=false
 if blocked or not sc or not p then f.root=nil;return end
 local root=sc.rootId
 if f.root~=root or f.scene~=sc or f.gen~=sc.generation then
  local a=sc.softArrival
  -- Initial streaming can advance a full tile plus a fraction of a
  -- walking step between rendered poses. Native connection proof above
  -- is still mandatory, and a multi-cell jump is never a soft crossing.
  local safe=f.root and f.key and a and a.key and a.record and type(a.shiftX)=="number" and type(a.shiftZ)=="number" and sc.queue and sc.queue.get and f.scene==sc and f.gen==sc.generation and
   a.fromMapId==f.root and a.toMapId==root and a.generation==f.gen and
   a.key==sc.rootKey and a.sourceKey==f.key and sc.queue:get(a.key)==a.record and
   sc.queue:get(f.key)==f.record and f.record and sc.queue.generation==f.gen and
   math.abs(p.x-a.shiftX-f.px)+math.abs(p.z-a.shiftZ-f.pz)<=1.5
  if safe then
   f.dx,f.dz=f.dx+a.shiftX,f.dz+a.shiftZ
   f.moved=true;f.crosses=f.crosses+1
  else
   f.dx,f.dz=0,0;f.epoch=f.epoch+1
  end
  f.offset[1],f.offset[2]=f.dx,f.dz
  f.scene,f.gen,f.root=sc,sc.generation,root
 end
 f.px,f.pz=p.x,p.z
 if f.key~=sc.rootKey or f.moved or not f.record then
  f.key=sc.rootKey
  f.record=sc.queue and sc.queue.get and f.key and sc.queue:get(f.key)
 end
end

M.capture=Objects.capture
M.bird=Objects.bird
M.step=Ground.step
M.status=Ground.status
function M.preload(view)
 Ground.preload(view)
 Objects.preload(view)
end
function M.prepare(view,dt,opts)
 local p=host.player()
 opts=opts or {}
 local blocked=not p or not view.scene or not view.outdoor or opts.battle or opts.mr or opts.transition or view.diveColor
 snowFrame(view,p,blocked)
 Ground.prepare(view,dt,p,blocked)
 if not blocked and host.nativePlayer then Ground.observePlayer(view,host.nativePlayer()) end
 local ground=Ground.status(view)
 local state=view.winterState or {mode=2,revision=1}
 view.winterState=state
 state.mode=opts.mode or 2
 state.revision=opts.revision or 1
 state.blocked=blocked or ground.error~=nil or host.collision._mapId~=view.scene.rootId
 state.amount=not state.blocked and ground.depth or 0
 -- Compute once for both eyes. The same world-space curve applies to
 -- all resident land, regardless of which map owns a tree or a sign.
 local f=view.fogFrame
 if f then
  f.snowBed=nil
  if state.amount>.001 then
   local weather=view.snowSurface.state
   local intensity=weather and weather.channel('snow') or 0
   local target=math.min(1,math.max(0,(intensity-.3)/.7))
   local t=state.reach
   local step=math.min(.1,dt or 0)*.52
   if not t then t=target
   elseif t<target then t=math.min(target,t+step)
   elseif intensity>.01 then t=math.max(target,t-step)end
   state.reach=t
   local limit=math.min(96,math.max(9,f.drawRadius or view.farCells or 24))
   local stop=9+(limit-9)*t
   local start=4.2+(limit*.65-4.2)*t
   local bed=state.bed or {}
   state.bed=bed
   bed[1]=math.min(.988,state.amount*1.22)
   bed[2],bed[3]=start*start,stop*stop
   f.snowBed=bed
  elseif not blocked then state.reach=nil end
 end
 return ground,Objects.prepare(view,state,dt)
end
local graphics=love.graphics
local function snowPass(view,s,env)
 graphics.setDepthMode('lequal',true)
 graphics.setMeshCullMode('none')
 graphics.setBlendMode('alpha','alphamultiply')
 graphics.setColor(1,1,1,1)
 local n=Ground.drawInPass(view,env.vp)
 return n+Objects.drawInPass(view,s,env)
end
function M.draw(view,env)
 local s=view.winterState
 if not s or s.blocked or s.amount<.005 then return 0 end
 -- Save and restore scene state just once, including error paths.
 graphics.push('all')
 local ok,n=pcall(snowPass,view,s,env)
 graphics.pop()
 if not ok then error(n,0)end
 return n
end
function M.release(view)
 view.snowFrame=nil
 view.winterState=nil
 if view.fogFrame then view.fogFrame.snowBed=nil end
 if Ground then Ground.release(view)end
 Objects.dispose(view)
end
return M
