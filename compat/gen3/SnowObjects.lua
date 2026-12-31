-- Cached additive snow on renderer-owned surfaces. Source meshes and textures are borrowed.
local host,findMod=...
local g=love.graphics
local M={}
local stationary={epoch=0,dx=0,dz=0,offset={0,0}}
-- Called before semantic model tags are flattened into terrain pages.
-- Only the upward face of a native standing mask. The same tags survive
-- NativePrecache. Keep a single upper envelope per x column and depth
-- plane. Never change the source triangles used for labels or terrain.
local function signPixel(surfaces,t)
 local a,b,c=t[1],t[2],t[3]
 -- First triangle of the emitted pixel pair, never the other diagonal.
 if a[2]~=b[2] or a[2]~=c[2] or a[3]~=b[3] or b[1]-a[1]~=1 or c[3]<=a[3] then return end
 local col=math.floor(a[1]/16)
 local key=surfaces.board..'/'..col..'/'..a[3]
 local group=surfaces[key]
 if not group then
  group={x=col*16,high=-math.huge,board=surfaces.board}
  surfaces[key]=group;surfaces[#surfaces+1]=group
 end
 local i=a[1]-group.x+1
 local prior=group[i]
 if not prior or prior[1][2]<a[2] then group[i]=t;group.high=math.max(group.high,a[2])end
end
local function signCaps(tris,surfaces,ox,oy,oz,width,height)
 local best,widest,board
 for _,group in ipairs(surfaces)do
  local i=1
  if board~=group.board then board=group.board;best,widest=nil,nil end
  while i<=16 do
   local t=group[i]
   if not t then i=i+1 else
    local a,b,c=t[1],t[2],t[3]
    local j=i
    while j<16 do
     local nextPixel=group[j+1]
     if not nextPixel or nextPixel[1][2]~=a[2] or nextPixel[3][3]~=c[3]
       or nextPixel[1][4]~=group[j][2][4] or nextPixel[1][5]~=a[5] then break end
     j=j+1
    end
    local right=group[j][2]
    local top=oy+a[2]/16
    local run=j-i+1
    local seat
    if group.high==a[2] and run>=3 and (not best or top>best.y or top==best.y and run>widest)then
     if best then best.chosen=false end
     seat={x=ox+(a[1]+right[1])/32,y=top,z=oz+(a[3]+c[3])/32,chosen=true}
     best,widest=seat,run
    end
    -- Four small quads per continuous strip. The center vertex doubles
    -- as the exact perch support. Do not borrow the refinement allowance
    -- from roofs or rails, or create a new draw for each sign.
    local pts={}
    for row=0,2 do for col=0,2 do
     local x=ox+(a[1]+run*col*.5)/16
     local z=oz+(a[3]+(c[3]-a[3])*row*.5)/16
     local u=(a[4]+(right[4]-a[4])*col*.5)/width
     local v=(a[5]+(c[5]-a[5])*row*.5)/height
     pts[#pts+1]={x,top,z,u,v}
    end end
    local strip={x=pts[5][1],z=pts[5][3],rx=run/32,rz=(c[3]-a[3])/32}
    for _,k in ipairs({1,2,4,5})do
     tris[#tris+1]={pts[k],pts[k+1],pts[k+4],{0,1,0},[6]='sign-top',strip=strip,seat=k==1 and seat or nil}
     tris[#tris+1]={pts[k],pts[k+4],pts[k+3],{0,1,0},[6]='sign-top',strip=strip}
    end
    i=j+1
   end
  end
 end
end
function M.capture(model,kind,datum,texture)
 local object=kind=='building'or kind=='building-complement'or kind=='tree'or kind=='fallarbor-tree'
 if model.acceptedTreeAttributes then return end -- camera-facing cards need a facing-aware receiver
 local width,height=texture:getDimensions();local ox,oz=unpack(model.origin or{0,0})
 local tris={}
 local rails,signs
 for _,t in ipairs(model.tris or{})do
  local tag=t[5]
  if (tag=='sign-face-5' or tag=='sign-crown') and not object then
   signs=signs or {board=0}
   if tag=='sign-crown' then signs.board=signs.board+1 end
   signPixel(signs,t)
  end
  local railTop=tag=='fence-rail' and t[4]==1
  if tag=='blue-rail' and t[4]==1 and t[1][2]==t[2][2] and t[1][2]==t[3][2] then
   local a,b,c=t[1],t[2],t[3]
   local dx=math.max(a[1],b[1],c[1])-math.min(a[1],b[1],c[1])
   local dz=math.max(a[3],b[3],c[3])-math.min(a[3],b[3],c[3])
   if math.abs(math.min(dx,dz)-1.85)<.002 then
    rails=rails or {}
    local key=math.min(a[1],b[1],c[1])..'/'..math.min(a[3],b[3],c[3])..'/'..dx..'/'..dz
    local high=rails[key]
    if not high or high<a[2] then rails[key]=a[2] end
    railTop=key
   end
  end
  if object or tag=='fence-cap'or railTop or tag=='stake-end' or (tag=='blue-post' and t[1][2]==t[2][2] and t[2][2]==t[3][2])then
   local a,b,c={},{},{}
   for j,p in ipairs({t[1],t[2],t[3]})do
    local r=j==1 and a or j==2 and b or c
    r[1],r[2],r[3]=ox+p[1]/16,(datum or 0)+p[2]/16,oz+p[3]/16
    r[4],r[5]=p[4]/width,p[5]/height
   end
   local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
   local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
   local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
   local length=math.sqrt(nx*nx+ny*ny+nz*nz)
   if length>.000001 and math.abs(ny)/length>.45 then
    local sign=ny<0 and -1 or 1
    tris[#tris+1]={a,b,c,{nx/length*sign,ny/length*sign,nz/length*sign},[6]=not object and tag or nil,railKey=tag=='blue-rail' and railTop or nil}
   end
  end
 end
 if rails then
  local keep=0
  for i=1,#tris do
   local t=tris[i]
   if not t.railKey or t[1][2]==(datum or 0)+rails[t.railKey]/16 then
    keep=keep+1;tris[keep]=t;t.railKey=nil
   end
  end
  for i=#tris,keep+1,-1 do tris[i]=nil end
 end
 if signs then signCaps(tris,signs,ox,datum or 0,oz,width,height)end
 if #tris>0 then return {triangles=tris,texture=texture,kind=kind}end
end
-- One static upload per texture for both eyes. Negative light marks a
-- shaped surface. The vertex shader restores its magnitude and uses
-- the baked lift to start collecting snow on deeper patches first.
local format={{'VertexPosition','float',3},{'VertexTexCoord','float',2},{'SnowFace','float',2}}
local vertex=[[
uniform mat4 vp;
uniform highp vec2 snowShift;
uniform vec2 snowCap;
attribute vec2 SnowFace;
varying highp vec4 snowXZLight;
vec4 position(mat4 unused,vec4 p){
 float depth=snowCap.y;
 if(SnowFace.y<0. && snowCap.x>.01){
  float start=clamp(.53-.29*abs(SnowFace.x),.015,.48);
  depth=max(0.,(depth-start)/(1.-start));
 }
 p.y+=.003+max(SnowFace.x,0.)*snowCap.x*depth;
 float coat=(SnowFace.y<0. && snowCap.x>.01) ? 7.*depth : depth;
 snowXZLight=vec4(p.xz,abs(SnowFace.y),coat);
 p.xz+=snowShift;
 return vp*p;
}
]]
local pixel=[[
varying highp vec4 snowXZLight;
uniform vec4 snowFog;
uniform vec3 snowFogColor;
uniform vec2 snowCenter;
uniform highp vec4 snowWindow;
uniform vec3 capMul;
uniform vec3 capAdd;
vec4 effect(vec4 color,Image atlas,vec2 uv,vec2 screen){
 float dist=length(snowXZLight.xy-snowWindow.xy);
 float coverage=min(1.,snowXZLight.w)*(1.-smoothstep(snowWindow.z-3.5,snowWindow.z,dist));
 if(coverage<.006 || Texel(atlas,uv).a<.5)discard;
 vec3 rgb=vec3(.94,.97,1.)*snowXZLight.z*capMul+capAdd;
 float fog=clamp((length(snowXZLight.xy-snowCenter)-snowFog.x)/max(.01,snowFog.y-snowFog.x),0.,1.);
 return vec4(mix(rgb,snowFogColor,fog*snowFog.z),coverage)*color;
}
]]
local function release(s)
 if s.pendingMesh then s.pendingMesh:release();s.pendingMesh=nil end
 for _,b in ipairs(s.batches or{})do if b.mesh then b.mesh:release()end end
 s.batches={};s.work=nil
end
M.release=release
local function sourceList(view,cx,cz)
 local out={};local scene=view.scene
 local function add(mesh,ox,oy,oz,first,count,kind)
  if mesh and mesh.getVertexCount and mesh.typeOf and mesh:typeOf('Mesh')then
   out[#out+1]={mesh=mesh,ox=ox or 0,oy=oy or 0,oz=oz or 0,first=first,count=count,kind=kind}
  end
 end
 for _,entry in ipairs(scene.visible or{})do
  if entry.scene and entry.instance then
   local ox,oz=entry.instance.originX-(view.snowFrame or stationary).dx,entry.instance.originZ-(view.snowFrame or stationary).dz
   local bounds=entry.scene.query and entry.scene.query.layout
   local near=not bounds or cx+12>=ox and cz+12>=oz and cx-12<=ox+bounds.w and cz-12<=oz+bounds.h
   local uploaded={}
   -- Use the final uploaded roof pages directly, before the first build.
   if near then
    for _,obj in ipairs(entry.scene.meshes or{})do
     local b=obj.bounds
     if (obj.kind=='building'or obj.kind=='building-complement') and
        (not b or not b[6] or b[1]+ox<cx+12 and b[4]+ox>cx-12 and b[3]+oz<cz+12 and b[6]+oz>cz-12)then
      local d=obj.modelOffset or{0,0,0}
      local before=#out
      add(obj.sharedMesh or obj.mesh or obj.page,ox+d[1],d[2],oz+d[3],obj.firstIndex,obj.indexCount,'building')
      if #out>before then uploaded[obj.kind]=true end
     end
    end
   end
   -- Some hosts publish only semantic receivers. Prefer final roof
   -- pages when present so the same faces are never drawn twice.
   for _,obj in ipairs(entry.scene.snowProbeReceivers or{})do
    if near and not uploaded[obj.kind] then
     out[#out+1]={triangles=obj.triangles,texture=obj.texture,ox=ox,oy=0,oz=oz,kind=obj.kind}
    end
   end
   local function forestSources(forest)
    if view.instancedCrownSnow and forest and forest.detail then return end
    if forest and forest.templates then
     for _,p in ipairs(forest.positions or{})do
      if math.abs(p[1]+ox-cx)<12 and math.abs(p[3]+oz-cz)<12 then
       local template=forest.templates.near
       add(template and template.mesh,ox+p[1],p[2],oz+p[3],nil,nil,'tree')
      end
     end
    end
    for _,r in ipairs(forest and forest.groups or{})do forestSources(r)end
   end
   forestSources(entry.scene.forestRecord)
  else
   local rec=entry
   local frame=view.snowFrame or stationary
   local ox,oz=(rec.ox or 0)-frame.dx,(rec.oz or 0)-frame.dz
   for _,obj in ipairs(rec.snowProbeReceivers or{})do
    out[#out+1]={triangles=obj.triangles,texture=obj.texture,ox=ox,oy=0,oz=oz,kind=obj.kind}
   end
   -- Kanto tree ownership is explicit; never guess roofs/fences from terrain normals.
   for _,bucket in ipairs(rec.frVoxelTrees or{})do
    local template=bucket.near
    for _,p in ipairs(bucket.offsets or{})do
     if math.abs(p[1]+ox-cx)<12 and math.abs(p[3]+oz-cz)<12 then
      for _,mesh in pairs(template and template.layers or{})do add(mesh,ox+p[1],p[2],oz+p[3],nil,nil,'tree')end
     end
    end
   end
  end
 end
 for _,r in ipairs(out)do
  r.snowDistance=(r.kind=='tree'and r.mesh)and((r.ox-cx)^2+(r.oz-cz)^2)or -100000
 end
 table.sort(out,function(a,b)return a.snowDistance<b.snowDistance end)
 return out
end
-- Cache complete, immutable uploads only. Player position, brightness and
-- cap depth remain live uniforms. Host revision covers edits in place.
local fields={'cx','cz','batches','candidateVertices','receiverVertices','indexCount',
 'scanned','reused','incomplete','maps','roofTriangles','limited','radius','ready','sources','roof','signSeats'}
local function transfer(dst,src)
 for _,k in ipairs(fields)do dst[k]=src[k]end
 src.batches={};src.sources=nil
end
local function evict(owner,i)
 local saved=table.remove(owner.recent,i)
 owner.cacheBytes=owner.cacheBytes-saved.bytes
 return saved
end
local function retain(owner,s)
 if not s.ready or s.incomplete or not s.sources or #s.batches==0 or #s.batches>64 then
  release(s);s.sources=nil;return
 end
 -- 7 floats per vertex, conservative 32-bit indices. At most two
 -- inactive windows. No staging arrays or coroutines in retained entries.
 local bytes=s.receiverVertices*28+s.indexCount*4
 if bytes>4194304 then release(s);s.sources=nil;return end
 owner.recent=owner.recent or{}
 owner.cacheBytes=owner.cacheBytes or 0
 while #owner.recent>=2 or owner.cacheBytes+bytes>4194304 do
  release(evict(owner,1))
 end
 local saved={bytes=bytes}
 transfer(saved,s)
 owner.recent[#owner.recent+1]=saved
 owner.cacheBytes=owner.cacheBytes+bytes
end
local function same(a,b)
 if #a~=#b then return false end
 for i,x in ipairs(a)do
  local y=b[i]
  if x.mesh~=y.mesh or x.triangles~=y.triangles or x.texture~=y.texture or
     x.ox~=y.ox or x.oy~=y.oy or x.oz~=y.oz or x.kind~=y.kind or
     x.first~=y.first or x.count~=y.count then return false end
 end
 return true
end
-- Keep only the last completed scan of static tree instances. Re-evaluate
-- clipping, occlusion, seams, and indices against the current window.
-- A clipped axis must keep the same center. Otherwise the entire mesh
-- must fit both the original and new clipping intervals on that axis.
local function fits(old,center,lo,hi)
 return old==center or (math.max(old,center)-lo<12 and hi-math.min(old,center)<12)
end
-- CleanScene can distinguish an unloaded neighbor from open space outside
-- the map. Reuse a missing height only while the same maps are resident.
local function residency(scene,frame)
 if type(scene.instances)~='table' or type(scene.queue)~='table' or type(scene.queue.get)~='function' then return end
 local rows={}
 for i,inst in ipairs(scene.instances)do
  if not inst.key then return end
  local rec=scene.queue:get(inst.key)
  local query=rec and rec.query
  if rec and not query then return end
  rows[i]={inst.key,inst.originX-frame.dx,inst.originZ-frame.dz,rec,query and query.project,query and query.base}
 end
 return rows
end
local function sameMaps(a,b)
 if not a or not b or #a~=#b then return false end
 for i,u in ipairs(a)do
  local v=b[i]
  for j=1,6 do if u[j]~=v[j]then return false end end
 end
 return true
end
-- Add shape only after occlusion. Split the longest projected edges
-- first, so adjoining faces share the same edge samples across UV seams.
local function powder(top,count,allowance)
 local posts={}
 local function root(v)
  while v.parent do
   local parent=v.parent
   if parent.parent then v.parent=parent.parent end
   v=parent
  end
  return v
 end
 -- The renderer supplies clipped stake tops, pickets and narrow rails.
 -- Collect the footprint of each connected cap from its actual vertices.
 local function join(p,group)
  local x,y,z=p[1],p[2],p[3]
  local column=posts[x] or {};posts[x]=column
  local row=column[z] or {};column[z]=row
  local old=row[y]
  if old then
   old=root(old)
   if not group or group==old then return old end
   old.parent=group;group.faces=group.faces+old.faces
   group.x0=math.min(group.x0,old.x0);group.x1=math.max(group.x1,old.x1)
   group.z0=math.min(group.z0,old.z0);group.z1=math.max(group.z1,old.z1)
  elseif group then
   group.x0=math.min(group.x0,x);group.x1=math.max(group.x1,x)
   group.z0=math.min(group.z0,z);group.z1=math.max(group.z1,z)
  else
   group={x0=x,x1=x,z0=z,z1=z,faces=0}
  end
  row[y]=group
  return group
 end
 for i=1,count do
  local t=top[i]
  if t[7]=='post' then
   local group=join(t[3],join(t[2],join(t[1])))
   group.faces=group.faces+1;t[7]=group
   group.style=t.style
   group.rail=t.style=='blue-rail' or t.style=='fence-rail'
  end
  if i%128==0 then coroutine.yield()end
 end
 local function shape(p,cap)
  if p[9]then return end
  local x,z=p[1],p[3]
  if cap=='roof'then
   local a=math.sin(x*2.65+z*1.16)
   local b=math.sin(z*4.4-x*.95)
   local c=math.sin(5.7*x+z*2.8)
   p[9]=1.23+.32*a+.25*b+.16*c
   p[11]=1.05+.075*a+.062*b+.060*c
  else
   local u=(2*x-cap.x0-cap.x1)/math.max(.01,cap.x1-cap.x0)
   local v=(2*z-cap.z0-cap.z1)/math.max(.01,cap.z1-cap.z0)
   local wave=math.sin(4.5*x+z*3.1)
   local bulge=math.sqrt(math.max(0,1-.78*math.max(u*u,v*v)-.12*math.min(u*u,v*v)))
   if cap.style=='fence-cap' or cap.style=='blue-post' then
    -- The native picket already has bevels. Keep a broad, low crown.
    p[9]=.80+.115*wave-.105*(u*u+v*v)
    p[11]=1.09-.06*(u*u+v*v)-.04*u+.045*v
   elseif cap.rail then
    local side=cap.x1-cap.x0>cap.z1-cap.z0 and v or u
    local blue=cap.style=='blue-rail'
    p[9]=(blue and .76 or .64)+.10*wave-.145*side*side
    p[11]=1.08-.095*side*side-.035*side
   else
    p[9]=.34+.24*wave+.92*bulge+.055*u
    p[11]=.91+.22*bulge-.09*u+.07*v
   end
  end
 end
 local function length(a,b)
  return (a[1]-b[1])^2+(a[3]-b[3])^2
 end
 -- Bound all additional triangles, including two side triangles per
 -- new boundary segment. Reject an over-budget subdivision as a unit.
 local original=count
 local refined={}
 local function split(i,a,b,c,n,cap,limit,depth)
  if cap~='roof' and cap.rail then
   -- Two triangles per native rail. Sample shared edge midpoints exactly
   -- once per face, including the diagonal where the bird touches down.
   if count-original+3>allowance then return false end
   local function mid(p,q)
    local m={(p[1]+q[1])*.5,(p[2]+q[2])*.5,(p[3]+q[3])*.5,(p[4]+q[4])*.5,(p[5]+q[5])*.5}
    shape(m,cap)
    return m
   end
   local ab,bc,ca=mid(a,b),mid(b,c),mid(c,a)
   refined[i]={a,ab,ca,n}
   refined[count+1]={ab,b,bc,n}
   refined[count+2]={ca,bc,c,n}
   refined[count+3]={ab,bc,ca,n}
   count=count+3
   if count%24<3 then coroutine.yield()end
   return true
  end
  local ab,bc,ca=length(a,b),length(b,c),length(c,a)
  if math.max(ab,bc,ca)>limit then
   if count-original>=allowance or depth>=16 then return false end
   if bc>ab and bc>=ca then a,b,c=b,c,a
   elseif ca>ab and ca>bc then a,b,c=c,a,b end
   local m={(a[1]+b[1])*.5,(a[2]+b[2])*.5,(a[3]+b[3])*.5,(a[4]+b[4])*.5,(a[5]+b[5])*.5}
   shape(m,cap)
   count=count+1
   local j=count
   if count%24==0 then coroutine.yield()end
   return split(i,a,m,c,n,cap,limit,depth+1) and split(j,m,b,c,n,cap,limit,depth+1)
  else
   refined[i]={a,b,c,n,[7]=cap=='roof' and 'roof' or nil}
   return true
  end
 end
 for i=1,original do
  local t=top[i];local cap=t[7]
  if cap then
   if cap~='roof'then cap=root(cap)end
   local a,b,c=t[1],t[2],t[3]
   shape(a,cap);shape(b,cap);shape(c,cap)
   if cap=='roof' or cap.faces>1 then
    if not split(i,a,b,c,t[4],cap,cap=='roof' and .55^2 or (t.style=='blue-post' and .165^2 or .18^2),0)then
     -- Retain complete original faces on very large or dense models.
     for j=1,original do
      local face=top[j]
      if face[7]then
       for k=1,3 do face[k][9]=nil;face[k][11]=nil end
      end
      if j%128==0 then coroutine.yield()end
     end
     return original
    end
   end
  end
  if i%64==0 then coroutine.yield()end
 end
 local copied=0
 for i,t in pairs(refined)do
  top[i]=t;copied=copied+1
  if copied%256==0 then coroutine.yield()end
 end
 return count
end

local function build(view,s,cx,cz,owner)
 local maps=residency(view.scene,view.snowFrame or stationary)
 s.maps=maps
 local sources=sourceList(view,cx,cz)
 for i=owner.recent and #owner.recent or 0,1,-1 do
  local saved=owner.recent[i]
  if saved.cx==cx and saved.cz==cz then
   evict(owner,i)
   if ((not saved.maps and not maps) or sameMaps(saved.maps,maps)) and same(saved.sources,sources)then
    transfer(s,saved);owner.cacheHits=(owner.cacheHits or 0)+1;return
   end
   release(saved)
  end
 end
 owner.builds=(owner.builds or 0)+1
 if #sources<=1024 then s.sources=sources end
 local extra=2200
 local grouped={};local order={};local scene=view.scene
 local function ground(x,z)
  x,z=x+owner.dx,z+owner.dz
  if scene.logicalHeightAt then return scene:logicalHeightAt(x,z)end
  if scene.heightAt then return scene:heightAt(x,z)end
 end
 local last=owner.treeScan
 if (owner.scanMaps or maps) and not sameMaps(owner.scanMaps,maps)then last=nil end
 local nextScan={}
 local reused=0
 local total,scanned,roofs=0,0,0;local templates={};s.radius=10.5
 for _,src in ipairs(sources)do
  if total>=24000 then break end
  local mesh=src.mesh;local texture=src.texture or mesh:getTexture()
  if texture then
   local tree=mesh and src.kind=='tree' and not src.first and not src.count
   local old=tree and last and last[mesh]
   old=old and old[src.ox];old=old and old[src.oz]
   local record
   local batch=grouped[texture]
   local function accept(t)
    if not batch then batch={texture=texture,top={}};grouped[texture]=batch;order[#order+1]=batch end
    batch.top[#batch.top+1]=t
    total=total+3
    if total==24000 and src.snowDistance>0 then
     s.radius=math.min(s.radius,math.max(3.6,math.sqrt(src.snowDistance)-.9))
    end
   end
   if old and old.y==src.oy and old.texture==texture and
      fits(old.x,cx,old.left,old.right) and fits(old.z,cz,old.near,old.far) then
    record=old
    reused=reused+1
    for j,t in ipairs(old)do
     if total>=24000 then break end
     accept(t)
     if j%128==0 then coroutine.yield()end
    end
   else
    local template=mesh and templates[mesh]
    if mesh and not template then
     template={map=mesh:getVertexMap(),points={}};templates[mesh]=template
    end
    local idx=template and template.map;local count=src.triangles and #src.triangles*3 or src.count or(idx and #idx or mesh:getVertexCount())
    if mesh and src.kind=='building'then roofs=roofs+math.floor(count/3)end
    local first=src.first or 1;local cache={}
    local function at(i)
     if src.triangles then
      local p=src.triangles[math.floor((i-1)/3)+1][(i-1)%3+1]
      return {p[1]+src.ox,p[2]+src.oy,p[3]+src.oz,p[4],p[5]}
     end
     local n=idx and idx[i]or i;local p=cache[n]
     if not p then
      local a=template.points[n]
      if not a then a={mesh:getVertex(n)};template.points[n]=a end
      p={a[1]+src.ox,a[2]+src.oy,a[3]+src.oz,a[4]or 0,a[5]or 0};cache[n]=p
     end
     return p
    end
    if tree and #sources<=1024 then
     record={x=cx,z=cz,y=src.oy,texture=texture,left=math.huge,right=-math.huge,near=math.huge,far=-math.huge}
    end
    for i=first,first+count-3,3 do
     if total>=24000 then record=nil;break end
     local a,b,c=at(i),at(i+1),at(i+2)
     local x,z=(a[1]+b[1]+c[1])/3,(a[3]+b[3]+c[3])/3
     if record then
      record.left=math.min(record.left,x);record.right=math.max(record.right,x)
      record.near=math.min(record.near,z);record.far=math.max(record.far,z)
     end
     if math.abs(x-cx)<12 and math.abs(z-cz)<12 then
      local ux,uy,uz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
      local vx,vy,vz=c[1]-a[1],c[2]-a[2],c[3]-a[3]
      local nx,ny,nz=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
      local length=math.sqrt(nx*nx+ny*ny+nz*nz)
      local native=src.triangles and src.triangles[math.floor((i-1)/3)+1]
     local isSign=native and native[6]=='sign-top'
     local eligible=length>.000001 and math.abs(ny)/length>.45
      local floorY
     if eligible and isSign and scene.heightAt then
      floorY=scene:heightAt(x+owner.dx,z+owner.dz)
     elseif eligible then floorY=ground(x,z)end
      -- A streamed neighbor can begin answering height queries later.
      if tree and not maps and eligible and type(floorY)~='number' then record=nil;s.incomplete=true end
      if eligible and type(floorY)=='number'
         and math.min(a[2],b[2],c[2])>floorY+.22 and total<24000 then
       local sign=ny<0 and -1 or 1
       local t={a,b,c,{nx/length*sign,ny/length*sign,nz/length*sign}}
       if isSign then
        -- Column/row in the fixed 2x2 grid. Match the high center of the
        -- actual lifted mesh, independent of neighboring rail refinement.
        local span=native.strip
        for j=1,3 do
         local p=t[j]
         local u=(p[1]-src.ox-span.x)/span.rx
         local v=(p[3]-src.oz-span.z)/span.rz
         local wave=math.sin(4.5*p[1]+3.1*p[3])
         p[9]=.68+.09*wave-.115*v*v-.065*u*u
         p[11]=1.08-.095*v*v-.035*v-.035*u*u
        end
        if native.seat and native.seat.chosen then t.seat=native.seat end
       elseif src.kind=='building'or src.kind=='building-complement'then t[7]='roof'
       elseif src.kind~='tree'and src.kind~='fallarbor-tree'and src.triangles then t[7]='post'
         t.style=src.triangles[math.floor((i-1)/3)+1][6]
        end
       accept(t)
       if t[7] then batch.caps=true end
       if record then record[#record+1]=t end
      end
     end
     scanned=scanned+1
     if scanned%128==0 then coroutine.yield()end
    end
   end
   if record then
    local columns=nextScan[mesh]
    if not columns then columns={};nextScan[mesh]=columns end
    local column=columns[src.ox]
    if not column then column={};columns[src.ox]=column end
    column[src.oz]=record
   end
  end
 end
 for _,batch in ipairs(order)do
  -- Remove roof undersides and surfaces sheltered by a higher top. The source
  -- winding differs between native model families, so winding alone is unsafe.
  local bins={};local top=batch.top
  for number,t in ipairs(top)do
   if number%96==0 then coroutine.yield()end
   -- Use the same projected triangle and barycentric test for every receiver.
   local a,b,c=t[1],t[2],t[3]
   local den=(b[3]-c[3])*(a[1]-c[1])+(c[1]-b[1])*(a[3]-c[3])
   if math.abs(den)>.000001 then t[5]=den end
   local hi=math.max(a[2],b[2],c[2])
   -- The accepted barycentric weights can each undershoot zero by 1e-5.
   t[6]=hi+.000021*(hi-math.min(a[2],b[2],c[2]))+.000001
   local x0=math.floor(math.min(t[1][1],t[2][1],t[3][1])*2);local x1=math.floor(math.max(t[1][1],t[2][1],t[3][1])*2)
   local z0=math.floor(math.min(t[1][3],t[2][3],t[3][3])*2);local z1=math.floor(math.max(t[1][3],t[2][3],t[3][3])*2)
   for x=x0,x1 do
    local column=bins[x]
    if not column then column={};bins[x]=column end
    for z=z0,z1 do
     local cell=column[z]
     if not cell then cell={};column[z]=cell end
     cell[#cell+1]=t;cell.maxY=math.max(cell.maxY or -math.huge,t[6])
    end
   end
  end
  local exposed=top;local accepted=0
  for i,t in ipairs(top)do
   local a,b,c=t[1],t[2],t[3]
   local x=a[1]/3+b[1]/3+c[1]/3
   local z=a[3]/3+b[3]/3+c[3]/3
   local y=a[2]/3+b[2]/3+c[2]/3
   local blocked=false;local threshold=y+.012
   local column=bins[math.floor(x*2)]
   local near=column and column[math.floor(z*2)]
   for qi=1,near and near.maxY>threshold and #near or 0 do
    local q=near[qi]
    if qi%512==0 then coroutine.yield()end
    if q~=t and q[6]>threshold then
     local a,b,c=q[1],q[2],q[3]
     local den=q[5]
     if den then
      local u=((b[3]-c[3])*(x-c[1])+(c[1]-b[1])*(z-c[3]))/den
      local v=((c[3]-a[3])*(x-c[1])+(a[1]-c[1])*(z-c[3]))/den
      if u>=-.00001 and v>=-.00001 and u+v<=1.00001 and u*a[2]+v*b[2]+(1-u-v)*c[2]>y+.012 then blocked=true;break end
     end
    end
   end
   if not blocked then
     accepted=accepted+1;exposed[accepted]=t
     if t.seat then
      s.signSeats=s.signSeats or {}
      s.signSeats[t.seat]=c[9]
     end
    end
   if i%12==0 then coroutine.yield()end
  end
  -- Retain only the original exposed roof footprint for contact tests.
  -- Include every texture. A lower slope can sit under another atlas.
  if batch.caps then
   for i=1,accepted do
    local t=exposed[i]
    if t[7]=='roof' and t[5]then
     local roof=s.roof or {edges={}};s.roof=roof
     if #roof<384 then
      local a,b,c=t[1],t[2],t[3]
      roof[#roof+1]={a[1],a[3],b[1],b[3],c[1],c[3],1/t[5]}
     else roof.overflow=true end
    end
   end
   local count=powder(exposed,accepted,extra)
   extra=extra-(count-accepted);accepted=count
  end
  batch.top=exposed
  local rows,indices,edges,vertices={},{},{},{}
  -- Preserve rounded seam keys, including signed zero. Grid components
  -- repeat across many unrelated points in the same upload.
  -- Private corners store the seam key in slot 6, shade/index in 7/8,
  -- lift in 9, upload token in 10, optional crown lighting in 11.
  local parts={}
  local function component(x)
   if x==0 then return 1/x<0 and '-0.00000' or '0.00000' end
   local k=parts[x]
   if not k then k=string.format('%.5f',x);parts[x]=k end
   return k
  end
  local function key(p)
   local k=p[6]
   if not k then
    k=component(p[1])..','..component(p[2])..','..component(p[3]);p[6]=k
   end
   return k
  end
  local function light(x,y,z)
   return math.max(.4,math.min(1,.58+.44*(-.6*x+.8*y+.3*z)/math.sqrt(1.09)))
  end
  -- Reused corners can only share an index within this upload.
  local stamp={}
  local previous={};local rowCount=0
  local function vertexId(p,shade,lift)
   if lift and p[10]==stamp and p[7]==shade then return p[8] end
   -- A negative lift is a stationary rim foot. Its depth follows the
   -- matching top corner, so partial coverage cannot float above a post.
   local scale=p[11] and -p[9] or 0
   if lift then
    if not p[9] then p[9]=.90+.10*math.sin(p[1]*1.9+p[3]*.8)*math.sin(p[3]*2.3-p[1]*.6)end
    scale=p[9]
   end
   local id=p[6] or key(p)
   -- Edge matching rounds coordinates, vertex sharing must retain exact UV seams.
   local head=vertices[id]
   local i=head
   while i do
    local v=rows[i]
    if v[7]==shade and v[6]==scale and v[4]==p[4] and v[5]==p[5] and
       v[1]==p[1] and v[2]==p[2] and v[3]==p[3]then return i end
    i=previous[i]
   end
   rowCount=rowCount+1;local i=rowCount;rows[i]={p[1],p[2],p[3],p[4],p[5],scale,shade}
   if lift then p[7],p[8],p[10]=shade,i,stamp end
   previous[i]=head;vertices[id]=i;return i
  end
  for number=1,accepted do
   local tri=batch.top[number]
   local n=tri[4];local shade=light(n[1],n[2],n[3])
   for j=1,3 do
    local a,b=tri[j],tri[j==3 and 1 or j+1]
    indices[#indices+1]=vertexId(a,a[11] and -shade*a[11] or shade,true)
    local ka,kb=a[6],b[6] or key(b)
    local k=ka<kb and ka..'/'..kb or kb..'/'..ka
    -- Keep the original key and insertion order. Shared edges never
    -- become outlines again, including junctions of three or more faces.
    if edges[k]==nil then
     edges[k]={a,b}
     if tri[7]=='roof' then edges[k][3]=tri[(j+1)%3+1]end
    else edges[k]=false end
   end
   if number%24==0 then coroutine.yield()end
  end
  local processed=0;local last=#indices
  for _,e in pairs(edges)do
   processed=processed+1
   if processed%32==0 then coroutine.yield()end
   if e then
    local a,b=e[1],e[2];local dx,dz=b[1]-a[1],b[3]-a[3];local l=math.sqrt(dx*dx+dz*dz)
    if l>.00001 then
     if e[3] and s.roof and #s.roof.edges<128 and l>=.12 and math.abs(a[2]-b[2])<=.18*l then
      local nx,nz=-dz/l,dx/l
      local c=e[3]
      if nx*(c[1]-a[1])+nz*(c[3]-a[3])>0 then nx,nz=-nx,-nz end
      local x,z=(a[1]+b[1])*.5,(a[3]+b[3])*.5
      if math.abs(x-cx)<11 and math.abs(z-cz)<11 then
       local list=s.roof.edges
       list[#list+1]={x=x,z=z,y=(a[2]+b[2])*.5,nx=nx,nz=nz,
        lift=(a[9]+b[9])*.5,width=l}
      end
     end
     local shade=light(-dz/l,0,dx/l)
     local rim=a[11] and -(.79+.16*shade) or shade
     if a[11] then shade=-(.38+.13*shade) end
     local u,v,w,t=vertexId(a,shade,false),vertexId(b,shade,false),vertexId(b,rim,true),vertexId(a,rim,true)
     local n=last;last=last+6
     indices[n+1],indices[n+2],indices[n+3],indices[n+4],indices[n+5],indices[n+6]=u,v,w,u,w,t
    end
   end
  end
  if #rows>0 then
   coroutine.yield()
   -- Stage large uploads across preparation frames, retaining one draw per texture.
   local split=#rows>1024
   local mesh=g.newMesh(format,split and #rows or rows,'triangles','static')
   mesh:setTexture(batch.texture)
   s.pendingMesh=mesh
   if split then
    local slice={}
    for first=1,#rows,512 do
     local count=math.min(512,#rows-first+1)
     for j=1,count do slice[j]=rows[first+j-1]end
     mesh:setVertices(slice,first,count)
     coroutine.yield()
    end
   end
   mesh:setVertexMap(indices)
   s.pendingMesh=nil
   s.batches[#s.batches+1]={mesh=mesh,vertices=#rows,indices=#indices}
  end
  coroutine.yield()
 end
 local uploaded=0;for _,batch in ipairs(s.batches)do uploaded=uploaded+batch.vertices end
 if s.roof and (s.roof.overflow or #s.roof.edges==0) then s.roof=nil end
 owner.treeScan=nextScan;owner.scanMaps=maps;s.reused=reused
 s.roofTriangles=roofs;s.indexCount=0;for _,b in ipairs(s.batches)do s.indexCount=s.indexCount+b.indices end
 s.receiverVertices=uploaded;s.candidateVertices=total;s.limited=total>=24000;s.scanned=scanned;s.ready=true

end
-- Spills are transient and belong to the view, never a cached window.
-- The sky mod reserves a tile before landing and clears it on liftoff.
local function overRoof(roof,x,z)
 for i=1,#roof do
  local t=roof[i]
  local dx,dz=x-t[5],z-t[6]
  local u=((t[4]-t[6])*dx+(t[5]-t[3])*dz)*t[7]
  local v=((t[6]-t[2])*dx+(t[1]-t[5])*dz)*t[7]
  if u>=-.00001 and v>=-.00001 and u+v<=1.00001 then return true end
 end
 return false
end
-- Private random sequence. Never advance the game's encounter RNG.
local function random(f)
 f.seed=f.seed*16807%2147483647
 return f.seed/2147483647
end
local function choose(s,f,amount,x,z)
 local roof=s.roof
 if x and not overRoof(roof,x,z)then return end
 local best,score
 for _,e in ipairs(roof.edges)do
  local px,pz=s.x-e.x,s.z-e.z
  local distance=px*px+pz*pz
  local front=px*e.nx+pz*e.nz
  local dx,dz=(x or s.x)-e.x,(z or s.z)-e.z
  local d=dx*dx+dz*dz
  if distance<math.min(8,s.radius-1.7)^2 and (x or front>0)
     and (not x or d<9 and dx*e.nx+dz*e.nz<=.04) then
   local start=math.min(.48,math.max(.015,.53-.29*e.lift))
   local depth=(amount-start)/(1-start)
   local rank=x and d+(front<0 and 1.6 or 0) or random(f)/(1+distance*.05)
   if depth>.24 and (not best or (x and rank<score) or (not x and rank>score))then
    -- Reject seams, ridges and edges above a lower roof. Check lazily,
    -- after the cheap range and facing tests, including other textures.
    if e.open==nil then
     e.open=not overRoof(roof,e.x+.09*e.nx,e.z+.09*e.nz)
    end
    if e.open then best,score=e,rank end
   end
  end
 end
 return best
end
local pieces=12
local faces={1,2,3,1,3,4,1,4,5,1,5,2,6,3,2,6,4,3,6,5,4,6,2,5}
local function makeSpill(f)
 local rows,map={},{}
 for i=1,pieces do
  local n=#rows
  for j=1,6 do rows[n+j]={0,0,0,0,0,0,1}end
  for _,v in ipairs(faces)do map[#map+1]=n+v end
 end
 f.mesh=g.newMesh(format,rows,'triangles','dynamic')
 f.mesh:setVertexMap(map)
 f.rows=rows
end
local function spill(s,f,amount,reason,x,z)
 if f.active or f.cooldown>0 then return end
 local edge=choose(s,f,amount,x,z)
 if not edge then return end
 local nx,nz=edge.nx,edge.nz
 local floor=s.scene.logicalHeightAt or s.scene.heightAt
 local y=floor and floor(s.scene,edge.x+s.dx+nx*.36,edge.z+s.dz+nz*.36)
 if type(y)~='number' or edge.y-y<.55 then return end
 local start=math.min(.48,math.max(.015,.53-.29*edge.lift))
 local depth=(amount-start)/(1-start)
 if not f.mesh then makeSpill(f)end
 f.age=0;f.kind='roof';f.reason=reason;f.active=true;f.count=(f.count or 0)+1
 f.x,f.y,f.z=edge.x,edge.y+.16*edge.lift*depth,edge.z
 f.nx,f.nz=nx,nz
 f.wait=9+random(f)*17
 local scale=(x and .75 or 1)*(.65+.35*depth)
 for i=1,pieces do
  local p=f[i] or {};f[i]=p
  local flake=i>4
  p.delay=(i-1)*.012+random(f)*.045
  p.size=(flake and .014+.02*random(f) or .043+.036*random(f))*scale
  p.side=(random(f)-.5)*math.min(edge.width,.34)
  p.out=.28+random(f)*(flake and .78 or .47)
  p.drift=(random(f)-.5)*(flake and 1.5 or .7)
  p.up=random(f)*(flake and .85 or .34)
  p.g=flake and 2.6+random(f)*1.2 or 4.25
  p.stop=math.min(1.2,(p.up+math.sqrt(p.up*p.up+4*p.g*(f.y-y-p.size)))/(2*p.g))
  p.angle=random(f)*6.28
  p.spin=(random(f)-.5)*10
  p.height=.5+.4*random(f)
  p.width=.84+.45*random(f)
 end
end
local function point(r,x,y,z,shade)
 r[1],r[2],r[3],r[7]=x,y,z,shade
end
local function animate(f,dt)
 f.age=f.age+dt
 local live=false
 for i=1,pieces do
  local p=f[i];local t=f.age-p.delay
  local r=0
  if t<p.stop then
   live=true
   if t>=0 then
    r=p.size*math.min(1,t*35,(p.stop-t)*9)
   end
  end
  local n=(i-1)*6
  local along=p.side+t*p.drift
  local out=.018+t*p.out
  local x=f.x+f.nx*out-f.nz*along
  local z=f.z+f.nz*out+f.nx*along
  local y=f.y+t*(p.up-t*p.g)
  local v=f.rows
  -- Tumble asymmetrical clumps along the eave. Shade by current height
  -- so the upper side stays bright as each piece rolls over.
  local angle=p.angle+t*p.spin
  local c,d=math.cos(angle),math.sin(angle)
  local ax,az=-f.nz*r,f.nx*r
  local side,up=c*p.width,d*p.width
  local lean,rise=.23*c-d*p.height,.23*d+c*p.height
  point(v[n+1],x+ax*lean,y+r*rise,z+az*lean,.91+.16*rise)
  point(v[n+2],x+ax*side,y+r*up,z+az*side,.88+.14*up)
  point(v[n+3],x+f.nx*r,y+.1*r,z+f.nz*r,.94)
  point(v[n+4],x-ax*c,y-r*d,z-az*c,.88-.15*d)
  point(v[n+5],x-f.nx*r*.8,y-.08*r,z-f.nz*r*.8,.83)
  point(v[n+6],x-ax*lean*.83,y-r*rise*.83,z-az*lean*.83,.86-.17*rise)
 end
 if live then f.mesh:setVertices(f.rows)
 else f.active=false;f.cooldown=.25 end
end
local function contact(s,f,amount,spot,reason)
 local project=s.scene.project or s.scene.nativeToWorld
 local x,_,z=project(s.scene,spot.x+.5,spot.y+.5)
 if not x or not z then return end
 x,z=x-s.dx,z-s.dz
 -- Keep one follow-up for a short hop. Re-check coverage and range when
 -- it actually fires, as the player may have crossed a window by then.
 if f.active or f.cooldown>0 then
  if overRoof(s.roof,x,z)then f.pending,f.px,f.pz=reason,x,z end
 else spill(s,f,amount,reason,x,z)end
end
local function birds(s,f,amount,dt)
 local sky=f.sky
 if not sky then
  if type(findMod)~='function'then return end
  f.retry=(f.retry or 0)-dt
  if f.retry>0 then return end
  local wild=findMod('wilds_of_hoenn')
  sky=wild and wild.exports and wild.exports.skyFlyers
  f.sky=sky;f.retry=5
 end
 local taken=sky and sky.taken
 if type(taken)~='table'then f.perched=nil;f.taken=nil;f.pending=nil;return end
 local changed=f.taken~=taken
 if changed then f.taken=taken;f.perched={};f.pending=nil end
 if f.pending and not f.active and f.cooldown<=0 then
  spill(s,f,amount,f.pending,f.px,f.pz)
  f.pending=nil
 end
 for b,spot in pairs(f.perched)do
  if not b.sitting or b.perch~=spot or b.hidden or not taken[spot] then
   f.perched[b]=nil
   if not b.sitting and not b.perch and not b.hidden and not taken[spot]then
    contact(s,f,amount,spot,'takeoff')
   end
  end
 end
 for spot,owner in pairs(taken)do
  local fx=type(owner)=='table' and owner.fx
  local b=fx and fx.mode=='swoop' and fx.view or owner
  if type(b)=='table' and b.sitting and not b.hidden and b.perch==spot and spot.kind=='canopy'
     and f.perched[b]~=spot then
   f.perched[b]=spot
   if not changed then contact(s,f,amount,spot,'landing')end
  end
 end
end
-- One transient mesh shared with eave spills. Only a real takeoff may
-- disturb a ground tile, and only where a rendered drift covers the feet.
local function scatter(view,s,f,event,amount)
 local kind=event.kind
 local ground=kind=='ground'
 local tree=kind=='tree'
 if not(ground or tree or kind=='fence' or kind=='sign')then return end
 if kind=='sign' and not(event.covered and s.signSeats and s.signSeats[event.seat])then return end
 if event.reason~='takeoff' and (ground or event.reason~='landing')then return end
 local x,z,y=event.x,event.z,event.y
 if type(x)~='number' or type(z)~='number' or (s.x+s.dx-x)^2+(s.z+s.dz-z)^2>=math.max(0,s.radius-1.15)^2 then return end
 local floorY
 if ground then
  local cover=view.snowSurface
  y=cover and cover.heightAt and cover.heightAt(view,event.cellX,event.cellZ,x,z)
  if not y then return end
  floorY=y
 else
  if type(y)~='number' or (tree and (s.crownSnow or 0)<=0)then return end
  local scene=s.scene
  if scene.logicalHeightAt and event.logicalX and event.logicalZ then
   floorY=scene:logicalHeightAt(event.logicalX,event.logicalZ)
  end
  if not floorY and scene.heightAt then floorY=scene:heightAt(x,z)end
  if type(floorY)~='number' then return end
  if y-floorY<.13 then return end
 end
 local nx,nz=event.nx or 0,event.nz or 0
 local len=math.sqrt(nx*nx+nz*nz)
 if len<.001 then nx,nz=0,1 else nx,nz=nx/len,nz/len end
 if not f.mesh then makeSpill(f)end
 f.age=0;f.reason=event.reason;f.kind=kind;f.active=true;f.count=(f.count or 0)+1
 f.x,f.z=x-s.dx,z-s.dz;f.y=y+.035
 f.nx,f.nz=nx,nz
 local scale=(.58+.42*amount)*(event.reason=='takeoff' and 1 or .83)
 for i=1,pieces do
  local p=f[i] or {};f[i]=p
  local fine=i>3
  p.delay=random(f)*(ground and .064 or .12)
  p.size=(fine and .012+.016*random(f) or .029+.017*random(f))*scale
  p.side=(random(f)-.5)*(tree and .40 or .21)
  if ground then
   -- A low spreading puff follows both wing tips, with a short vertical kick.
   local a=i*2.4+.4*random(f)
   local speed=.45+.95*random(f)
   p.out=speed*math.cos(a)-.20;p.drift=speed*math.sin(a)
   p.up=1.05+random(f)*(fine and 1.08 or .60)
  else
   p.out=(tree and 1.15 or .46)+random(f)*.66
   p.drift=(random(f)-.5)*(tree and 1.62 or .87)
   p.up=.10+random(f)*(fine and .81 or .46)
  end
  p.g=fine and 3.28+random(f)*.78 or 4.55
  local distance=math.max(0,f.y-floorY-p.size)
  p.stop=math.min(1.2,(p.up+math.sqrt(p.up*p.up+4*p.g*distance))/(2*p.g))
  p.angle=random(f)*6.28;p.spin=(random(f)-.5)*11
  p.height=.54+.42*random(f);p.width=.80+.42*random(f)
 end
end
function M.bird(view,e)
 local s=view._snowObjects
 if not s or not s.ready or s.hidden or not e or not e.token or e.token==s.lastBird or
    type(e.x)~='number' or type(e.z)~='number' or e.covered==false then return false end
 local kind=e.source
 if kind~='roof' and kind~='fence' and kind~='sign' and kind~='ground' and kind~='tree' then return false end
 if e.action~='takeoff' and (kind=='ground' or e.action~='land') then return false end
 s.lastBird=e.token
 s.birdContact={kind=kind,reason=e.action=='land' and 'landing' or 'takeoff',
   x=e.x,y=e.y,z=e.z,nx=e.dx,nz=e.dz,cellX=e.cellX,cellZ=e.cellZ,
   logicalX=e.logicalX,logicalZ=e.logicalZ,seat=e.seat,covered=e.covered}
 return true
end
local function updateSpill(s,state,dt,view)
 local f=s.spill
 local event=s.birdContact
 s.birdContact=nil
 s.capDepth=not s.hidden and s.roof and (state.mode==2 and .16 or state.mode==1 and .009 or 0)*state.amount or 0
 if s.hidden or state.mode~=2 or state.amount<.38 then
  if f then f.active=false;f.taken=nil;f.perched=nil;f.pending=nil;f.queued=nil end
  return
 end
 if not dt or dt<=0 then return end
 if not s.roof and not event and not(f and (f.active or f.queued)) then
  if f then f.taken=nil;f.perched=nil;f.pending=nil;f.cooldown=0 end
  return
 end
 if not f then
  f={seed=1+math.floor(love.timer.getTime()*1e5)%2147483646,cooldown=0}
  f.wait=5+random(f)*10;s.spill=f
 end
 dt=math.min(dt,.1)
 f.cooldown=f.cooldown-dt
 if s.roof then
  f.wait=f.wait-dt
  if not host.birdEvents then birds(s,f,state.amount,dt)
  elseif f.pending and not f.active and f.cooldown<=0 then
   spill(s,f,state.amount,f.pending,f.px,f.pz)
   f.pending=nil
  end
 end
 if event and event.kind=='roof' then
  event={kind='roof',reason=event.reason,x=event.x-s.dx,z=event.z-s.dz}
 end
 if event and event.kind and event.kind~='roof' then
  if event.kind~='ground' or event.reason=='takeoff' then
   f.queued=event;f.expire=.82
  end
 elseif event and s.roof then
  if f.active or f.cooldown>0 then
   f.pending,f.px,f.pz=event.reason,event.x,event.z
  else spill(s,f,state.amount,event.reason,event.x,event.z)end
 end
 if f.queued then
  f.expire=f.expire-dt
  if f.expire<=0 then f.queued=nil
  elseif not f.active and f.cooldown<=0 then
   scatter(view,s,f,f.queued,state.amount);f.queued=nil
  end
 end
 if s.roof and f.wait<=0 then
  f.wait=3+random(f)*5
  spill(s,f,state.amount,'ambient')
 end
 if f.active then animate(f,dt)end
end

local releaseBatch=release
function M.release(s)
 s.crownSnow=0
 if s.spill and s.spill.mesh then s.spill.mesh:release()end
 s.spill=nil;s.roof=nil;s.birdContact=nil;s.lastBird=nil;s.capDepth=nil;s.signSeats=nil
 if s.nextBuild then releaseBatch(s.nextBuild);s.nextBuild=nil end
 if s.recent then
  for _,saved in ipairs(s.recent)do releaseBatch(saved)end
 end
 s.direction=nil;s.returnDistance=nil;s.run=nil;s.x=nil;s.z=nil;s.noLead=nil;s.treeScan=nil;s.maps=nil;s.scanMaps=nil;s.recent=nil;s.sources=nil;s.cacheBytes=0;s.checkStart=nil
 releaseBatch(s);s.ready=false;s.root=nil
end
function M.warmTriangle()
 return g.newMesh(format,{{-1,-1,0,0,0,0,1},{1,-1,0,1,0,0,1},{0,1,0,.5,1,0,1}},'triangles','static')
end
function M.preload(view)
 local s=view._snowObjects or {batches={},window={}}
 view._snowObjects=s
 if not s.shader then s.shader=g.newShader(pixel,vertex)end
end
function M.dispose(view)
 local s=view._snowObjects
 if not s then return end
 M.release(s)
 if s.shader then s.shader:release()end
 view._snowObjects=nil
end
-- A window borrows atlas handles from the original records. Only
-- continue a coroutine if all its nearby dependencies remain in place.
local function valid(q,sc,f)
 if not q or not q.maps or q.incomplete then return false end
 for _,row in ipairs(q.maps)do
  local rec=row[4]
  if rec then
   local l=rec.query and rec.query.layout
   if not l or q.cx+12>=row[2] and q.cz+12>=row[3] and
     q.cx-12<=row[2]+l.w and q.cz-12<=row[3]+l.h then
    if sc.queue:get(row[1])~=rec or not rec.query or rec.query.project~=row[5] or rec.query.base~=row[6] then return false end
    local match=false
    for _,inst in ipairs(sc.instances)do
     if inst.key==row[1] and inst.originX-f.dx==row[2] and inst.originZ-f.dz==row[3] then match=true;break end
    end
    if not match then return false end
   end
  end
 end
 return true
end
function M.prepare(view,state,dt)
 local s=view._snowObjects
 if not s then s={batches={},window={}};view._snowObjects=s end
 local scene=view.scene
 s.hidden=true
 s.crownSnow=0
 if not scene or state.mode==0 or state.blocked or view.diveColor or view.outdoor==false or state.amount<.005 then
  if s.ready or s.nextBuild then M.release(s)end
  return s
 end
 local p=host.player()
 if not p then return s end
 local x,y,z
 if scene.project then x,y,z=scene:project(p.x,p.z)
 elseif scene.nativeToWorld then x,y,z=scene:nativeToWorld(p.x,p.z)end
 if not x or not z then return s end
 local f=view.snowFrame or stationary
 if s.scene~=scene or s.generation~=scene.generation or s.root~=scene.rootId or s.revision~=state.revision or s.epoch~=f.epoch then
  if f.moved and s.epoch==f.epoch and s.revision==state.revision and s.ready and valid(s,scene,f) then
   s.carried=(s.carried or 0)+1
   s.birdContact=nil
   if s.spill then s.spill.pending=nil;s.spill.queued=nil;s.spill.taken=nil;s.spill.perched=nil end
   if s.nextBuild and not valid(s.nextBuild,scene,f) then releaseBatch(s.nextBuild);s.nextBuild=nil end
   for i=s.recent and #s.recent or 0,1,-1 do
    if not valid(s.recent[i],scene,f) then releaseBatch(evict(s,i)) end
   end
  else
   M.release(s);s.error=nil
  end
  s.root=scene.rootId;s.revision=state.revision
  s.scene=scene;s.generation=scene.generation;s.epoch=f.epoch
 end
 s.dx,s.dz=f.dx,f.dz
 x,z=x-s.dx,z-s.dz
 -- Signed depth lets the forest shader distinguish flat from raised snow.
 s.crownSnow=state.mode==2 and state.amount or state.mode==1 and -state.amount or 0
 local prevX,prevZ=s.x,s.z
 s.x,s.z=x,z
 local function far(q,r)return (q.cx-x)^2+(q.cz-z)^2>=r*r end
 -- Predict only after consecutive small displacements on the same axis.
 -- A jump, a pause or a change of direction restarts the distance counter.
 local dx,dz=prevX and x-prevX or 0,prevZ and z-prevZ or 0
 local axis=dz==0 and dx or dx==0 and dz or 0
 -- Native movement may rest on a cell before turning. Keep the last
 -- travel direction through a pause, but restart continuous distance.
 if math.abs(axis)>.5 or (dx~=0 and dz~=0) then
  s.direction=nil;s.returnDistance=nil
 elseif axis~=0 then
  local direction=dz==0 and (dx>0 and 1 or -1) or (dz>0 and 2 or -2)
  if s.direction==-direction then
   s.returnDistance=9
  elseif s.returnDistance then
   s.returnDistance=s.returnDistance-math.abs(axis)
   if s.returnDistance<=0 then s.returnDistance=nil end
  end
  s.direction=direction
 end
 if axis==0 or math.abs(axis)>.5 then
  s.run=0
 elseif not s.run or axis*s.run<=0 or s.alongX~=(dz==0) then
  s.run=axis
 else
  s.run=s.run+axis
 end
 s.alongX=dz==0
 local moving=not s.returnDistance and math.abs(s.run)>=1.45
 -- Once a straight run spans a full window, start its next upload
 -- sooner. Short starts and reversals keep their existing thresholds.
 local lead=math.abs(s.run)>=6 and .85 or 1.65
 local crossing=s.ready and moving and not s.noLead and far(s,lead) and not far(s,3) and
  ((z==s.cz and z==prevZ and (x-prevX)*(x-s.cx)>0) or
   (x==s.cx and x==prevX and (z-prevZ)*(z-s.cz)>0))
 -- Drop a speculative window on a short reversal. Finish a regular
 -- crossing for the return journey while the live mesh still covers us.
 if s.nextBuild and s.nextBuild.ahead and s.returnDistance and not far(s,3)then
  releaseBatch(s.nextBuild);s.nextBuild=nil
 end
 if s.nextBuild and far(s.nextBuild,8) and (not s.ready or far(s,6))then
  releaseBatch(s.nextBuild);s.nextBuild=nil
 end
 if not s.error and not s.nextBuild and (not s.ready or far(s,3) or crossing)then
  local cx,cz=x,z
  -- Align the *build* center with the crossing on an axis-aligned walk.
  -- Shader position, fade and footprints always use live coordinates.
  if s.ready and prevX and (x-prevX)^2+(z-prevZ)^2<=.25 then
   local rx,rz=x-s.cx,z-s.cz
   -- A previous job may end several frames beyond the crossing. On a
   -- return leg keep the normal 3-unit centers, including after a stop.
   -- Only align within one interval. Jumps and turns off axis stay exact.
   if (s.returnDistance and not far(s,6)) or math.max(math.abs(rx),math.abs(rz))<=3.125 then
    if rz==0 then cx=s.cx+(rx>0 and 3 or -3)
    elseif rx==0 then cz=s.cz+(rz>0 and 3 or -3)end
   end
  end
  -- Before leaving the initial area, verify the receivers again.
  -- New neighbors may have finished streaming after the first upload.
  -- A regular crossing refreshes it in place. An advance builds from
  -- current sources instead and the stale starter cannot enter the cache.
  local refresh=false
  if s.checkStart then
   s.checkStart=nil
   if s.sources and not far(s,4) and not same(s.sources,sourceList(view,s.cx,s.cz))then
    cx,cz=s.cx,s.cz;refresh=true;s.sources=nil
   end
  end
  -- For a straight walk prepare two 3-unit intervals ahead. The live
  -- window stays visible until the next one is nearer. Cached crossings
  -- have no preparation delay and need no speculative work.
  local ahead=false
  if moving and s.ready and not far(s,5) then
   local dx,dz=x-s.cx,z-s.cz
   local cached=false
   for _,w in ipairs(s.recent or {})do if w.cx==cx and w.cz==cz then cached=true end end
   if not cached and not s.noLead then
    if dz==0 and dx*(x-prevX)>0 then cx=s.cx+(dx>0 and 6 or -6);cz=s.cz;ahead=true
    elseif dx==0 and dz*(z-prevZ)>0 then cz=s.cz+(dz>0 and 6 or -6);cx=s.cx;ahead=true end
    if ahead then refresh=false end
   end
  end
  if crossing and not ahead then s.hidden=false;updateSpill(s,state,dt,view);return s end
  s.noLead=nil
  local q={batches={},cx=cx,cz=cz,refresh=refresh,ahead=ahead}
  q.work=coroutine.create(function()build(view,q,cx,cz,s)end)
  s.nextBuild=q
 end
 local q=s.nextBuild
 if q then
  local start=love.timer.getTime()
  -- Only borrow additional work time while the active center is falling behind.
  local budget=.0006
  if s.ready and ((q.ahead and moving and far(s,lead)) or far(s,s.returnDistance and 6 or 4.1)) then
   budget=far(s,q.ahead and 4.6 or 5.2) and .0022 or .00155
  elseif s.ready and s.returnDistance and far(s,3) and
    ((q.cx-s.cx)*dx+(q.cz-s.cz)*dz>0) and ((x-s.cx)*dx+(z-s.cz)*dz>0) then
   -- Spread a cold return build over the approach to the cutoff.
   -- Do not speed up work in the opposite direction after another turn.
   budget=far(s,5.2) and .0022 or .00105
  end
  repeat
   local ok,err=coroutine.resume(q.work)
   if not ok then
    releaseBatch(q);s.nextBuild=nil;s.error=tostring(err);break
   end
   if coroutine.status(q.work)=='dead'then
    local distance=(q.cx-x)^2+(q.cz-z)^2
    local retreat=s.ready and prevX and not far(s,3) and distance>0 and
      distance>(q.cx-prevX)^2+(q.cz-prevZ)^2
    if s.ready and not q.refresh and (retreat or distance>=(s.cx-x)^2+(s.cz-z)^2) then
     if q.ahead then s.noLead=true end
     retain(s,q);s.nextBuild=nil;break
    end
    if not s.ready then s.checkStart=true end
    retain(s,s);s.nextBuild=nil
    transfer(s,q)
    break
   end
  until love.timer.getTime()-start>budget
 end
 s.hidden=not s.ready or far(s,8)
 updateSpill(s,state,dt,view)
 return s
end

local white,zero,haze={1,1,1},{0,0,0},{.65,.75,.85}
-- Read components, not table identities. Fog, camera and light can change
-- within a stereo pair. The shader and its last sent values belong to this view.
function M.drawInPass(view,state,env)
 local s=view._snowObjects
 if state.mode==0 or state.amount<.005 or not s or not s.ready or s.hidden then return 0 end
 if not s.shader then s.shader=g.newShader(pixel,vertex)end
 local shader=s.shader
 local u=s.lastUniforms
 if not u or u.owner~=shader then
  u={owner=shader,cap={},window={},fog={},center={}}
  s.lastUniforms=u
 end
 g.setShader(shader)
 shader:send('vp','row',env.vp)
 local cap=u.cap
 local rise=state.mode==1 and .009 or .16
 if cap[1]~=rise or cap[2]~=state.amount then
  cap[1],cap[2]=rise,state.amount
  shader:send('snowCap',cap)
 end
 local ground=view.snowSurface
 local light=ground and ground.params and ground.params[3] or view.snowBrightness or 1
 local level=math.min(1,math.max(0,light))
 local w=u.window
 if w[1]~=s.x or w[2]~=s.z or w[3]~=s.radius or w[4]~=level then
  w[1],w[2],w[3],w[4]=s.x,s.z,s.radius,level
  shader:send('snowWindow',w)
 end
 if u.dx~=s.dx or u.dz~=s.dz then
  shader:send('snowShift',(view.snowFrame or stationary).offset)
  u.dx,u.dz=s.dx,s.dz
 end
 local tint=view.worldLighting
 local mul,add=tint and tint.mul or white,tint and tint.add or zero
 if u.mr~=mul[1] or u.mg~=mul[2] or u.mb~=mul[3] then
  shader:send('capMul',mul)
  u.mr,u.mg,u.mb=mul[1],mul[2],mul[3]
 end
 if u.ar~=add[1] or u.ag~=add[2] or u.ab~=add[3] then
  shader:send('capAdd',add)
  u.ar,u.ag,u.ab=add[1],add[2],add[3]
 end
 local fog=env.nativeFog;local a,b=1000,2000
 if fog and fog.enabled then a,b=fog.start or 10,fog.finish or 20 end
 if env.fog and not fog then a,b=env.fog[1]or 20,env.fog[2]or 30 end
 local f=u.fog
 local enabled=(fog and fog.enabled or env.fog)and 1 or 0
 if f[1]~=a or f[2]~=b or f[3]~=enabled then
  f[1],f[2],f[3],f[4]=a,b,enabled,0
  shader:send('snowFog',f)
 end
 local c=u.center
 local x,z=(env.camX or 0)-s.dx,(env.camZ or 0)-s.dz
 if c[1]~=x or c[2]~=z then
  c[1],c[2]=x,z
  shader:send('snowCenter',c)
 end
 local color=env.fogColor or haze
 if u.fr~=color[1] or u.fg~=color[2] or u.fb~=color[3] then
  shader:send('snowFogColor',color)
  u.fr,u.fg,u.fb=color[1],color[2],color[3]
 end
 for _,batch in ipairs(s.batches)do g.draw(batch.mesh)end
 local extra=state.mode==2 and s.spill and s.spill.active
 if extra then g.draw(s.spill.mesh)end
 return #s.batches+(extra and 1 or 0)
end
local function isolated(...)
 g.setDepthMode('lequal',true)
 g.setMeshCullMode('none')
 g.setBlendMode('alpha','alphamultiply')
 g.setColor(1,1,1,1)
 return M.drawInPass(...)
end
function M.draw(...)
 g.push('all')
 local ok,n=pcall(isolated,...)
 g.pop()
 if not ok then error(n,0)end
 return n
end
return M
