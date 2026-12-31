-- Raised outdoor snow in HGSS field coordinates. The host owns the
-- receiver test, camera, depth buffer, palette, fog and motion.
local floor,abs,min,max=math.floor,math.abs,math.min,math.max
local R,N,S=5,11,4
local V=(S+1)^2
local fmt={{"VertexPosition","float",3},{"SnowLift","float",2}}
local order,indices={},{}
for z=-R,R do for x=-R,R do
  order[#order+1]={x,z,x*x+z*z}
  local base=(#order-1)*V
  for j=0,S-1 do for i=0,S-1 do
    local a=base+j*(S+1)+i+1
    local k=#indices
    indices[k+1],indices[k+2],indices[k+3]=a,a+S+2,a+1
    indices[k+4],indices[k+5],indices[k+6]=a,a+S+1,a+S+2
  end end
end end
table.sort(order,function(a,b)return a[3]<b[3] end)
-- Two mirrored, tapered sneaker silhouettes per step. The extra index
-- range is empty when idle. Each sole has a narrow heel and rounded toe.
local groundVertices,groundIndices=N*N*V,#indices
local outline={{-.028,-.13},{-.044,-.10},{-.036,-.02},{-.059,.065},
               {-.046,.125},{-.012,.148},{.033,.13},{.052,.075},
               {.042,.015},{.036,-.096},{.022,-.13}}
local stride=#outline+1
for n=0,47 do
  local base=groundVertices+n*stride+1
  for i=1,#outline do
    local k=#indices
    indices[k+1],indices[k+2],indices[k+3]=base,base+i,base+i%#outline+1
  end
end
local function slot(x,z)return (z%N)*N+x%N+1 end
local function valid(x)return type(x)=="number" and abs(x)<1e7 end

return function(graphics)
  local g=graphics or love.graphics
  local s={samples=0,uploads=0,vertices=0,count=0,visible=false}
  local tiles,rows,dirty={},{},{}
  local x0,z0,matrix,revision,cursor,mesh,depth
  local marks,markIndex,firstChange,lastChange={},0
  local function clear()
    for i=1,N*N do
      local t=tiles[i]
      if t then
        if t.y then dirty[i]=true end
        t.x,t.z,t.y=nil,nil,nil
      end
    end
    x0,z0,cursor=nil,nil,1
    s.count,s.visible=0,false
  end
  local function tile(x,z)
    local t=tiles[slot(x,z)]
    if t and t.x==x and t.z==z and t.y then return t end
  end
  local function touch(x,z)
    for j=z-1,z+1 do for i=x-1,x+1 do
      if tile(i,j) then dirty[slot(i,j)]=true end
    end end
  end
  local function begin(x,z)
    if x0 and (abs(x-x0)>=N or abs(z-z0)>=N) then clear() end
    x0,z0,cursor=x,z,1
    for i=1,N*N do
      local t=tiles[i]
      if t and t.x and (abs(t.x-x)>R or abs(t.z-z)>R) then
        if t.y then
          touch(t.x,t.z)
          s.count=s.count-1
        end
        t.x,t.z,t.y=nil,nil,nil
      end
    end
  end
  local function adjacent(t,dx,dz)
    local a=tile(t.x+dx,t.z+dz)
    return a and abs(a.y-t.y)<.001 and a.scale
  end
  local function build(i)
    local t=tiles[i]
    t.version=(t.version or 0)+1
    local k=(i-1)*V
    if not t.y then
      for j=k+1,k+V do
        local r=rows[j]
        r[1],r[2],r[3],r[4],r[5]=0,0,0,0,0
      end
      return
    end
    local left,right=adjacent(t,-1,0),adjacent(t,1,0)
    local top,bottom=adjacent(t,0,-1),adjacent(t,0,1)
    local tl,tr=adjacent(t,-1,-1),adjacent(t,1,-1)
    local bl,br=adjacent(t,-1,1),adjacent(t,1,1)
    -- Shared corner weights avoid seams even where four materials meet.
    local q=t.scale
    local a=left and top and tl and (q+left+top+tl)*.25 or 0
    local b=right and top and tr and (q+right+top+tr)*.25 or 0
    local c=left and bottom and bl and (q+left+bottom+bl)*.25 or 0
    local d=right and bottom and br and (q+right+bottom+br)*.25 or 0
    for j=0,S do for h=0,S do
      k=k+1
      local r=rows[k]
      local x,z=t.x*16+h*4,t.z*16+j*4
      -- Sample a continuous surface in world space. At a cliff or an
      -- unconfirmed neighbor the outer row rolls down to the ground.
      local weight=q
      if h==0 then
        weight=j==0 and a or j==S and c or left and (q+left)*.5 or 0
      elseif h==S then
        weight=j==0 and b or j==S and d or right and (q+right)*.5 or 0
      elseif j==0 then weight=top and (q+top)*.5 or 0
      elseif j==S then weight=bottom and (q+bottom)*.5 or 0 end
      local u,v=x*.115+z*.061,z*.17-x*.031
      local lift=weight*(1.52+.34*math.sin(u)+.23*math.cos(v)+.09*math.sin(x*.38-z*.26))
      r[1],r[2],r[3],r[4]=x,t.y+.045,z,lift
      r[5]=weight==0 and .83 or .94+.035*math.cos(u)-.025*math.sin(v)
    end end
  end
  local function flush()
    if not next(dirty) then return end
    if not mesh then
      for i=1,groundVertices+48*stride do rows[i]={0,0,0,0,0} end
      mesh=g.newMesh(fmt,rows,"triangles","dynamic")
      mesh:setVertexMap(indices)
      mesh:setDrawRange(1,groundIndices)
    end
    local start
    for i=1,N*N+1 do
      if dirty[i] then
        build(i);dirty[i]=nil
        start=start or i
      elseif start then
        local first,n=(start-1)*V+1,(i-start)*V
        -- setVertices always reads from the beginning of its input.
        for j=1,n do s.batch[j]=rows[first+j-1] end
        mesh:setVertices(s.batch,first,n)
        s.uploads,s.vertices=s.uploads+1,s.vertices+n
        start=nil
      end
    end
  end
  s.batch={}
  local function height(x,z)
    local a,b=floor(x+.5),floor(z+.5)
    local t=tile(a,b)
    if not t then return end
    local u,v=(x-a+.5)*S,(z-b+.5)*S
    local i,j=floor(u),floor(v)
    local k=(slot(a,b)-1)*V+j*(S+1)+i+1
    local l,r=rows[k][4],rows[k+S+2][4]
    u,v=u-i,v-j
    local h=l*(1-max(u,v))+r*min(u,v)+abs(u-v)*rows[k+(u>v and 1 or S+1)][4]
    return t.y+.045,h
  end
  local function stamp(x,_,z,dx,dz,age,opacity)
    if not valid(x) or not valid(z) or x~=floor(x) or z~=floor(z) or markIndex>=24 then return end
    local t=tile(x,z)
    if not t then return end
    markIndex=markIndex+1
    local m=marks[markIndex] or {}
    marks[markIndex]=m
    local fade=floor(opacity*16+.5)
    -- Both soles fit inside this cell. Rebuilding a distant edge cannot
    -- change their height. Depth still animates on the GPU for both eyes.
    if m.version==t.version and m.x==x and m.z==z and m.dx==dx and m.dz==dz and m.fade==fade then return end
    firstChange,lastChange=firstChange or markIndex,markIndex
    m.version=t.version
    m.x,m.z,m.dx,m.dz,m.fade=x,z,dx,dz,fade
    local k=groundVertices+(markIndex-1)*2*stride
    for side=-1,1,2 do
      for i=0,#outline do
        local edge=outline[i]
        local u=side*(.104+(edge and edge[1] or 0))
        local v=.09*side+(edge and edge[2] or 0)
        local px,pz=x+dx*v-dz*u,z+dz*v+dx*u
        local base,lift=height(px,pz)
        k=k+1
        local row=rows[k]
        row[1],row[2],row[3],row[4]=px*16+8,base+.055,pz*16+8,lift
        row[5]=.94-fade*(i==0 and .029 or .020)
      end
    end
  end
  local function tracks(w)
    markIndex,firstChange=0,nil
    if w then w.footprints(stamp) end
    if firstChange then
      local offset=groundVertices+(firstChange-1)*2*stride
      local n=(lastChange-firstChange+1)*2*stride
      for j=1,n do s.batch[j]=rows[offset+j] end
      mesh:setVertices(s.batch,offset+1,n)
      s.uploads,s.vertices=s.uploads+1,s.vertices+n
    end
    if markIndex~=s.tracks then
      mesh:setDrawRange(1,groundIndices+markIndex*6*#outline)
    end
    s.tracks=markIndex
  end
  function s.prepare(frame,p,sample,w)
    depth=valid(frame.depth) and min(1,max(0,frame.depth)) or 0
    s.visible=false
    if frame.enabled==false or not frame.outdoor or not frame.mapId then clear();return 0 end
    if depth<=.005 or frame.blocked or not p or not valid(p.x) or not valid(p.z) then return 0 end
    local id=frame.matrix or frame.mapId
    if matrix~=id or revision~=frame.revision then clear();matrix,revision=id,frame.revision end
    local x,z=floor(p.x+.5),floor(p.z+.5)
    -- Keep a one-tile margin for reversals. The outer edge stays at
    -- least four tiles from the walker. Shift by only the excess.
    if not x0 then begin(x,z)
    elseif abs(x-x0)>1 or abs(z-z0)>1 then
      begin(max(x-1,min(x0,x+1)),max(z-1,min(z0,z+1)))
    end
    if cursor<=#order then
      local budget=12
      while budget>0 and cursor<=#order do
        local o=order[cursor]
        cursor=cursor+1
        local a,b=x0+o[1],z0+o[2]
        local i=slot(a,b)
        local t=tiles[i] or {}
        tiles[i]=t
        if t.x~=a or t.z~=b then
          local y,scale=sample(a,b)
          t.scale=valid(scale) and min(1,max(.1,scale)) or 1
          t.x,t.z,t.y=a,b,valid(y) and y or nil
          if t.y then s.count=s.count+1;touch(a,b) end
          s.samples=s.samples+1
          budget=budget-1
        end
      end
      flush()
    end
    s.visible=s.count>0
    if s.visible then tracks(w) end
    return s.count
  end
  -- Return the exact triangle height in native model units at a fractional
  -- tile coordinate. Footprints follow the same diagonal as the index map.
  function s.heightAt(x,z)
    if not s.visible then return end
    local base,lift=height(x,z)
    if base then return base+lift*depth end
  end
  function s.draw()
    if not s.visible then return 0 end
    g.draw(mesh)
    return 1
  end
  function s.release()
    clear()
    if mesh then mesh:release();mesh=nil end
    tiles,rows,dirty,s.batch,marks={},{},{},{},{}
    s.tracks=0
  end
  return s
end
