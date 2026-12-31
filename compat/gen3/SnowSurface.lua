-- Rounded, growing snow geometry and relief-shaded boot impressions.
-- One fixed mesh, partial updates, native movement only; no per-flake collision.
local host,lib=...
local g=love.graphics
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local M={}
local stationary={epoch=0,dx=0,dz=0,offset={0,0}}
local policy=lib.require('SnowSurfacePolicy')
local N,R,MARKS,SUB=9,4,24,4
local CARD_VERTS=(SUB+1)*(SUB+1)
local CARDS=N*N+MARKS*2
local CAP=CARDS*CARD_VERTS
local offsets={}
for z=-R,R do for x=-R,R do offsets[#offsets+1]={x,z,x*x+z*z}end end
table.sort(offsets,function(a,b)return a[3]<b[3]end)
local function finite(v)return type(v)=='number'and v==v and abs(v)<100000 end
local function clamp(v)return max(0,min(1,v))end
local function slot(x,z)return(x%N)*N+z%N+1 end
local format={{'VertexPosition','float',3},{'VertexTexCoord','float',2},{'SnowData','float',4},{'SnowOrigin','float',2}}
local vertex=[[
uniform mat4 vp;
uniform highp vec2 snowShift;
uniform int sampleCount;
uniform highp vec4 snow;
uniform highp vec2 snowOriginXZ;
attribute vec4 SnowData;
attribute vec2 SnowOrigin;
varying highp vec4 data;
varying highp vec3 normal;
varying highp float height;
float hashSnow(vec2 p){
 p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);
}
float noiseSnow(vec2 p){
 vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(hashSnow(i),hashSnow(i+vec2(1.,0.)),f.x),
            mix(hashSnow(i+vec2(0.,1.)),hashSnow(i+vec2(1.,1.)),f.x),f.y);
}
float bank(vec2 uv,float bits){
 if(bits==0.)return 1.;
 vec2 f=smoothstep(vec2(0.),vec2(1.),uv);
 float a=1.-mod(bits,2.),b=1.-mod(floor(bits/2.),2.);
 float c=1.-mod(floor(bits/4.),2.),d=1.-mod(floor(bits/8.),2.);
 return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
float snowHeight(vec2 p,vec2 uv,float bits){
 float n=.82*noiseSnow(p*.64)+.18*noiseSnow(p*1.07+vec2(17.2,8.1));
 float start=(1.-n)*.42;
 float fill=smoothstep(start,start+.34,snow.x);
 float mound=smoothstep(.18,.82,n);
 return snow.x*(.028+.36*mound*mound)*fill*bank(uv,bits);
}
vec4 position(mat4 unused,vec4 p){
 data=SnowData;normal=vec3(0.,1.,0.);height=0.;
 // Uniform across the entire card, including all quarter-cell triangles.
 // A fully masked bank has zero coverage in both passes.
 if(data.x<-.5 || data.y==15.)return vec4(0.,0.,0.,1.);
 // Every position is within half a cell of SnowOrigin+.5, and
 // maximum rise is .388 plus .002 for a footprint. Test the whole
 // padded box in this eye's clip space before evaluating any noise.
 vec4 mid=vp*vec4(SnowOrigin.x+.5+snowShift.x,p.y+.195,SnowOrigin.y+.5+snowShift.y,1.);
 vec4 pad=.51*(abs(vp[0])+abs(vp[2]))+.21*abs(vp[1]);
 if(any(greaterThan(abs(mid.xy),vec2(mid.w+pad.w)+pad.xy+vec2(.001))))
  return vec4(0.,0.,0.,1.);
 vec2 uv=VertexTexCoord.xy;
 // The five mound samples and four boot samples use the same height function.
 // Set the bound once per shader so mobile compilers can share the noise code.
 #ifdef SOLE
 const bool bootVertex=true;
 #else
 const bool bootVertex=false;
 #endif
 vec2 cell=SnowOrigin,base=cell+floor((p.xz-cell)*4.)*.25;
 vec2 f=fract((p.xz-cell)*4.);
 bool lower=f.x>f.y;
 float e=.025;
 float a=0.,b=0.,c=0.,d=0.;
 for(int i=0;i<sampleCount;i++){
  vec2 pt,coord;
  if(bootVertex){
   // A footprint vertex only uses the two diagonal corners
   // and the third corner on its own side of the diagonal.
   if(i==3)break;
   pt=base+(i==0?vec2(0.):i==2?vec2(.25):lower?vec2(.25,0.):vec2(0.,.25));
   coord=pt-cell;
  }else{
   vec2 shift=i==0?vec2(e,0.):i==1?vec2(-e,0.):i==2?vec2(0.,e):i==3?vec2(0.,-e):vec2(0.);
   pt=p.xz+shift;coord=uv+shift;
  }
  float h=snowHeight(pt,coord,data.y);
  if(i==0)a=h;else if(i==1)b=h;else if(i==2)c=h;else if(i==3)d=h;else height=h;
 }
 if(bootVertex){
  d=b;
  vec2 slope;
  if(lower){height=a+(b-a)*f.x+(c-b)*f.y;slope=vec2(b-a,c-b)*4.;}
  else{height=a+(c-d)*f.x+(d-a)*f.y;slope=vec2(c-d,d-a)*4.;}
  normal=normalize(vec3(-slope.x,1.,-slope.y));
  p.y+=height+.002;
 }else{
  float dx=(a-b)/(2.*e),dz=(c-d)/(2.*e);
  normal=normalize(vec3(-dx,1.,-dz));p.y+=height;
 }
 // Use the same projected center in both eyes. Fade at the moving
 // window edge before a recycled slot can become visible.
 vec2 delta=abs(p.xz-snowOriginXZ);
 float edge=max(delta.x,delta.y)+.14*min(delta.x,delta.y);
 // The irregularity term cannot reach the fade band here.
 data.y=1.;
 if(edge>2.12){
  float irregular=noiseSnow(p.xz*.81)*.82;
  data.y=1.-smoothstep(2.55,4.,edge+irregular-.40);
 }
 p.y-=height*(1.-data.y);
 p.xz+=snowShift;
 vec4 clip=vp*p;
 if(bootVertex)clip.z-=.0002/max(abs(clip.w),1.);
 return clip;
}
]]
local fragment=[[
uniform vec3 snowMul;
uniform vec3 snowAdd;
uniform highp vec4 snow;
varying highp vec4 data;
varying highp vec3 normal;
varying highp float height;
// Plain sneaker sole, without tread or heel divisions.
float boot(vec2 p,float hand){
 float t=clamp((p.y+.070)/.125,0.,1.);
 vec2 spine=vec2(hand*.006*4.*t*(1.-t),mix(-.070,.055,t));
 float width=mix(.030,.042,smoothstep(.25,.85,t));
 return length(p-spine)-width;
}
vec4 effect(vec4 color,Image atlas,vec2 uv,vec2 sc){
 float shade=clamp(.50+.75*max(0.,dot(normalize(normal),normalize(vec3(-.75,.60,.25)))),.5,1.04);
 vec3 base=clamp(vec3(.945,.975,1.)*shade*snowMul+snowAdd,0.,1.);
 float cover=smoothstep(.001,.016,height)*data.y;
 #ifdef SOLE
 {
  float age=snow.y-data.z;
  float fade=clamp(1.-age/(32.-20.*snow.w),0.,1.);
  vec2 p=(uv-.5)*vec2(.14,.29);
  float d=boot(p,data.w);
  float aa=max(fwidth(d),.0006);
  float inside=1.-smoothstep(-aa,aa,d);
  vec3 rgb=base*vec3(.76,.80,.85);
  float a=inside*.80*fade*cover;
  if(a<.006)discard;
  return vec4(rgb,a)*color;
 }
 #else
 if(cover<.006)discard;
 return vec4(base,cover*.985)*color;
 #endif
}
]]
local function fresh()
 local s={heightAt=M.snowHeightAt,depth=0,time=0,active=false,next=1,tiles={},marks={},rows={},scratch={},params={},dirty={},
  cursor=0,sweep=0,probes=0,uploads=0,uploadRanges=0,verticesUploaded=0,draws=0,count=0,footprints=0,
  steps=0,rejectedSteps=0,meshVertices=CAP,meshCards=CARDS}
 for i=1,N*N do s.tiles[i]={on=false,index=i}end
 for i=1,MARKS do s.marks[i]={on=false}end
 for i=1,CAP do s.rows[i]={0,0,0,0,0,-1,0,0,0,0,0};s.scratch[i]=s.rows[i]end
 for i=1,CARDS do s.dirty[i]=true end;s.pending=true
 return s
