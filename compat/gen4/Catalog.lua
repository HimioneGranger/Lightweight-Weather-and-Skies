-- From the shared NightSky star generator. See THIRD_PARTY_NOTICES.md.
local STARS = {}

do
  local function hash(n)
    local x = math.sin(n * 127.1) * 43758.5453
    return x - math.floor(x)
  end

  -- Natural distribution: clustered bands + sparse voids, full 360° azimuth.
  -- Population ~2× prior (640 → 1280). Base alpha slightly reduced so 2×
  -- count does not over-brighten the sky.
  local N = 1280
  for i = 1, N do
    local az = hash(i * 3.17) * math.pi * 2
    local band = hash(i * 0.41)
    local el
    if band < 0.55 then
      el = (0.02 + hash(i * 7.91) * 0.55) * (math.pi * 0.5)
    elseif band < 0.82 then
      el = (0.45 + hash(i * 9.3) * 0.50) * (math.pi * 0.5)
    else
      el = (hash(i * 5.1) * 0.12 - 0.04) * (math.pi * 0.5)
    end
    local ce, se = math.cos(el), math.sin(el)
    local dx = math.sin(az) * ce
    local dy = se
    local dz = math.cos(az) * ce
    local L = math.sqrt(dx * dx + dy * dy + dz * dz)
    if L > 1e-8 then dx, dy, dz = dx / L, dy / L, dz / L end

    local mag = hash(i * 11.3)
    -- Slightly lower peak alpha than 640-star field (richer, not washed out)
    local bright = 0.42 + (1 - mag) * 0.40
    STARS[i] = {
      id = i,
      dx = dx, dy = dy, dz = dz,
      az = az, el = el,
      size = 0.40 + (1 - mag) * 1.55 + hash(i * 2.7) * 0.35,
      a = bright,
      r = 0.86 + hash(i * 2.1) * 0.14,
      g = 0.88 + hash(i * 4.3) * 0.12,
      b = 0.94 + hash(i * 6.7) * 0.06,
      tw = 0.35 + hash(i * 13.7) * 2.2,
      tw2 = 0.15 + hash(i * 23.3) * 0.9,
      phase = hash(i * 19.1) * math.pi * 2,
      phase2 = hash(i * 29.7) * math.pi * 2,
      twDepth = 0.12 + hash(i * 31.1) * 0.28,
      hideNearBuilding = false,  -- set below (spatially balanced)
    }
  end
end
return STARS
