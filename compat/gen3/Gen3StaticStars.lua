-- Immutable per-LOD catalog. Keep the draw order of the dynamic sky:
-- ordinary stars, planet discs and cores, constellation points. Meteors
-- remain real time and are submitted separately by NightSky.
local baseShader = ...
local g=love.graphics
local format={
 {"VertexPosition","float",3},{"VertexColor","float",4},{"VertexTexCoord","float",2},
 {"StarCorner","float",3},{"StarShape","float",4},{"StarWaves","float",4}
}
local vertex=[[
varying vec4 vColor;
#ifdef VERTEX
uniform highp mat4 vp;
uniform highp vec3 eye;
uniform highp vec4 vault; // cos, sin, radius, minimum half-size
uniform highp vec4 lightData; // size, catalog brightness, building light, time
uniform highp vec4 fadeData; // night, planet alpha, half-scale, twinkle
uniform highp vec3 cameraRight;
uniform highp vec3 cameraUp;
attribute vec3 StarCorner;
attribute vec4 StarShape; // size, building mask or alpha, waves, type
attribute vec4 StarWaves;
vec4 position(mat4 transform_projection, vec4 v) {
  highp vec3 ray=v.xyz*vault.z;
  float kind=StarShape.w;
  float alpha=VertexColor.a;
  float wave=1.0;
  if ((kind<0.5 && fadeData.w>0.5) || kind>2.5) {
    highp vec2 tw=sin(lightData.w*StarWaves.xy+StarWaves.zw);
    wave=clamp(1.0+StarShape.z*dot(tw,vec2(0.3575,0.1575)),0.35,1.25);
  }
  if (kind<0.5) {
    float building=mix(1.0,lightData.z,StarShape.y);
    if (building<=0.02) return vec4(2.0,2.0,2.0,1.0);
    alpha*=lightData.y*building*wave;
    ray+=StarCorner*max(StarShape.x*lightData.x,vault.w);
  } else if (kind<2.5) {
    alpha*=fadeData.y;
    ray+=StarCorner*max(StarShape.x*fadeData.z,vault.w)*(kind>1.5?0.4:1.0);
  }
  highp vec3 rotated=vec3(ray.x*vault.x+ray.z*vault.y,ray.y,-ray.x*vault.y+ray.z*vault.x);
  if (kind>2.5) {
    rotated+=(cameraRight*StarCorner.x+cameraUp*StarCorner.y)*StarShape.x;
    alpha=min(1.0,alpha*fadeData.x*(0.85+0.15*wave)*1.15)*StarShape.y;
  }
  vColor=vec4(VertexColor.rgb,alpha);
  highp vec4 clip=vp*vec4(eye+rotated,1.0);
  if(clip.w>0.0)clip.z=clip.w*0.999999;
  return clip;
}
#endif
]]
-- The original fragment shader multiplies the same interpolated color twice.
local pixel=assert(baseShader:match("(#ifdef PIXEL.*)"))
local rendered,count=pixel:gsub("return vColor %* color %*","return vColor * vColor *")
assert(count==1)
local shader,mesh,lastStep,lastPlanets,lastFade,lastOutline,mainCount,allCount,range
local disabled=false
local vault,light,fade={},{},{}
local function prepare(stars,step,horizon,planets,nPlan,outline)
 if not shader then shader=g.newShader(vertex..rendered) end
 local verts,idx={},{}
 local function quad(s,kind,size,mask,a,white)
  local x,y,z=s.dx,s.dy,s.dz
  local len=math.sqrt(x*x+z*z)
  local rx,rz=1,0
  if len>1e-6 then rx,rz=-z/len,x/len end
  local ux,uy,uz=y*rz,z*rx-x*rz,-y*rx
  local first=#verts+1
  local function corner(u,v)
   local r,t=u*2-1,v*2-1
   local cx,cy,cz=r*rx+t*ux,t*uy,r*rz+t*uz
   if kind==3 then cx,cy,cz=r,t,0 end
   verts[#verts+1]={x,y,z,white and 1 or s.r,white and 1 or s.g,white and 1 or s.b,a,u,v,
    cx,cy,cz,size,mask,s.twDepth or .2,kind,s.tw or 1,s.tw2 or .4,s.phase or 0,s.phase2 or 1}
  end
  corner(0,0);corner(1,0);corner(1,1);corner(0,1)
  local i=#idx
  idx[i+1],idx[i+2],idx[i+3]=first,first+1,first+2
  idx[i+4],idx[i+5],idx[i+6]=first,first+2,first+3
 end
 for i=1,#stars,step do
  local s=stars[i]
  local ok,hf=true,1
  if horizon then ok,hf=pcall(horizon,s.dy) end
  if not ok or hf==nil then hf=1 end
  if hf>=.02 then quad(s,0,math.max(.5,s.size*.55),s.hideNearBuilding and 1 or 0,s.a*hf) end
 end
 for i=1,nPlan do
  local p=planets[i]
  quad(p,1,p.size*.55,0,p.a)
  if step<=2 then quad(p,2,p.size*.55,0,p.a*.5,true) end
 end
 mainCount=#idx
 if outline then
  for _,s in ipairs(outline) do
   local size=math.max(1.2,(s.size or 2.8)*.7)
   quad(s,3,size*1.35,.45,s.a or 1);quad(s,3,size,1,s.a or 1)
   if s.primary then quad(s,3,size*.4,1,s.a or 1,true) end
  end
 end
 allCount=#idx
 local nextMesh=g.newMesh(format,verts,"triangles","static")
 nextMesh:setVertexMap(idx)
 if mesh then mesh:release() end
 mesh,lastStep,lastPlanets,lastFade,lastOutline,range=nextMesh,step,nPlan,horizon,outline,nil
end
local function submit(v,right,up,visibleCount)
 if range~=visibleCount then mesh:setDrawRange(1,visibleCount);range=visibleCount end
 g.setBlendMode("add","alphamultiply");g.setDepthMode("lequal",false)
 g.setColor(1,1,1,1);g.setShader(shader)
 shader:send("vp","row",v.vp);shader:send("eye",v.eye)
 shader:send("vault",vault);shader:send("lightData",light);shader:send("fadeData",fade)
 if visibleCount>mainCount then shader:send("cameraRight",right);shader:send("cameraUp",up) end
 g.draw(mesh)
end
return function(stars,v,t,step,radius,size,half,minSize,brightness,building,angle,waves,horizon,
                planets,nPlan,night,scale,outline,drawOutline,right,up)
 if disabled then return false end
 if not mesh or step~=lastStep or nPlan~=lastPlanets or horizon~=lastFade or outline~=lastOutline then
  local ok,why=pcall(prepare,stars,step,horizon,planets,nPlan,outline)
  if not ok then disabled=true;print("[weather] dynamic catalog fallback: "..tostring(why));return false end
 end
 local n=drawOutline and allCount or mainCount
 if n==0 then return false end
 vault[1],vault[2],vault[3],vault[4]=math.cos(angle),math.sin(angle),radius,minSize
 light[1],light[2],light[3],light[4]=size*half,scale*night*brightness,building,t
 fade[1],fade[2],fade[3],fade[4]=night,scale*night,half,waves and 1 or 0
 g.push("all")
 local ok,why=pcall(submit,v,right,up,n)
 g.pop()
 if not ok then disabled=true;print("[weather] dynamic catalog fallback: "..tostring(why));return false end
 return true
end