end
local function markDirty(s,i)s.dirty[i]=true;s.pending=true end
local function dirtyAt(s,x,z)
 local t=s.tiles[slot(x,z)]
 if t.x==x and t.z==z then markDirty(s,t.index)end
end
local function neighborhood(s,x,z)
 for dz=-1,1 do for dx=-1,1 do dirtyAt(s,x+dx,z+dz)end end
end
local function clear(s)
 if s.cleared then return end
 for i=1,N*N do local t=s.tiles[i];t.on=false;t.x=nil;markDirty(s,i)end
 for i=1,MARKS do s.marks[i].on=false;markDirty(s,N*N+(i-1)*2+1);markDirty(s,N*N+(i-1)*2+2)end
 s.x=nil;s.px=nil;s.next=1;s.wasMoving=nil;s.token=nil;s.lastStepX=nil;s.lastStepZ=nil
 s.count=0;s.footprints=0;s.cleared=true
end
local function project(scene,x,z)
 if scene.project then return scene:project(x,z)end
 return scene:nativeToWorld(x,z)
end
-- The nine-by-nine ring stays in the starting map's coordinates.
-- Look up each new tile in the resident owner, without moving collision.
local function owner(view,C,x,z)
 if C.inBounds(x,z)then return C._mapDef,x,z end
 local scene=view.scene
 if host.isExposed or not scene.instanceAt then return end
 local inst,rec,lx,lz=scene:instanceAt(x+.5,z+.5)
 if not inst or not rec or inst.id==scene.rootId then return end
 local source=scene.source
 local def=source and source.maps and source.maps[inst.id]
 if not def then
  for _,e in ipairs(scene.provider and scene.provider.entries or {})do
   if e.id==inst.id then def=e.def;break end
  end
 end
 local l=def and def.midLayout
 if not (l and source and source.isOutdoor and source.isOutdoor(def) and l.collAt
     and lx>=0 and lz>=0 and lx<l.width and lz<l.height)then return end
 return def,floor(lx),floor(lz)
