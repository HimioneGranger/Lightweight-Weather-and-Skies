-- Supply only a tree sprite's native RGBA8 pixels. Cache by pose and depth band.
return function(rgba,w,h,depth)
 assert(type(rgba)=="string" and w>0 and h>0 and #rgba==4*w*h)
 if depth<=0 then return rgba end
 local first,top,bottom={},h,-1
 for i=1,#rgba,4 do
  local r,g,b,a=rgba:byte(i,i+3)
  if a>0 and g>r and g>b then
   local x,y=((i-1)/4)%w,math.floor((i-1)/(4*w))
   first[x]=first[x] or y
   top,bottom=math.min(top,y),math.max(bottom,y)
  end
 end
 if bottom<0 then return rgba end
 local pixels={}
 for i=1,#rgba,4 do
  local r,g,b,a=rgba:byte(i,i+3)
  local x,y=((i-1)/4)%w,math.floor((i-1)/(4*w))
  if first[x] and a>0 and g>r and g>b then
   local light=(r+2*g+b)/1020
   local fall=(.55*(y-top)+.45*(y-first[x]))/(bottom-top+1)
   local mix=math.min(1,math.max(0,(math.min(depth,1)*(.46+.38*light)-fall)*6))
   local function tint(c,target) return math.floor(c+(target-c)*mix+.5) end
   r,g,b=tint(r,189+66*light),tint(g,208+47*light),tint(b,227+28*light)
  end
  pixels[#pixels+1]=string.char(r,g,b,a)
 end
 return table.concat(pixels)
end
