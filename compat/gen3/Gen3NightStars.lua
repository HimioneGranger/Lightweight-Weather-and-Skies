-- Gen 3 CPU/allocation adapter. The shared catalog, per-eye sphere build,
-- projection, fades and shader remain NightSky's original implementation.
-- Scratch axes are consumed immediately by pushQuad; never export them as
-- permanent directions or reuse completed first-eye vertices in another eye.
local M = {}
local pool = {}
local right, up = { 0, 0, 0 }, { 0, 0, 0 }

function M.tangentAxes(dx, dy, dz)
  local len = math.sqrt(dx * dx + dz * dz)
  local rx, rz = 1, 0
  if len > 1e-6 then rx, rz = -dz / len, dx / len end
  right[1], right[2], right[3] = rx, 0, rz
  up[1], up[2], up[3] = dy * rz, dz * rx - dx * rz, -dy * rx
  return right, up
end

local function corner(verts, n, cx, cy, cz, ox, oy, oz, r, g, b, a, u, vCoord)
  local v = pool[n]
  if not v then v = {}; pool[n] = v end
  v[1], v[2], v[3] = cx + ox, cy + oy, cz + oz
  v[4], v[5], v[6], v[7] = r, g, b, a
  v[8], v[9] = u, vCoord
  verts[n] = v
end

function M.pushQuad(verts, n, cx, cy, cz, half, axisR, axisU, r, g, b, a)
  local hx, hy, hz = axisR[1] * half, axisR[2] * half, axisR[3] * half
  local vx, vy, vz = axisU[1] * half, axisU[2] * half, axisU[3] * half
  corner(verts, n + 1, cx, cy, cz, -hx - vx, -hy - vy, -hz - vz, r, g, b, a, 0, 0)
  corner(verts, n + 2, cx, cy, cz,  hx - vx,  hy - vy,  hz - vz, r, g, b, a, 1, 0)
  corner(verts, n + 3, cx, cy, cz,  hx + vx,  hy + vy,  hz + vz, r, g, b, a, 1, 1)
  corner(verts, n + 4, cx, cy, cz, -hx - vx, -hy - vy, -hz - vz, r, g, b, a, 0, 0)
  corner(verts, n + 5, cx, cy, cz,  hx + vx,  hy + vy,  hz + vz, r, g, b, a, 1, 1)
  corner(verts, n + 6, cx, cy, cz, -hx + vx, -hy + vy, -hz + vz, r, g, b, a, 0, 1)
  return n + 6
end
function M.pushIndexedQuad(verts, n, cx, cy, cz, half, axisR, axisU, r, g, b, a)
  local hx, hy, hz = axisR[1] * half, axisR[2] * half, axisR[3] * half
  local vx, vy, vz = axisU[1] * half, axisU[2] * half, axisU[3] * half
  corner(verts, n + 1, cx, cy, cz, -hx - vx, -hy - vy, -hz - vz, r, g, b, a, 0, 0)
  corner(verts, n + 2, cx, cy, cz,  hx - vx,  hy - vy,  hz - vz, r, g, b, a, 1, 0)
  corner(verts, n + 3, cx, cy, cz,  hx + vx,  hy + vy,  hz + vz, r, g, b, a, 1, 1)
  corner(verts, n + 4, cx, cy, cz, -hx + vx, -hy + vy, -hz + vz, r, g, b, a, 0, 1)
  return n + 4
end

-- The private catalog is finite. Reuse its tangent-frame corner offsets when
-- the vault and projection repeat. A continuously advancing clock keeps the
-- direct path and never writes 427 cache entries per frame.
local shapes, revision = {}, 0
local lastAngle, lastRadius, lastSize, lastFov, lastHeight
local fillBudget = 0
function M.repeatedProjection(angle, radius, size, fov, height)
  -- Populate gradually when entering a new sky or after changing projection.
  fillBudget = 24
  if angle == lastAngle and radius == lastRadius and size == lastSize
      and fov == lastFov and height == lastHeight then return true end
  lastAngle, lastRadius, lastSize, lastFov, lastHeight = angle, radius, size, fov, height
  revision = revision + 1
  return false
end

