local mod=...
local profile={}
local options=mod.options
local function value(k,d)
 if not options or not options.get then return d end
 local v=options:get(k)
 if v==nil then return d end
 return v
end
profile.rows={
 {key="lws_intensity",type="choice",label="PRECIPITATION",default="strong",
  choices={{"LIGHT","light"},{"ORIGINAL","original"},{"STRONG","strong"}}},
 {key="lws_puddles",type="toggle",label="RAIN PUDDLES",default=true},
 {key="lws_mirrors",type="toggle",label="PUDDLE REFLECTIONS",default=true}
}
function profile.puddles()return value("lws_puddles",true)end
function profile.mirrors()return value("lws_mirrors",true)end
function profile.amount()
 local v=value("lws_intensity","strong")
 return v=="light" and .65 or v=="original" and 1 or 1.24
end
function profile.apply(w)
 local gain=profile.amount()
 if gain~=1 then
  for _,k in ipairs({"rainIntensity","snowIntensity"})do
   local x=w[k] or 0
   if x>0 then w[k]=math.max(x,math.min(2,x*gain))*(gain<1 and gain or 1) end
  end
 end
end
return profile
