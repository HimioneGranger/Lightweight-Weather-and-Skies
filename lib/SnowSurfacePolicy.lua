-- Active opt-in views replace the old scattered frost. Weak keys cannot keep
-- a discarded renderer alive. No public option or automatic host patching.
local claims=setmetatable({},{__mode='k'})
return {
 claim=function(view,active)claims[view]=active and true or nil end,
 hasOwner=function()return next(claims)~=nil end,
}
