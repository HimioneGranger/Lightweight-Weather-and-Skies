-- Visual rain deposits. Tile semantics stay with the active game. No collider,
-- extra render target, weather timer or per-eye terrain scan.
-- Instantiated on demand by a compatible Gen 3 view. The host provides
-- map and sprite access. No game data or scene hooks are installed here.
local V,lib,profile=...
local g=love.graphics
local floor,abs,min,max=math.floor,math.abs,math.min,math.max
local M={}
local vertex=[[
uniform mat4 vp;
attribute vec3 RainData;
varying vec3 data;
varying vec3 world;
vec4 position(mat4 unused,vec4 p){
 world=p.xyz; data=RainData;
 return vp*p;
}
]]
local fragment=[[
varying vec3 data;
varying vec3 world;
uniform vec4 rain; // shared time, rain intensity, wet ground, daylight
uniform vec3 eye;
uniform float mirror;
uniform vec4 card;
uniform vec4 rect;
uniform vec2 rightSide;
uniform float sheet;
float puddleMask(vec2 p,float seed){
 float angle=seed*6.2831853;float c=cos(angle);float s=sin(angle);
 vec2 q=vec2(c*p.x-s*p.y,s*p.x+c*p.y);
 float family=floor(seed*6.0);float variation=fract(seed*17.0);
 vec3 params=fract(seed*vec3(23.7,41.3,67.1));float a=params.x;float b=params.y;float d=params.z;
 vec2 original=q;
 q.x=original.x*(.82+a*.36)+original.y*((b-.5)*.50)+(d-.5)*.42*(original.y*original.y-.2);
 q.y=original.y*(.80+b*.40)+original.x*((a-.5)*.30);
 float edge=length(vec2((q.x+.16*q.y)*(1.02+variation*.12),q.y*1.08))-.73;
 if(family>4.5){edge=max(abs(q.x+q.y*.32),abs(q.y-q.x*.23))*.78+length(q)*.22-.70;}
 else if(family>3.5){edge=max(abs(q.x+q.y*.22)*(1.0+q.y*.18),abs(q.y)*1.10)-.68;}
 else if(family>2.5){edge=length(q*vec2(1.02,1.08))-.76;
  if(d>.32){vec2 notch;
   if(a<.33)notch=vec2(-.54-.14*b,(b-.5)*.65);
   else if(a<.67)notch=vec2(.54+.14*b,(b-.5)*.65);
   else notch=vec2((b-.5)*.65,.54+.14*b);
   edge=max(edge,(.12+d*.24)-length(q-notch));}}
 else if(family>1.5){edge=max(max(q.x*.85+q.y*.50,-q.x*.80+q.y*.55),-q.y*.95)+length(q)*.08-.60;}
 else if(family>.5){edge=max(abs(q.x+q.y*.19),abs(q.y-q.x*.13)*1.08)*.72+length(q)*.28-.68;}
 edge+=(.035+d*.045)*sin(q.x*(5.0+b*3.0)+seed*19.0)*sin(q.y*(4.0+a*3.0)+seed*11.0);
 return (1.0-smoothstep(-.025,.055,edge))*(1.0-smoothstep(.89,.99,max(abs(p.x),abs(p.y))))
   *(.90+.10*sin(p.x*3.0+p.y*4.0+seed*7.0));
}

vec4 effect(vec4 color,Image atlas,vec2 p,vec2 sc){
 float seed=data.x;
 bool pool=data.y<0.5;
 float opacity=1.0;
 vec3 rgb=vec3(0.);
 float a=0.;
 vec2 q=p;
 float wet=rain.z;
 if(pool){
  float size=.42+.58*sqrt(wet);
  vec2 pixel=floor(p*data.z*16.+.5)/(data.z*16.);
  opacity=puddleMask(pixel/size,seed)*min(wet*2.,1.);
  if(opacity<.02)discard;
  if(mirror>.5){
   // Reverse the sprite about the ground plane. Intersect this eye's ray
   // with its upright card below the waterline, clipped by the same pool.
   vec2 n=vec2(-rightSide.y,rightSide.x);
   vec3 d=world-eye;
   float denom=dot(n,d.xz);
   if(abs(denom)<.0001)discard;
   float k=dot(n,card.xy-eye.xz)/denom;
   if(k<1.)discard;
   vec2 uv=vec2(.5+dot(eye.xz+k*d.xz-card.xy,rightSide)/card.z,
                (world.y-eye.y-k*d.y)/card.w);
   uv.x+=.014*sin(uv.y*25.+rain.x*5.);
   if(any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))discard;
   vec4 src=Texel(atlas,mix(rect.xy,rect.zw,uv));
   return vec4(src.rgb*vec3(.62,.77,.98)*rain.w,src.a*opacity*.65);
  }
  float sky=1.-clamp(normalize(eye-world).y,0.,1.);
  float thread=step(.89,cos(pixel.y*15.+seed*21.+sin(pixel.x*3.+rain.x)));
  rgb=mix(vec3(.09,.22,.35),vec3(.52,.73,.86),.45+.48*sky)+.16*thread;
  a=(.65+.16*sky)*opacity;
 }
 // Native Emerald impacts. Rain uses 1,4,5 for 3/2/2 ticks. Downpour
 // uses 1,2,3 for 3/3/4 ticks. Other ticks are quiet between impacts.
 float cycle=rain.x*(.72+rain.y+seed*.51)+seed*47.;
 float t=fract(cycle)*60./(.72+rain.y+seed*.51);
 if(rain.y>.015 && t<18.){
  vec2 jitter=fract(vec2(seed*9.7,seed*24.8)+floor(cycle)*vec2(.382,.619))-.5;
  q-=jitter*(pool?.44:1.04);
  q*=data.z;
  float wave=1.-smoothstep(.011,.025,abs(length(q)-(.024+t*.009)));
  float light=wave*(1.-t/18.)*.66;
  bool heavy=rain.y>.66;
  if(sheet>.5 && t<(heavy?10.:7.)){
   float frame=t<3.?1.:(heavy?(t<6.?2.:3.):(t<5.?4.:5.));
   vec2 px=floor(q*32.+vec2(4.,27.));
   if(px.x>=0. && px.x<10. && px.y>=22. && px.y<32.){
    light=max(light,.77*Texel(atlas,(px+vec2(.5,frame*32.+.5))/vec2(16.,192.)).a);
   }
  }
  float glint=opacity*light*sqrt(rain.y);
  rgb=mix(rgb,vec3(.77,.94,1.),glint/max(.001,a+(1.-a)*glint));
  a+=(1.-a)*glint;
 }
 if(a<.01)discard;
 return vec4(rgb*rain.w,a);
}
]]
local function assets(s)
 s.shader=g.newShader(fragment,vertex)
 local cache=V.weatherCache
 local ok,raw=pcall(function()return cache:read('data/generated/gba/weather/rain.rgba')end)
 if ok and type(raw)=='string' and #raw==12288 then
  local im=love.image.newImageData(16,192,'rgba8',raw)
  s.sheet=g.newImage(im);im:release();s.sheet:setFilter('nearest','nearest')
 end
 s.shader:send('sheet',s.sheet and 1 or 0)