function M.shapeFor(index, star, angle, radius, size, camera, rotateY, packetStarHalf)
  local p = shapes[index]
  if p and p.revision == revision and p.dx == star.dx and p.dy == star.dy
      and p.dz == star.dz and p.size == star.size then return p end
  if fillBudget == 0 then return nil end
  fillBudget = fillBudget - 1
  if not p then p = {}; shapes[index] = p end
  local dx, dy, dz = rotateY(star.dx, star.dy, star.dz, angle)
  p.dx, p.dy, p.dz, p.size = star.dx, star.dy, star.dz, star.size
  p.x, p.y, p.z = dx * radius, dy * radius, dz * radius
  local half = packetStarHalf(math.max(0.5, star.size * 0.55) * size, radius, camera)
  local r, u = M.tangentAxes(dx, dy, dz)
  local hx, hy, hz = r[1] * half, r[2] * half, r[3] * half
  local vx, vy, vz = u[1] * half, u[2] * half, u[3] * half
  p[1], p[2], p[3] = -hx-vx, -hy-vy, -hz-vz
  p[4], p[5], p[6] =  hx-vx,  hy-vy,  hz-vz
  p[7], p[8], p[9] =  hx+vx,  hy+vy,  hz+vz
  p[10],p[11],p[12] = -hx+vx, -hy+vy, -hz+vz
  p.revision = revision
  return p
end

function M.pushShape(verts, n, eye, p, s, a)
  local x, y, z = eye[1]+p.x, eye[2]+p.y, eye[3]+p.z
  local r, g, b = s.r, s.g, s.b
  corner(verts, n+1, x,y,z, p[1], p[2], p[3], r,g,b,a, 0,0)
  corner(verts, n+2, x,y,z, p[4], p[5], p[6], r,g,b,a, 1,0)
  corner(verts, n+3, x,y,z, p[7], p[8], p[9], r,g,b,a, 1,1)
  corner(verts, n+4, x,y,z, p[10],p[11],p[12], r,g,b,a, 0,1)
  return n + 4
end

-- The star and planet quads are tangent to their fixed sky directions.
-- Their eye-dependent term is one translation. Keep that prefix in the
-- mesh for the other eye in this prepared stereo frame.
local StereoCatalog = {}
StereoCatalog.__index = StereoCatalog

function M.stereoCatalog()
  return setmetatable({ origin = {}, vp = {}, tail = {} }, StereoCatalog)
end

function StereoCatalog:beginEye(frame, mesh, voxel, t, visibility, step, radius, scale,
    angle, size, brightness, building, lod, horizonFade, debugStars)
  if frame and mesh and mesh == self.mesh and frame == self.frame and self.voxel == voxel
      and self.t == t and self.visibility == visibility and self.step == step
      and self.radius == radius and self.scale == scale and self.angle == angle
      and self.size == size and self.brightness == brightness and self.building == building
      and self.twinkle == lod.twinkle and self.planets == lod.maxPlanets
      and self.fov == voxel.fov and self.height == voxel.viewportHeight
      and self.horizonFade == horizonFade and self.debugStars == debugStars then
    return self.count
  end
  self.mesh, self.frame = nil, frame
  if frame then
    self.voxel, self.t, self.visibility, self.step = voxel, t, visibility, step
    self.radius, self.scale, self.angle, self.size = radius, scale, angle, size
    self.brightness, self.building = brightness, building
    self.twinkle, self.planets = lod.twinkle, lod.maxPlanets
    self.fov, self.height = voxel.fov, voxel.viewportHeight
    self.horizonFade, self.debugStars = horizonFade, debugStars
  end
end

function StereoCatalog:savePrefix(count, eye)
  self.count = count
  self.origin[1], self.origin[2], self.origin[3] = eye[1], eye[2], eye[3]
end

function StereoCatalog:translatedMatrix(vp, eye)
  local out, origin = self.vp, self.origin
  local x, y, z = eye[1]-origin[1], eye[2]-origin[2], eye[3]-origin[3]
  for row = 1, 16, 4 do
    local a, b, c = vp[row], vp[row+1], vp[row+2]
    out[row], out[row+1], out[row+2] = a, b, c
    out[row+3] = a*x + b*y + c*z + vp[row+3]
  end
  return out
end

function StereoCatalog:uploadTail(mesh, vertices, first, count)
  if first == count then return true end
  local tail, n = self.tail, count-first
  for i = 1, n do tail[i] = vertices[first+i] end
  for i = n+1, #tail do tail[i] = nil end
  return pcall(mesh.setVertices, mesh, tail, first+1)
end

-- A four-corner star has the exact triangle order of the expanded form.
function M.newIndexedMesh(format, verts)
  local mesh = love.graphics.newMesh(format, verts, "triangles", "stream")
  local indices = {}
  for first = 1, #verts, 4 do
    local i = #indices
    indices[i+1], indices[i+2], indices[i+3] = first, first+1, first+2
    indices[i+4], indices[i+5], indices[i+6] = first, first+2, first+3
  end
  mesh:setVertexMap(indices)
  return mesh
end
return M
