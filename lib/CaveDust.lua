-- Deterministic room-local air. Renderer units are 16 per tile.
-- Caller supplies the same midpoint for both eyes and advances once per tick.
local Dust = {}
local sin,cos = math.sin,math.cos
local function hash(i)
  local h = sin(i*127.1)*43758.5453
  return h-math.floor(h)
end

function Dust.isCave(scene)
  if not scene or scene.visible~="world" or not scene.indoors or scene.outdoor then return false end
  if type(scene.cave)=="boolean" then return scene.cave==true end
  if scene.environment=="CAVE" then return true end
  local name=tostring(scene.mapId or ""):upper():gsub("^FR_",""):gsub("^LG_",""):gsub("^EM_",""):gsub("^RU_",""):gsub("^SA_",""):gsub("_","")
  if name:find("ENTRANCE",1,true) or name:find("OUTSIDE",1,true) or name:find("EXTERIOR",1,true) then return false end
  for _,prefix in ipairs({"MTMOON","ROCKTUNNEL","DIGLETTSCAVE","VICTORYROAD","CERULEANCAVE",
    "SEAFOAMISLANDS","ICEPATH","UNIONCAVE","DARKCAVE","GRANITECAVE","RUSTURFTUNNEL",
    "METEORFALLS","FIERYPATH","SHOALCAVE","CAVEOFORIGIN","SEAFLOORCAVERN","DESERTUNDERPASS"}) do
    if name:sub(1,#prefix)==prefix then return true end
  end
  return false
end

function Dust.new()
  local t,phase,n,room=0,0,0,nil
  local x,y,z,r,a={},{},{},{},{}
  local seed,ox,oy,oz={},{},{},{}
  local field={}
  function field.reset() t,phase,n,room=0,0,0,nil end
  function field.update(dt,id,px,py,pz,lite)
    if not id then field.reset();return 0 end
    if id~=room then
      field.reset()
      room=id
      local key=tostring(id)
      for i=1,#key do phase=(phase*31+key:byte(i))%997 end
      for i=1,96 do
        local k=phase+i*7
        seed[i],ox[i],oy[i],oz[i]=hash(k+1),78*hash(k+2),40*hash(k+4),78*hash(k+3)
      end
    end
    t=t+math.max(0,math.min(.1,dt or 0))
    n=0
    for i=1,lite and 48 or 96 do
      local k=phase+i*7
      local s=seed[i]
      local p=t*(.32+s*.45)+k
      local dx=(ox[i]+t*(.5+s)+2.4*sin(p)-px+39)%78-39
      local dz=(oz[i]+t*(.5-s)+1.8*cos(p*.7)-pz+39)%78-39
      local dy=(oy[i]-t*(.32+s*.45)+.9*sin(p*.8)-py+20)%40-20
      local d=math.sqrt(dx*dx+dz*dz+dy*dy)
      local fade=math.min(1,(d-4)/8,(38-d)/10,(20-math.abs(dy))/5)
      if fade>0 then
        n=n+1
        x[n],y[n],z[n]=px+dx,py+dy,pz+dz
        r[n]=.098+.123*s
        a[n]=fade*(.38+.25*s+.09*sin(p*.56))
      end
    end
    return n
  end
  function field.volume(emit)
    for i=1,n do emit(x[i],y[i],z[i],r[i],a[i]) end
    return n
  end
  return field
end
return Dust