end
local function rainState(s)
 if not profile.puddles() then s.wet=0;return 0 end
 if not s.state then
  s.state=lib.require('WeatherState')
  s.settings=lib.require('Settings')
  s.afterStorm=lib.require('QuestAfterStorm')
 end
 if s.state.level==0 then s.wet=0;return 0 end
 local amount=max(s.state.channel('rain'),s.afterStorm.rain or 0)
 if amount<=.015 and s.wet==0 then return 0 end
 if not s.settings.worldWeatherEnabled() then s.wet=0;return 0 end
 return max(0,min(1,amount))
end
local function hash(x,z)
 local a=math.sin(x*127.1+z*311.7)*43758.5453
 return a-floor(a)
end
local function project(scene,x,z)
 if scene.project then return scene:project(x,z)end
 return scene:nativeToWorld(x,z)
end
local function owner(scene,C,x,z)
 if C.inBounds(x,z) then
  return C._mapDef,x,z,scene.cache and scene.cache[scene.rootId]
 end
 if scene.instanceAt then
  local inst,rec,lx,lz=scene:instanceAt(x,z)
  if inst then
   local def=scene.source and scene.source.maps and scene.source.maps[inst.id]
   if not def and scene.provider then
    for _,e in ipairs(scene.provider.entries or {})do if e.id==inst.id then def=e.def;break end end
   end
   return def,lx,lz,rec
  end
 elseif scene.placed then
  for _,p in ipairs(scene.placed)do
   local rec=not p.border and scene.cache[p.key]
   if rec and rec.w and rec.heightFn then
    local lx,lz=x-p.ox,z-p.oy
    if lx>=0 and lx<rec.w and lz>=0 and lz<rec.h then return p.def,lx,lz,rec end
   end
  end
 end
