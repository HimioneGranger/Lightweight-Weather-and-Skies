-- One indexed mesh, updated once per simulation step, projected per eye.
local dust = ...
local field=dust.new()
local pass={count=0}
local mesh, shader, serial, map, tier
local points, indices={},{}
local fmt={{"VertexPosition","float",3},{"DustCorner","float",4}}
local source=[[
#ifdef VERTEX
extern mat4 vp;
attribute vec4 DustCorner;
varying vec3 mote;
vec4 position(mat4 transform, vec4 center) {
  mote=vec3(DustCorner.xy,DustCorner.w);
  vec4 p=vp*center;
  // Project in world units, without rotating the center with the camera.
  p.xy+=DustCorner.xy*DustCorner.z*vec2(length(vec3(vp[0].x,vp[1].x,vp[2].x)),
                                      length(vec3(vp[0].y,vp[1].y,vp[2].y)));
  return p;
}
#endif
#ifdef PIXEL
varying vec3 mote;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 screen) {
  float f=max(0.,1.-dot(mote.xy,mote.xy));
  return vec4(.94,.86,.70,mote.z*f*f)*color;
}
#endif
]]
local function init(g)
  shader=g.newShader(source)
  mesh=g.newMesh(fmt,384,"triangles","stream")
  for i=1,96 do
    local k=(i-1)*4
    for j=1,4 do
      points[k+j]={0,0,0,(j==1 or j==4) and -1 or 1,j<3 and -1 or 1,0,0}
    end
    local m=(i-1)*6
    indices[m+1],indices[m+2],indices[m+3]=k+1,k+2,k+3
    indices[m+4],indices[m+5],indices[m+6]=k+1,k+3,k+4
  end
  mesh:setVertexMap(indices)
end
local cursor
local function add(x,y,z,r,a)
  for i=cursor+1,cursor+4 do
    local p=points[i]
    p[1],p[2],p[3],p[6],p[7]=x,y,z,r,a
  end
  cursor=cursor+4
end
function pass.reset()
  field.reset()
  serial,map,tier,pass.count=nil,nil,nil,0
end
function pass.draw(v,scene,tick,dt,quality)
  if not (v and v.vp and v.eye) then return end
  local g=love.graphics
  if not mesh then init(g) end
  if serial~=tick or map~=scene.mapId or quality~=tier then
    local e=v.eye
    pass.count=field.update(dt,scene.mapId,e[1],e[2],e[3],quality=="lite")
    if pass.count>0 then
      cursor=0
      field.volume(add)
      mesh:setVertices(points,1,cursor)
      mesh:setDrawRange(1,pass.count*6)
    end
    serial,map,tier=tick,scene.mapId,quality
  end
  if pass.count==0 then return end
  g.setDepthMode("lequal",false)
  g.setMeshCullMode("none")
  g.setBlendMode("alpha","alphamultiply")
  g.setColor(1,1,1,1)
  g.setShader(shader)
  shader:send("vp",v.vp)
  g.draw(mesh)
end
return pass