end
local function inspect(s,view,x,z)
 s.cleared=false
 local C=host.collision;local t=s.tiles[slot(x,z)]
 if t.x then neighborhood(s,t.x,t.z)end
 t.on=false;t.x,t.z=x,z;s.probes=s.probes+1;neighborhood(s,x,z)
 local wx,wz=x+s.dx,z+s.dz
 local def,lx,lz=owner(view,C,wx,wz)
 t.owner=def
 local layout=def and def.midLayout
 if not layout then return end
 local coll=layout:collAt(lx,lz)
 if not host.permissions.isWalkable(coll)or host.permissions.isLedge(coll)then return end
 -- Native R/S and Emerald use MB_SHORT_GRASS (7) for the path
 -- across the town line. The live Hoenn collision table can return
 -- the packed 0x107 value. Only accept these exact short grass values.
 local behavior=C.behaviorOn(def,lx,lz)
 if (behavior~=0 and behavior~=7 and behavior~=0x107) or C.isWaterOn(def,lx,lz,coll)then return end
 if host.isExposed and host.isExposed(wx,wz)~=true then return end
 local px,y,pz=project(view.scene,wx+.5,wz+.5)
 if not(finite(px)and finite(y)and finite(pz))then return end
 for k=0,3 do
  local dx,dz=k%2==0 and -.49 or .49,k<2 and -.49 or .49
  local a,h,c=project(view.scene,wx+.5+dx,wz+.5+dz)
  if not(finite(a)and finite(h)and finite(c))or abs(h-y)>.012 or abs(a-px-dx)>.025 or abs(c-pz-dz)>.025 then return end
 end
 t.px,t.y,t.pz,t.on=px-s.dx,y+.006,pz-s.dz,true
 neighborhood(s,x,z)