end
local function inspect(s,scene,C,x,z,i)
 local slot=s.tiles[i]
 if not slot then slot={};s.tiles[i]=slot end
 slot.x,slot.z=x,z
 if slot.on then s.dirty=true;slot.on=false end
 local def,lx,lz,rec=owner(scene,C,x,z)
 local layout=def and def.midLayout
 if not layout or lx>=layout.width or lz>=layout.height then return end
 local coll=layout:collAt(lx,lz)
 local b=C.behaviorOn(def,lx,lz)
 local water=C.isWaterOn(def,lx,lz,coll) or b==0x16 or b==0x17
 local seed=hash(lx,lz)
 if water then
  if C.isWaterfall(b) or C.isFortreeBridge(b) then return end
  if rec and rec.blueWater then
   local d=rec.blueWater;local k=lz*d.w+lx
   if d.rocks[k] or d.deck[k] then return end
  end
 else
  if b~=0 or not s.permissions.isWalkable(coll) or s.permissions.isLedge(coll) or hash(lx-79,lz+149)>.36 then return end
 end
 local cx,cy,cz=project(scene,x+.5,z+.5)
 if not cx or not cy or cy~=cy then return end
 for k=0,3 do
  local dx,dz=k%2==0 and -.40 or .40,k<2 and -.40 or .40
  local a,h,c=project(scene,x+.5+dx,z+.5+dz)
  if not a or not h or abs(h-cy)>.012 or abs(a-cx-dx)>.025 or abs(c-cz-dz)>.025 then return end
 end
 local r=water and .49 or .31+.17*hash(lx+73,lz+111)
 slot.px=cx+(.49-r)*(hash(lx-1,lz+7)*2-1)
 slot.pz=cz+(.49-r)*(hash(lx+11,lz-9)*2-1)
 slot.y=cy+(water and .016 or .011)
 slot.r,slot.seed,slot.water,slot.on=r,seed,water,true
 s.dirty=true
