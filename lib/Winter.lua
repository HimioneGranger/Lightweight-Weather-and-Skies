-- Session-local winter simulation. All positions are in host cells.
-- Native movement and terrain changes remain with the host.
local floor, min, max = math.floor, math.min, math.max
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<1e8 end
local function cell(n) return finite(n) and n==floor(n) end
local function clamp(x) return finite(x) and min(1,max(0,x)) or 0 end
local directions={up={0,-1},down={0,1},left={-1,0},right={1,0}}
local heights={roof=.7,tree=.58,sign=.4,fence=.32,ground=.48}
local function valid(e)
  return type(e)=="table" and e.token~=nil and finite(e.x) and finite(e.y) and finite(e.z)
end

-- Visit at most 256 cells per call. Each water component must have an
-- unbroken boundary of explicitly safe shores. Unknown cells veto the pond.
local function survey(s,host)
  local w,h=s.width,s.height
  for _=1,256 do
    if s.fill then
      local k=s.queue[s.fill]
      if not k then s.fill=nil;s.head=1;s.tail=0
      else
        if s.good then s.mask[k]=true;s.count=s.count+1 end
        s.queue[s.fill]=nil;s.fill=s.fill+1
      end
    elseif s.head<=s.tail then
      local k=s.queue[s.head]
      s.head=s.head+1
      local x,z=k%w,floor(k/w)
      if x==0 or z==0 or x==w-1 or z==h-1 then s.good=false end
      for i=1,4 do
        local dx=i==1 and -1 or i==2 and 1 or 0
        local dz=i==3 and -1 or i==4 and 1 or 0
        local a,b=x+dx,z+dz
        if a>=0 and a<w and b>=0 and b<h then
          local n=b*w+a
          if not s.visited[n] then
            local kind=host.classify(a,b)
            if kind=="water" then
              s.visited[n]=true;s.tail=s.tail+1;s.queue[s.tail]=n
            elseif kind~="shore" then s.good=false end
          end
        end
      end
      if s.head>s.tail then s.fill=1 end
    elseif s.cursor<w*h then
      local k=s.cursor;s.cursor=k+1
      if not s.visited[k] and host.classify(k%w,floor(k/w))=="water" then
        s.visited[k]=true;s.queue[1]=k;s.tail=1;s.good=true
      end
    else
      s.done=true;s.queue=nil;s.visited=nil
      return
    end
  end
end