end
local function admitted(s,x,z,y)
 local t=s.tiles[slot(x,z)]
 return t.on and t.x==x and t.z==z and abs(t.y-y)<.012
end
local function edges(s,t)
 if not t.on then return 15 end
 local bits=0
 for dz=0,1 do for dx=0,1 do
  local good=admitted(s,t.x+dx-1,t.z+dz-1,t.y)and admitted(s,t.x+dx,t.z+dz-1,t.y)
   and admitted(s,t.x+dx-1,t.z+dz,t.y)and admitted(s,t.x+dx,t.z+dz,t.y)
  if not good then bits=bits+2^(dz*2+dx)end
 end end
 return bits
end
-- Evaluate one contact point on the same quarter-cell triangles as the
-- boot shader. No per-frame grid traversal or GPU readback.
local function fract(x)return x-floor(x)end
local function mix(a,b,t)return a+(b-a)*t end
local function curve(x)x=clamp(x);return x*x*(3-2*x)end
-- The GLSL hash takes the fractional part *after* a single-precision
-- multiply. Preserving the extra Lua precision here changes the noise
-- field substantially, even just a few cells from the origin.
local function lattice(x)
 if x==0 then return 0 end
 local _,e=math.frexp(x)
 local unit=math.ldexp(1,e-24)
 local n=x/unit
 local i=floor(n)
 if n-i>.5 or (n-i==.5 and i%2==1)then i=i+1 end
 return fract(i*unit)
end
local function hash(x,z)
 x,z=lattice(x*123.33999633789062),lattice(z*456.2099914550781)
 local d=x*(x+45.32)+z*(z+45.32)
 return fract((x+d)*(z+d))
end
local function noise(x,z)
 local ix,iz=floor(x),floor(z)
 local u,v=curve(x-ix),curve(z-iz)
 return mix(mix(hash(ix,iz),hash(ix+1,iz),u),mix(hash(ix,iz+1),hash(ix+1,iz+1),u),v)
end
local function drift(s,t,u,v)
 local bits=t.bits
 local bank=mix(mix(1-bits%2,1-floor(bits/2)%2,curve(u)),
                mix(1-floor(bits/4)%2,1-floor(bits/8)%2,curve(u)),curve(v))
 if bank==0 then return 0 end
 local x,z=t.px-.5+u,t.pz-.5+v
 local n=.82*noise(x*.64,z*.64)+.18*noise(x*1.07+17.2,z*1.07+8.1)
 local fill=curve((s.depth-(1-n)*.42)/.34)
 local mound=curve((n-.18)/.64)
 local dx,dz=abs(x-s.center[1]),abs(z-s.center[2])
 local falloff=1-curve((max(dx,dz)+.14*min(dx,dz)+noise(x*.81,z*.81)*.82-.40-2.55)/1.45)
 return s.depth*(.028+.36*mound*mound)*fill*bank*falloff