end
local N=13
local offsets={}
for z=-6,6 do for x=-6,6 do offsets[#offsets+1]={x,z,x*x+z*z}end end
table.sort(offsets,function(a,b)return a[3]<b[3]end)
local format={{'VertexPosition','float',3},{'VertexTexCoord','float',2},{'RainData','float',3}}
local function upload(s)
 s.count,s.pools,s.water=0,0,0
 for i=1,N*N do
  local t=s.tiles[i]
  if t and t.on then
   local k=s.count*4
   t.first=s.count*6+1
   s.count=s.count+1
   if t.water then s.water=s.water+1 else s.pools=s.pools+1;s.pool[s.pools]=t end
   for j=1,4 do
    local u,v=(j==1 or j==4)and -1 or 1,j<=2 and -1 or 1
    local a=s.rows[k+j] or {};s.rows[k+j]=a
    a[1],a[2],a[3]=t.px+u*t.r,t.y,t.pz+v*t.r
    a[4],a[5],a[6],a[7],a[8]=u,v,t.seed,t.water and 1 or 0,t.r
   end
  end
 end
 if s.count>0 then
  if not s.mesh then
   local indices={}
   for i=0,N*N-1 do
    local k=i*4
    for _,j in ipairs({1,2,3,1,3,4})do indices[#indices+1]=k+j end
   end
   s.mesh=g.newMesh(format,N*N*4,'triangles','dynamic')
   s.mesh:setVertexMap(indices)
  end
  s.mesh:setVertices(s.rows,1,s.count*4)
 end
 s.dirty=false
end
local function prepare(s,view,dt,p)
 local scene=view.scene
 local rain=rainState(s)
 if rain<=.015 and s.wet<=0 then return end
 s.collision=s.collision or V.collision
 s.permissions=s.permissions or V.permissions
 local C=s.collision
 if C._mapId~=scene.rootId then return end
 if not s.shader then assets(s)end
 dt=min(.1,max(0,dt or 0))
 local target=rain>.015 and math.sqrt(rain) or 0
 s.wet=s.wet+min(dt/1.6,max(-dt/3.4,target-s.wet))
 if s.wet<=0 then return end
 s.time=s.time+dt
 local x,z=floor(p.x),floor(p.z)
 local stamp=scene.instances or scene.placed
 if s.map~=C._mapDef or s.grid~=C._grid or scene.generation~=s.gen or s.nearby~=#stamp then
  s.nearby=#stamp
  s.tiles={};s.dirty=true;s.map=C._mapDef;s.grid=C._grid;s.gen=scene.generation;s.x=nil
 end
 if x~=s.x or z~=s.z then
  s.next=1;s.x,s.z=x,z
  -- Drop stale slots immediately on teleport or reversal.
  for _,t in pairs(s.tiles)do
   if t.on and (abs(t.x-x)>6 or abs(t.z-z)>6) then t.on=false;t.x=nil;s.dirty=true end
  end
 end
 local budget=24
 while s.next<=#offsets and budget>0 do
  local step=offsets[s.next];s.next=s.next+1
  local ix,iz=x+step[1],z+step[2]
  local i=(ix%N)*N+(iz%N)+1
  local prev=s.tiles[i]
  if not prev or prev.x~=ix or prev.z~=iz then
   inspect(s,scene,C,ix,iz,i)
   budget=budget-1
  end
 end
 if s.dirty then upload(s)end
 if s.count==0 then return end
 local sky=view.sky and view.sky.clearColor or view.fogColor
 local brightness=sky and min(1,.39+sky[2]) or 1
 local u=s.params
 u[1],u[2],u[3],u[4]=s.time,rain,s.wet,brightness
 s.shader:send('rain',u)
 s.active=true
end
function M.prepare(view,dt,p,blocked)
 local s=view.rainSurface
 if not s then
  s={time=0,wet=0,params={},tiles={},rows={},eye={},card={},rect={},side={},pool={}}
  view.rainSurface=s
 end
 s.active=false
 if s.error then return end
 if blocked or not view.outdoor or view.diveColor then
  s.wet=0;s.map=nil;s.grid=nil;return
 end
 local ok,err=pcall(prepare,s,view,dt,p)
 if not ok then s.error=tostring(err);print('[RainSurface] '..s.error)end
end
local function actor(b,i)
 if b.cardUploads then
  local u=b.cardUploads[i]
  if u and (b.cardA[i] or 1)>.9 then
   return b.meshes[i]:getTexture(),u[1],u[2],u[3],u[4],u[5],u[6],u[7],u[10],u[9],u[8]
  end
 elseif b.batchMode then
  local j=(i-1)*4
  if b.gpuCards then
   local a,c,d,r=b.packed[j+1],b.packed[j+2],b.packed[j+3],b.packed[j+4]
   return b.cardImage[i],a[1],a[3],d[1],d[2],a[2],c[2],r[1],r[2],r[3],r[4]
  end
  local a,c=b.rows[j+1],b.rows[j+3]
  return b.cardImage[i],a[1],a[3],c[1],c[3],a[2],c[2],a[4],a[5],c[4],c[5]
 elseif b.meshes and b.meshes[i] then
  local m=b.meshes[i]
  local x,y,z,u,v=m:getVertex(1)
  local xx,h,zz,uu,vv=m:getVertex(3)
  return m:getTexture(),x,z,xx,zz,y,h,u,v,uu,vv
 end
end
local function mirrors(s,b)
 local n=0
 if not b or s.pools==0 or b.count==0 then return n end
 local sh,m=s.shader,s.mesh
 for i=1,b.count do
  local img,x,z,u,v,y,h,l,bottom,r,top=actor(b,i)
  if img and i~=b.surfSlot and h>y+.1 then
   local cx,cz=(x+u)*.5,(z+v)*.5
   local w=math.sqrt((x-u)^2+(z-v)^2)
   local dx,dz=s.eye[1]-cx,s.eye[3]-cz
   local dist=dx*dx+dz*dz
   if w>.01 and dist<42 and dist>.005 and s.eye[2]>y then
    local k=(h-y)/(s.eye[2]-y+h-y)
    local tx,tz=dx*k,dz*k
    local len=tx*tx+tz*tz
    local sent=false
    for j=1,s.pools do
     local t=s.pool[j]
     if abs(t.y-y)<.12 then
      local ax,az=t.px-cx,t.pz-cz
      local a=min(1,max(0,(ax*tx+az*tz)/len))
      if (ax-a*tx)^2+(az-a*tz)^2 < (t.r*1.3+w*.5)^2 then
       if not sent then
        s.card[1],s.card[2],s.card[3],s.card[4]=cx,cz,w,h-y
        s.rect[1],s.rect[2],s.rect[3],s.rect[4]=l,bottom,r,top
        s.side[1],s.side[2]=(u-x)/w,(v-z)/w
        sh:send('mirror',1);sh:send('card',s.card);sh:send('rect',s.rect);sh:send('rightSide',s.side)
        m:setTexture(img);sent=true
       end
       m:setDrawRange(t.first,6);g.draw(m);n=n+1
       if n==8 then return n end
      end
     end
    end
   end
  end
 end
 return n
end
local function draw(s,view,vp,x,y,z)
 local sh,m=s.shader,s.mesh
 s.eye[1],s.eye[2],s.eye[3]=x,y,z
 g.setShader(sh);g.setDepthMode('lequal',false);g.setMeshCullMode('none')
 g.setBlendMode('alpha','alphamultiply');g.setColor(1,1,1,1)
 sh:send('vp','row',vp);sh:send('eye',s.eye);sh:send('mirror',0)
 m:setTexture(s.sheet);m:setDrawRange(1,s.count*6);g.draw(m)
 s.mirrors=0
 if profile.mirrors() and (not V.options or V.options:get('water_reflections')~=false) then
  s.mirrors=mirrors(s,view.billboards)
 end
 m:setTexture(s.sheet)
 return 1+s.mirrors
end
function M.draw(view,vp,...)
 local s=view.rainSurface
 if not s or not s.active then return 0 end
 g.push('all')
 local ok,n=pcall(draw,s,view,vp,...)
 g.pop()
 if ok then return n end
 s.active=false;s.error=tostring(n);print('[RainSurface] '..s.error);return 0
end
function M.release(view)
 local s=view.rainSurface;view.rainSurface=nil
 if s then
  if s.mesh then s.mesh:release()end
  if s.shader then s.shader:release()end
  if s.sheet then s.sheet:release()end
 end
end
return M