return function()
  local w={depth=0,active=false}
  local marks,flakes={},{}
  local nextMark,nextFlake,clock=0,0,0
  local stepToken,birdToken,updateToken,map,snow
  local iceHost,scan,frozen
  local function clearTrails()
    for _,m in ipairs(marks) do m.live=false end
    for _,f in ipairs(flakes) do f.live=false end
    stepToken,birdToken=nil,nil
  end
  local function thaw()
    if frozen and iceHost.setIce(nil,frozen.width,frozen.height,frozen.map)~=true then
      return false
    end
    frozen=nil
    return true
  end
  function w.reset()
    if not thaw() then return false end
    clearTrails()
    w.depth,w.active=0,false
    clock,snow,updateToken,map,scan=0,0,nil,nil,nil
    return true
  end
  function w.update(dt,frame)
    if frame.token~=nil and frame.token==updateToken and frame.mapId==map then return w.depth end
    updateToken=frame.token
    if map~=frame.mapId then
      if map and frame.mapId and not frame.blocked and finite(frame.dx) and finite(frame.dz) then
        for _,m in ipairs(marks) do
          if m.live then m.x,m.z=m.x+frame.dx,m.z+frame.dz end
        end
        for _,f in ipairs(flakes) do f.live=false end
      else clearTrails() end
      map,scan=frame.mapId,nil
    end
    w.active=false
    if frame.enabled==false then
      w.depth=0;clearTrails()
      return 0
    end
    if not map or not frame.outdoor or frame.blocked then return w.depth end
    dt=min(.1,clamp(dt))
    clock=clock+dt
    snow=clamp(frame.snow)
    local fast=frame.weather=="BLIZZARD" or frame.weather=="THUNDERSNOW"
    -- Use the existing raised surface as the single source of depth when supplied.
    w.depth=finite(frame.depth) and clamp(frame.depth) or clamp(w.depth+dt*(snow>.015 and snow/(fast and 45 or 90) or -1/240))
    w.active=w.depth>.005
    if not w.active then
      if nextMark>0 or nextFlake>0 then clearTrails();nextMark,nextFlake=0,0 end
      return w.depth
    end
    for _,m in ipairs(marks) do
      if m.live then
        m.fill=m.fill+dt/(32-20*snow)
        if m.fill>=1 then m.live=false end
      end
    end
    for _,f in ipairs(flakes) do
      if f.live and clock-f.birth>=f.life then f.live=false end
    end
    return w.depth
  end
  function w.step(e)
    if not w.active or w.depth<.08 or not valid(e) or e.grounded~=true or
       (e.kind~="walk" and e.kind~="run") or e.token==stepToken or
       e.surfing or e.biking or e.jumping or e.onIce then return false end
    local dir=directions[e.facing]
    if not dir then return false end
    stepToken=e.token
    nextMark=nextMark%24+1
    local m=marks[nextMark] or {}
    marks[nextMark]=m
    m.x,m.y,m.z,m.dx,m.dz=e.x,e.y,e.z,dir[1],dir[2]
    m.birth,m.fill,m.live=clock,0,true
    return true
  end
  function w.footprints(emit)
    local n=0
    if w.active then
      for _,m in ipairs(marks) do
        if m.live then
          emit(m.x,m.y,m.z,m.dx,m.dz,clock-m.birth,min(1,(1-m.fill)*3,w.depth/.08))
          n=n+1
        end
      end
    end
    return n
  end
  function w.bird(e)
    if not w.active or w.depth<.38 or not valid(e) or birdToken==e.token or
       not heights[e.source] or e.covered==false then return false end
    local ground=e.source=="ground"
    if e.action~="takeoff" and (ground or e.action~="land") then return false end
    birdToken=e.token
    local dx=finite(e.dx) and e.dx or 0
    local dz=finite(e.dz) and e.dz or 0
    local force=e.action=="land" and .72 or 1
    for i=1,12 do
      nextFlake=nextFlake%36+1
      local p=flakes[nextFlake] or {}
      flakes[nextFlake]=p
      local angle=i*2.39996+clock
      local v=.18+.47*((i*7)%13)/12
      p.x,p.y,p.z=e.x,e.y,e.z
      p.vx,p.vz=force*(dx*.44+math.cos(angle)*v),force*(dz*.44+math.sin(angle)*v)
      p.up=force*heights[e.source]*(1+v*2)
      p.life=ground and p.up/2.4 or .57+.45*v
      p.radius,p.birth,p.live,p.source=(.021+.046*v)*w.depth,clock,true,e.source
    end
    return true
  end
  function w.particles(emit)
    local n=0
    if w.active then
      for _,p in ipairs(flakes) do
        if p.live then
          local t=clock-p.birth
          emit(p.x+t*p.vx,p.y+t*(p.up-2.4*t),p.z+t*p.vz,p.radius,1-t/p.life,p.source)
          n=n+1
        end
      end
    end
    return n
  end
  function w.bindIce(host)
    if host and (type(host)~="table" or type(host.classify)~="function" or type(host.setIce)~="function") then return false end
    if not thaw() then return false end
    iceHost,scan=host,nil
    return true
  end
  local function contains(s,x,z)
    return cell(x) and cell(z) and x>=0 and z>=0 and x<s.width and z<s.height and s.mask[z*s.width+x]
  end
  function w.ice(frame,p)
    if not iceHost then return false,"unsupported" end
    local width,height=frame.width,frame.height
    local safe=p and not (p.surfing or p.surfHopping or p.dismounting or p.underwater)
    local eligible=safe and map and map==frame.mapId and frame.outdoor and not frame.blocked
      and frame.enabled~=false and cell(width) and cell(height) and width>=3 and height>=3
      and width*height<=65536 and cell(p.x) and cell(p.z)
      and p.x>=0 and p.x<width and p.z>=0 and p.z<height
    local cold=eligible and w.active and (w.depth>=.5 or (frozen and w.depth>=.35))
    if frozen then
      local same=frozen.map==frame.mapId
      if same and (not p or not cell(p.x) or not cell(p.z)) then return true,"awaiting position" end
      if same and (contains(frozen,p.x,p.z) or contains(frozen,p.targetX,p.targetZ)) then
        return true,"occupied"
      end
      if cold and same and frozen.revision==frame.revision and frozen.width==width and frozen.height==height then
        return true,"frozen"
      end
      if not thaw() then return true,"thaw deferred" end
    end
    if not cold or w.depth<.5 then return false,"open" end
    if not scan or scan.map~=map or scan.revision~=frame.revision or
       scan.width~=width or scan.height~=height then
      scan={map=map,revision=frame.revision,width=width,height=height,
            visited={},mask={},count=0,cursor=0,queue={},head=1,tail=0}
    end
    if not scan.done then survey(scan,iceHost) end
    if not scan.done then return false,"scanning" end
    if scan.count==0 then return false,"no ponds" end
    if contains(scan,p.x,p.z) or contains(scan,p.targetX,p.targetZ) then return false,"water occupied" end
    if iceHost.setIce(scan.mask,width,height,map)~=true then return false,"declined" end
    frozen=scan
    return true,"frozen"
  end
  return w
end