end
function M.snowHeightAt(view,cx,cz,x,z)
 local s=view.snowSurface
 if not(s and s.active and s.center and finite(cx)and finite(cz)and finite(x)and finite(z))then return end
 cx,cz,x,z=cx-s.dx,cz-s.dz,x-s.dx,z-s.dz
 local t=s.tiles[slot(cx,cz)]
 if not(t and t.on and t.bits and t.x==cx and t.z==cz)or t.bits==15 then return end
 local u,v=x-t.px+.5,z-t.pz+.5
 if u<0 or v<0 or u>1 or v>1 then return end
 -- A stationary bird usually asks for the same value on consecutive frames.
 if t.contactX==x and t.contactZ==z and t.contactDepth==s.depth and
    t.contactBits==t.bits and t.contactPX==s.center[1] and t.contactPZ==s.center[2] and
    t.contactY==t.y and t.contactBaseX==t.px and t.contactBaseZ==t.pz then return t.contactTop end
 local i,j=min(3,floor(u*4))*.25,min(3,floor(v*4))*.25
 local f,g=(u-i)*4,(v-j)*4
 local a,c=drift(s,t,i,j),drift(s,t,i+.25,j+.25)
 local h
 if f>g then local b=drift(s,t,i+.25,j);h=a+(b-a)*f+(c-b)*g
 else local d=drift(s,t,i,j+.25);h=a+(c-d)*f+(d-a)*g end
 t.contactX,t.contactZ,t.contactDepth,t.contactBits=x,z,s.depth,t.bits
 t.contactPX,t.contactPZ,t.contactY,t.contactBaseX,t.contactBaseZ=s.center[1],s.center[2],t.y,t.px,t.pz
 t.contactTop=h>.006 and t.y+h or nil
 return t.contactTop
end

