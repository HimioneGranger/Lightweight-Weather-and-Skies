-- Stream one record per simulated drop. Each eye expands it using its own eye
-- position and projection. The ordinary rain renderer handles unsupported hosts.
local visuals, buffer, capacity, depth = ...
local M = {}
local rows, dirty, uploaded = {}, true, 0
local quad, instances, shader
local disabled = false
local vertex = [[
#ifdef VERTEX
  extern mat4 vp;
  extern vec3 rainEye;
  extern float rainDepth;
  attribute vec4 DropCenterSize;
  attribute vec3 DropVelocity;
  attribute vec2 DropOpacityTag;
  varying vec4 vDrop;
  vec4 position(mat4 t, vec4 v) {
    vec3 center = DropCenterSize.xyz;
    vec3 delta = rainEye - center;
    float distanceToEye = length(delta);
    if (distanceToEye < 0.001) {
      vDrop = vec4(0.0);
      return vec4(2.0, 2.0, 2.0, 1.0);
    }
    float nearWeight = 1.0 - min(1.0, distanceToEye / rainDepth);
    float size = DropCenterSize.w * (0.40 + nearWeight * 1.35);
    float speed = length(DropVelocity);
    vec3 axis = speed < 0.001 ? vec3(0.0,-1.0,0.0) : DropVelocity / speed;
    float lateral = length(delta.xz);
    vec2 right = lateral < 0.0001 ? vec2(1.0,0.0) : vec2(-delta.z,delta.x) / lateral;
    vec3 point = center + axis * ((v.y*2.0-1.0)*size*1.4);
    point.xz += right * ((v.x*2.0-1.0)*size*0.12);
    vDrop = vec4(v.xy, DropOpacityTag.y, DropOpacityTag.x * (0.35 + nearWeight*0.65));
    return vp * vec4(point,1.0);
  }
#endif
]]
local function release()
  if quad then quad:release(); quad=nil end
  if instances then instances:release(); instances=nil end
  if shader then shader:release(); shader=nil end
  dirty, uploaded = true, 0
end
local function fallback(reason)
  release()
  disabled = true
  print("[rain-instances] using triangle renderer: " .. tostring(reason))
  return false
end
local function initialize()
  local g=love.graphics
  if not g.getSupported().instancing then error("instancing unavailable") end
  local pixel = assert(visuals.shader(""):match("(#ifdef PIXEL.*)"))
  shader = g.newShader(vertex .. pixel)
  shader:send("rainDepth", depth)
  quad = g.newMesh({{"VertexPosition","float",2}}, {{0,0},{1,0},{1,1},{0,1}}, "triangles","static")
  quad:setVertexMap({1,2,3,1,3,4})
  local format = {{"DropCenterSize","float",4},{"DropVelocity","float",3},{"DropOpacityTag","float",2}}
  instances = g.newMesh(format, capacity, "points", "stream")
  for _, attribute in ipairs(format) do quad:attachAttribute(attribute[1],instances,"perinstance") end
  for i=1,capacity do rows[i]={0,0,0,0,0,0,0,0,0} end
end
function M.prepare()
  if disabled then return false end
  if not quad then
    local ok, message=pcall(initialize)
    if not ok then return fallback(message) end
  end
  return true
end
function M.changed() dirty=true end
function M.invalidate()
  release()
  disabled=false
end
local function upload(rain,n)
  for i=1,n do
    local row=rows[i]
    row[1],row[2],row[3],row[4]=rain.x[i],rain.y[i],rain.z[i],rain.size[i]
    row[5],row[6],row[7]=rain.vx[i]+(rain.gx or 0),rain.vy[i]*(rain.scale or 1),rain.vz[i]+(rain.gz or 0)
    local life=rain.life[i]/math.max(0.05,rain.maxLife[i])
    local opacity=rain.a[i]
    if life<0.08 then opacity=opacity*(life/0.08) end
    if life>0.85 then opacity=opacity*(1-(life-0.85)/0.15) end
    row[8],row[9]=opacity,-1-math.floor((rain.seed[i] or 0)*3)
  end
  instances:setVertices(rows,1,n)
  uploaded,dirty=n,false
  buffer.stats.rainInstanceUploads=(buffer.stats.rainInstanceUploads or 0)+1
end
local function draw(rain,n,voxel,beginPass)
  if dirty or n~=uploaded then upload(rain,n) end
  shader:send("rainEye",voxel.eye or buffer.zeroEye)
  beginPass(voxel,shader)
  love.graphics.setColor(1,1,1,1)
  love.graphics.drawInstanced(quad,n)
end
function M.draw(rain,voxel,beginPass,endPass)
  local n=rain.active or 0
  if n<=0 or n>capacity or not voxel or not voxel.vp or not M.prepare() then return false end
  -- Preserve the visibility diagnostic and skip wholly invisible draws. The
  -- GPU clips individual streaks; one eligible sphere suffices to submit.
  buffer.prepareCull(voxel.vp)
  local eye=voxel.eye or buffer.zeroEye
  local visible=false
  for i=1,n do
    local x,y,z=rain.x[i],rain.y[i],rain.z[i]
    local dx,dy,dz=eye[1]-x,eye[2]-y,eye[3]-z
    if dx*dx+dy*dy+dz*dz>=1e-6 and buffer.visibleSphere(x,y,z,rain.size[i]*2.7) then
      visible=true
      break
    end
  end
  if not visible then return true,0 end
  local ok,err=pcall(draw,rain,n,voxel,beginPass)
  endPass(voxel)
  if not ok then return fallback(err) end
  local draws=buffer.stats.rainInstanceDraws or 0
  if draws==0 then print("[rain-instances] active") end
  buffer.stats.rainInstanceDraws=draws+1
  return true,n*6
end
return M