local function assets(s)
 if s.mesh then return end
 if not s.shader then
  s.shader=g.newShader(fragment,vertex);s.shader:send('sampleCount',5)
  local define='#define SOLE 1\n'
  s.sole=g.newShader(define..fragment,define..vertex);s.sole:send('sampleCount',3)
 end
 local indices={}
 for card=0,CARDS-1 do
  for z=0,SUB-1 do for x=0,SUB-1 do
   local k=card*CARD_VERTS+z*(SUB+1)+x+1
   indices[#indices+1]=k;indices[#indices+1]=k+1;indices[#indices+1]=k+SUB+2
   indices[#indices+1]=k;indices[#indices+1]=k+SUB+2;indices[#indices+1]=k+SUB+1
  end end
 end
 s.mesh=g.newMesh(format,CAP,'triangles','dynamic');s.mesh:setVertexMap(indices)
end
local function card(s,i,on,x,y,z,rx,rz,dx,dz,kind,bits,birth,hand,originX,originZ)
 local first=(i-1)*CARD_VERTS
 for v=0,SUB do for u=0,SUB do
  local row=s.rows[first+v*(SUB+1)+u+1]
  if on then
   local a,b=(u/SUB*2-1)*rx,(v/SUB*2-1)*rz
   row[1],row[2],row[3]=x+a*dz+b*dx,y,z-a*dx+b*dz
   row[4],row[5],row[6],row[7],row[8],row[9]=u/SUB,v/SUB,kind,bits,birth or 0,hand or 0
   row[10],row[11]=originX or(x-.5),originZ or(z-.5)
  else row[1],row[2],row[3],row[6]=0,0,0,-1 end
 end end
end
local function ground(s,i)
 local t=s.tiles[i];local bits=edges(s,t)
 local changed=not t.uploaded or t.drawOn~=t.on or(t.on and(t.drawX~=t.px or t.drawY~=t.y or t.drawZ~=t.pz or t.bits~=bits))
 t.bits=bits
 if not changed then return false end
 t.uploaded,t.drawOn,t.drawX,t.drawY,t.drawZ=true,t.on,t.px,t.y,t.pz
 card(s,i,t.on,t.px,t.y,t.pz,.5,.5,0,1,0,t.bits)
 -- Existing prints follow an edge-mask revision without touching native terrain.
 for k=1,MARKS do local m=s.marks[k]
  if m.on and m.cellX==t.x and m.cellZ==t.z then
   markDirty(s,N*N+(k-1)*2+1);markDirty(s,N*N+(k-1)*2+2)
  end
 end
 return true
end
local function impression(s,i)
 local k=floor((i-N*N-1)/2)+1;local side=(i-N*N-1)%2==0 and -1 or 1
 local m=s.marks[k];local t=m.on and s.tiles[slot(m.cellX,m.cellZ)]
 local on=m.on and t and t.on and t.x==m.cellX and t.z==m.cellZ
 local x,z=0,0
 if on then
  local across,along=side*.11,side*.19
  x=m.x+across*m.dz+along*m.dx;z=m.z-across*m.dx+along*m.dz
 end
 card(s,i,on,x,on and m.y or 0,z,.07,.145,m.dx or 0,m.dz or 1,1,on and t.bits or 15,m.birth,side,on and(t.px-.5)or 0,on and(t.pz-.5)or 0)
end
local function flush(s)
 if not s.mesh or not s.pending then return end
 local changed=false
 for i=1,CARDS do
  if s.dirty[i]then
   if i<=N*N then
    if not ground(s,i)then s.dirty[i]=false end
   else impression(s,i)end
   changed=changed or s.dirty[i]
  end
 end
 s.pending=false
 if not changed then return end
 local i=1
 while i<=CARDS do
  if s.dirty[i]then
   local a=i
   repeat s.dirty[i]=false;i=i+1 until i>CARDS or not s.dirty[i]
   local first=(a-1)*CARD_VERTS+1;local count=(i-a)*CARD_VERTS
   for j=1,count do s.scratch[j]=s.rows[first+j-1]end
   s.mesh:setVertices(s.scratch,first,count)
   s.uploadRanges=s.uploadRanges+1;s.verticesUploaded=s.verticesUploaded+count
  else i=i+1 end
 end
 s.count=0;s.footprints=0
 for j=1,N*N do if s.tiles[j].on then s.count=s.count+1 end end
 for j=1,MARKS do if s.marks[j].on then s.count=s.count+2;s.footprints=s.footprints+1 end end
 -- Exclude inactive trailing slots without changing card offsets.
 local last=CARDS
 while last>0 and s.rows[(last-1)*CARD_VERTS+1][6]<0 do last=last-1 end
 -- The two draws reuse the same index buffer and updated ranges.
 s.last=last
 s.uploads=s.uploads+1
end
local function prepare(s,view,dt,p,blocked)
 s.active=false
 if blocked or not view.outdoor or view.diveColor or not view.scene then clear(s);return end
 local C=host.collision
 if C._mapId~=view.scene.rootId or not(p and finite(p.x)and finite(p.z))then clear(s);return end
 if not s.state then s.state=lib.require('WeatherState');s.settings=lib.require('Settings')end
 if s.state.level==0 or not s.settings.worldWeatherEnabled()then s.depth=0;clear(s);return end
 local intensity=tonumber(s.state.channel('snow'))or 0;intensity=finite(intensity)and clamp(intensity)or 0
 dt=finite(dt)and max(0,min(.1,dt))or 0;s.time=s.time+dt
 s.depth=clamp(s.depth+dt*(intensity>.015 and intensity/((s.state.id=='BLIZZARD' or s.state.id=='THUNDERSNOW') and 45 or 90) or -1/240))
 if s.depth<=.005 then clear(s);return end
 local f=view.snowFrame or stationary
 if s.epoch~=f.epoch or s.map~=C._mapDef or s.grid~=C._grid or s.generation~=view.scene.generation then
  if not (f.moved and s.epoch==f.epoch)then clear(s)
  else
   -- Recheck ownership for each occupied cell. Never carry a fence base
   -- or a footprint onto a different overlay at a three-map corner.
   for _,t in ipairs(s.tiles)do
    if t.x and (not t.owner or owner(view,C,t.x+f.dx,t.z+f.dz)~=t.owner) then
     if t.on then neighborhood(s,t.x,t.z) end
     t.x=nil;t.on=false
    end
   end
   for k,m in ipairs(s.marks)do
    if m.on then
     local t=s.tiles[slot(m.cellX,m.cellZ)]
     if not t.on or t.x~=m.cellX or t.z~=m.cellZ then
      m.on=false;markDirty(s,N*N+(k-1)*2+1);markDirty(s,N*N+(k-1)*2+2)
     end
    end
   end
   s.next=1;s.px=nil
  end
  s.map,s.grid,s.generation=C._mapDef,C._grid,view.scene.generation
 end
 assets(s)
 if s.epoch~=f.epoch or s.dx~=f.dx or s.dz~=f.dz then
  s.epoch,s.dx,s.dz=f.epoch,f.dx,f.dz
  s.shader:send('snowShift',f.offset);s.sole:send('snowShift',f.offset)
 end
 local x,z=floor(p.x)-s.dx,floor(p.z)-s.dz
 if x~=s.x or z~=s.z then
  if s.x and(abs(x-s.x)>1 or abs(z-s.z)>1)then clear(s)end
  s.x,s.z=x,z;s.next=1
  for i=1,N*N do local t=s.tiles[i]
   if t.on and(abs(t.x-x)>R or abs(t.z-z)>R)then neighborhood(s,t.x,t.z);t.on=false;neighborhood(s,t.x,t.z)end
  end
 end
 local budget=(s.px~=p.x or s.pz~=p.z)and 3 or 4
 while s.next<=#offsets and budget>0 do
  local o=offsets[s.next];s.next=s.next+1;local ix,iz=x+o[1],z+o[2];local t=s.tiles[slot(ix,iz)]
  if t.x~=ix or t.z~=iz then inspect(s,view,ix,iz);budget=budget-1 end
 end
 if s.time>=s.sweep then
  s.sweep=s.time+.25
  for i=1,MARKS do local m=s.marks[i]
   if m.on and(s.time-m.birth>=32-20*intensity or abs(m.cellX-x)>R or abs(m.cellZ-z)>R)then
    m.on=false;markDirty(s,N*N+(i-1)*2+1);markDirty(s,N*N+(i-1)*2+2)
   end
  end
 end
 flush(s)
 if s.px~=p.x or s.pz~=p.z then
  local px,_,pz=project(view.scene,p.x,p.z)
  if not (finite(px) and finite(pz))then return end
  s.px,s.pz=p.x,p.z
  s.center=s.center or {};s.center[1],s.center[2]=px-s.dx,pz-s.dz
  s.shader:send('snowOriginXZ',s.center);s.sole:send('snowOriginXZ',s.center)
 end
 local sky=view.sky and view.sky.clearColor or view.fogColor
 local light=finite(view.snowBrightness)and clamp(view.snowBrightness)
  or(type(sky)=='table'and finite(sky[2])and min(1,.39+max(0,sky[2]))or 1)
 s.params[1],s.params[2],s.params[3],s.params[4]=s.depth,s.time,light,intensity
 if s.depth~=s.sentDepth or s.time~=s.sentTime or light~=s.sentLight or intensity~=s.sentIntensity then
  if s.sentDepth~=s.depth then s.shader:send('snow',s.params)end
  s.sole:send('snow',s.params)
  s.sentDepth,s.sentTime,s.sentLight,s.sentIntensity=s.depth,s.time,light,intensity
 end
 s.active=s.count>0
end
function M.prepare(view,dt,p,blocked)
 local s=view.snowSurface;if not s then s=fresh();view.snowSurface=s end
 if s.error then s.active=false;policy.claim(view,false);return end
 local ok,err=pcall(prepare,s,view,dt,p,blocked)
 if not ok then s.active=false;s.error=tostring(err)end
 policy.claim(view,s.active)
end
local direction={down={0,1},up={0,-1},left={-1,0},right={1,0}}
function M.step(view,e)
 local s=view.snowSurface
 if not(s and s.active and e)then return false end
 if e.onIce or e.biking or e.jumping or e.surfing or not(e.grounded==true and(e.kind=='walk'or e.kind=='run')and e.token~=nil
  and finite(e.x)and finite(e.z)and direction[e.facing])then s.rejectedSteps=s.rejectedSteps+1;return false end
 if s.token==e.token then return false end;s.token=e.token
 local x,z=floor(e.x)-s.dx,floor(e.z)-s.dz
 if s.lastStepX and(abs(x-s.lastStepX)+abs(z-s.lastStepZ)>1 or x==s.lastStepX and z==s.lastStepZ)then
  s.lastStepX,s.lastStepZ=x,z;s.rejectedSteps=s.rejectedSteps+1;return false
 end
 s.lastStepX,s.lastStepZ=x,z
 local t=s.tiles[slot(x,z)]
 if not(t.on and t.x==x and t.z==z)or s.depth<.08 then return false end
 s.cursor=s.cursor%MARKS+1;local m=s.marks[s.cursor];local d=direction[e.facing]
 m.x,m.y,m.z=t.px,t.y,t.pz;m.cellX,m.cellZ,m.birth=x,z,s.time;m.dx,m.dz,m.on=d[1],d[2],true
 s.cleared=false;s.steps=s.steps+1
 markDirty(s,N*N+(s.cursor-1)*2+1);markDirty(s,N*N+(s.cursor-1)*2+2)
 return true
end
function M.observePlayer(view,p)
 local s=view.snowSurface;if not(s and p)then return false end
 local moving=p.moving==true;local x,z=p.targetX or p.cellX,p.targetY or p.cellY
 -- Compare movement in the snow ring's stable coordinate system.
 x,z=x and x-(s.dx or 0),z and z-(s.dz or 0)
 local changed=moving and(not s.wasMoving or x~=s.targetX or z~=s.targetZ)
 s.wasMoving,s.targetX,s.targetZ=moving,x,z
 if not changed then return false end
 s.stepToken=(s.stepToken or 0)+1
 if p.biking or p.surfing or p.jumping or p.surfHopping or p.dismounting then return false end
 s.event=s.event or{};local e=s.event
 e.x,e.z,e.facing=p.prevCellX,p.prevCellY,p.facing;e.token,e.grounded,e.kind=s.stepToken,true,'walk'
 -- tryConnection parks cellX/Y one tile outside the destination.
 -- prevCell still refers to the prior step in the old map's coordinates.
 local d=direction[p.facing]
 if view.snowFrame and view.snowFrame.moved and d and p.cellX and p.cellY
   and p.targetX==p.cellX+d[1] and p.targetY==p.cellY+d[2] then
  e.x,e.z=p.cellX,p.cellY
 end
 return M.step(view,e)
end
local pitch=SUB*SUB*6
local function paint(s,vp)
 -- Geometry, triangle order, lighting and depth state remain identical.
 -- Only the small footprint draw requires the analytic sole distance field.
 local n=s.last or 0
 if n<=0 then return end
 g.setShader(s.shader)
 s.shader:send('vp','row',vp)
 s.mesh:setDrawRange(1,min(n,N*N)*pitch)
 g.draw(s.mesh)
 if n>N*N then
  g.setShader(s.sole)
  s.sole:send('vp','row',vp)
  s.mesh:setDrawRange(N*N*pitch+1,(n-N*N)*pitch)
  g.draw(s.mesh)
 end
end
local function render(s,vp)
 flush(s)
 paint(s,vp)
end
local neutral,zero={1,1,1},{0,0,0}
function M.drawInPass(view,vp)
 local s=view.snowSurface;if not(s and s.active and not s.error and vp)then return 0 end
 local light=view.worldLighting
 local mul,add=light and light.mul or neutral,light and light.add or zero
 if s.mulR~=mul[1] or s.mulG~=mul[2] or s.mulB~=mul[3] then
  s.shader:send('snowMul',mul);s.sole:send('snowMul',mul)
  s.mulR,s.mulG,s.mulB=mul[1],mul[2],mul[3]
 end
 if s.addR~=add[1] or s.addG~=add[2] or s.addB~=add[3] then
  s.shader:send('snowAdd',add);s.sole:send('snowAdd',add)
  s.addR,s.addG,s.addB=add[1],add[2],add[3]
 end
 local ok,err=pcall(render,s,vp)
 if not ok then s.active=false;s.error=tostring(err);policy.claim(view,false);return 0 end
 local n=(s.last or 0)>N*N and 2 or 1;s.draws=s.draws+n;return n
end
function M.preload(view)
 local s=view.snowSurface or fresh();view.snowSurface=s
 if not s.mesh then
  assets(s)
  flush(s)
 end
end
function M.status(view)return view.snowSurface end
function M.release(view)
 policy.claim(view,false);local s=view.snowSurface;view.snowSurface=nil
 if s then if s.mesh then s.mesh:release()end;if s.sole then s.sole:release()end;if s.shader then s.shader:release()end end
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
